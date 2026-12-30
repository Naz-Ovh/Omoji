package gui

import "core:mem"
import "core:sys/linux"
import "onaz:platform/linux/wayland"
import "onaz:platform/linux/xkb"

// Shadow margins around the window content area in logical pixels.
Window_Margins :: struct {
	left:   i32,
	right:  i32,
	top:    i32,
	bottom: i32,
}

// Window creation options in logical pixels (logical_w/h exclude shadow margins).
Window_Config :: struct {
	logical_w: i32,
	logical_h: i32,
	margins:   Window_Margins,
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

// Computes full surface logical size from content dimensions and margins (min 1).
surface_size_from_content :: proc "contextless" (
	content_w, content_h: i32,
	margins: Window_Margins,
) -> (
	surf_w, surf_h: i32,
) {
	surf_w = max(i32(1), content_w + margins.left + margins.right)
	surf_h = max(i32(1), content_h + margins.top + margins.bottom)
	return surf_w, surf_h
}

// Computes content logical size from full surface dimensions and margins (min 1).
content_size_from_surface :: proc "contextless" (
	surf_w, surf_h: i32,
	margins: Window_Margins,
) -> (
	content_w, content_h: i32,
) {
	content_w = max(i32(1), surf_w - margins.left - margins.right)
	content_h = max(i32(1), surf_h - margins.top - margins.bottom)
	return content_w, content_h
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
