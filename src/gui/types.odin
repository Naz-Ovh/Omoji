package gui

import "core:mem"
import "core:sys/linux"
import "onaz:platform/linux/wayland"
import "onaz:platform/linux/xkb"

// Window creation options in logical pixels.
Window_Config :: struct {
	logical_w: i32,
	logical_h: i32,
	title:     string,
	app_id:    string,
}

// Keyboard press or repeat event with decoded UTF-8 text.
Key_Event :: struct {
	sym:      u32,
	utf8_buf: [16]u8,
	utf8_len: u8,
	mods:     xkb.Modifiers,
	repeat:   bool,
}

// Window geometry or fractional scale update in physical pixels.
Configure_Event :: struct {
	width:          i32,
	height:         i32,
	scale_permille: i32,
}

// Pointer motion event in physical pixels.
Pointer_Move_Event :: struct {
	x: i32,
	y: i32,
}

// Pointer button press or release in physical pixels.
Pointer_Button_Event :: struct {
	x:       i32,
	y:       i32,
	button:  u32,
	pressed: bool,
}

// Pointer wheel scroll event in physical pixels.
Pointer_Scroll_Event :: struct {
	x:     i32,
	y:     i32,
	steps: i32,
}

// Emitted when keyboard focus leaves the surface.
Focus_Lost_Event :: struct {}

// Emitted when the compositor or a second instance requests close.
Close_Event :: struct {}

// Unified event union returned by wait_events.
Gui_Event :: union {
	Configure_Event,
	Key_Event,
	Pointer_Move_Event,
	Pointer_Button_Event,
	Pointer_Scroll_Event,
	Focus_Lost_Event,
	Close_Event,
}

// GUI-specific failure codes.
Gui_Error :: enum u8 {
	None,
	No_Runtime_Dir,
	Lock_Failed,
	Socket_Failed,
	Missing_Globals,
	Buffer_Failed,
	Clipboard_Failed,
}

// Combined error union for all GUI operations.
Error :: union #shared_nil {
	Gui_Error,
	wayland.Error,
	xkb.Error,
	linux.Errno,
	mem.Allocator_Error,
}

// Converts a logical size to physical pixels with integer rounding (min 1).
scale_dim :: proc "contextless" (logical: i32, scale_permille: i32) -> i32 {
	if logical <= 0 || scale_permille <= 0 {
		return 1
	}
	scaled := (i64(logical) * i64(scale_permille) + 500) / 1000
	if scaled < 1 {
		return 1
	}
	return i32(scaled)
}
