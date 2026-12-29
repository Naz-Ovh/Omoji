/// <reference path="./gjs.d.ts" />

// Runs inside GNOME Shell, exposes org.omoji.Bridge over session D-Bus, and tunes the popup.
import GLib from "gi://GLib";
import Gio from "gi://Gio";
import GObject from "gi://GObject";
import Meta from "gi://Meta";
import St from "gi://St";
import Clutter from "gi://Clutter";
import { Extension, InjectionManager } from "resource:///org/gnome/shell/extensions/extension.js";
import * as Main from "resource:///org/gnome/shell/ui/main.js";

const BUS_NAME = "org.omoji.Bridge";
const OBJ_PATH = "/org/omoji/Bridge";
const INSERT_DELAY_MS = 45;
const RETRY_DELAY_MS = 45;
const MAX_FOCUS_RETRIES = 4;
const POPUP_CLOSE_MS = 85;
const POPUP_CLOSE_DISTANCE = 14;
const TERMINAL_RE =
  /(terminal|kitty|alacritty|foot|wezterm|ghostty|konsole|tilix|terminator|urxvt|xterm|blackbox|ptyxis|kgx|st-256color|rio|contour)/i;

const BRIDGE_XML = `<node>
  <interface name="org.omoji.Bridge">
    <method name="Insert">
      <arg type="s" direction="in" name="text"/>
      <arg type="s" direction="out" name="status"/>
    </method>
  </interface>
</node>`;

interface WindowManagerHooks {
  _shouldAnimateActor(actor: Meta.WindowActor, types: Meta.WindowType[]): boolean;
}

interface InputMethodHooks {
  currentFocus?: unknown;
  commit?(text: string): void;
}

// Mutter exposes the Wayland application ID through get_wm_class().
function isOmojiPopup(actor: Meta.WindowActor): boolean {
  const window = actor.get_meta_window?.();
  return (
    window?.get_client_type() === Meta.WindowClientType.WAYLAND &&
    window.get_wm_class() === "omoji"
  );
}

// Reads the active compositor signal because the shared animation hooks also run for other effects.
function windowEffectSignal(): string | null {
  const hint = GObject.signal_get_invocation_hint(global.window_manager);
  return hint ? GObject.signal_name(hint.signal_id) : null;
}

export default class OmojiBridge extends Extension {
  declare private _dbus: Gio.DBusExportedObject | null;
  declare private _busId: number;
  declare private _insertTimer: number;
  declare private _vkb: Clutter.VirtualInputDevice | null;
  declare private _motion: InjectionManager | null;

  enable() {
    this._insertTimer = 0;
    this._vkb = null;
    this._dbus = Gio.DBusExportedObject.wrapJSObject(BRIDGE_XML, {
      Insert: (text: string) => this._scheduleInsert(text),
    });
    this._dbus.export(Gio.DBus.session, OBJ_PATH);
    this._busId = Gio.DBus.own_name(
      Gio.BusType.SESSION,
      BUS_NAME,
      Gio.BusNameOwnerFlags.NONE,
      null,
      null,
      null,
    );
    this._enablePopupMotion();
  }

  private _enablePopupMotion() {
    const wm = Main.wm as typeof Main.wm & WindowManagerHooks;
    const actorPrototype = Meta.WindowActor?.prototype;
    if (
      typeof wm?._shouldAnimateActor !== "function" ||
      typeof actorPrototype?.ease !== "function"
    )
      return;

    this._motion = new InjectionManager();
    this._motion.overrideMethod(
      wm,
      "_shouldAnimateActor",
      (original) =>
        function (actor, types) {
          const openingPopup = isOmojiPopup(actor) && windowEffectSignal() === "map";
          if (openingPopup) actor.get_meta_window()?.hide_from_window_list?.();
          return original.call(this, actor, types) && !openingPopup;
        },
    );
    this._motion.overrideMethod(
      actorPrototype,
      "ease",
      (original) =>
        function (params) {
          if (!isOmojiPopup(this) || windowEffectSignal() !== "destroy")
            return original.call(this, params);

          const settings = St.Settings.get();
          const reduceMotion =
            St.ReducedMotion && settings.reducedMotion === St.ReducedMotion.REDUCE;
          return original.call(this, {
            ...params,
            opacity: 0,
            scale_x: 1,
            scale_y: 1,
            translation_y: this.translation_y + (reduceMotion ? 0 : POPUP_CLOSE_DISTANCE),
            duration: POPUP_CLOSE_MS,
            mode: Clutter.AnimationMode.EASE_IN_QUAD,
          });
        },
    );
  }

  private _scheduleInsert(text: string): string {
    if (!text) return "empty";
    if (this._insertTimer) {
      GLib.Source.remove(this._insertTimer);
      this._insertTimer = 0;
    }
    this._insertTimer = GLib.timeout_add(GLib.PRIORITY_DEFAULT, INSERT_DELAY_MS, () =>
      this._attemptInsert(text, 0),
    );
    return "scheduled";
  }

  private _attemptInsert(text: string, attempt: number): boolean {
    this._insertTimer = 0;
    const focus = global.display.focus_window;
    if (focus?.get_wm_class() === "omoji" && attempt < MAX_FOCUS_RETRIES) {
      this._insertTimer = GLib.timeout_add(GLib.PRIORITY_DEFAULT, RETRY_DELAY_MS, () =>
        this._attemptInsert(text, attempt + 1),
      );
      return GLib.SOURCE_REMOVE;
    }

    try {
      const im = Main.inputMethod as InputMethodHooks | null | undefined;
      if (im?.currentFocus && typeof im.commit === "function") {
        im.commit(text);
        return GLib.SOURCE_REMOVE;
      }
    } catch (_e) {
      // Fall through to virtual keyboard paste.
    }

    this._emitPaste(focus);
    return GLib.SOURCE_REMOVE;
  }

  private _emitPaste(focus: Meta.Window | null) {
    try {
      if (!this._vkb) {
        const seat = Clutter.get_default_backend().get_default_seat();
        this._vkb = seat.create_virtual_device(Clutter.InputDeviceType.KEYBOARD_DEVICE);
      }
      const wmClass = focus?.get_wm_class() ?? "";
      const isTerminal = TERMINAL_RE.test(wmClass);
      const now = GLib.get_monotonic_time();
      const vkb = this._vkb;
      vkb.notify_keyval(now, Clutter.KEY_Control_L, Clutter.KeyState.PRESSED);
      if (isTerminal) vkb.notify_keyval(now, Clutter.KEY_Shift_L, Clutter.KeyState.PRESSED);
      vkb.notify_keyval(now, Clutter.KEY_v, Clutter.KeyState.PRESSED);
      vkb.notify_keyval(now, Clutter.KEY_v, Clutter.KeyState.RELEASED);
      if (isTerminal) vkb.notify_keyval(now, Clutter.KEY_Shift_L, Clutter.KeyState.RELEASED);
      vkb.notify_keyval(now, Clutter.KEY_Control_L, Clutter.KeyState.RELEASED);
    } catch (_e) {
      console.warn("omoji: failed to emit paste keystroke");
    }
  }

  disable() {
    this._motion?.clear();
    this._motion = null;
    if (this._insertTimer) {
      GLib.Source.remove(this._insertTimer);
      this._insertTimer = 0;
    }
    this._dbus?.unexport();
    this._dbus = null;
    if (this._busId) {
      Gio.DBus.unown_name(this._busId);
      this._busId = 0;
    }
    this._vkb = null;
  }
}
