#+build linux
package picker

import "onaz:platform/linux/dbus"

@(private)
BRIDGE_BUS_NAME :: "org.omoji.Bridge"
@(private)
BRIDGE_OBJ_PATH :: "/org/omoji/Bridge"
@(private)
BRIDGE_IFACE :: "org.omoji.Bridge"

// bridge_insert asks the GNOME Shell extension to insert text into the previously focused window.
bridge_insert :: proc(text: string) -> bool {
	if len(text) == 0 {
		return false
	}
	conn: dbus.Connection
	if dbus.connect(&conn) != nil {
		return false
	}
	defer dbus.close(&conn)

	if dbus.auth_and_hello(&conn, 100) != nil {
		return false
	}
	w := dbus.writer_make(context.temp_allocator)
	dbus.w_string(&w, text)
	rep, err := dbus.call_method(
		&conn,
		BRIDGE_BUS_NAME,
		BRIDGE_OBJ_PATH,
		BRIDGE_IFACE,
		"Insert",
		"s",
		dbus.writer_bytes(&w),
		150,
	)
	return err == nil && !rep.is_error
}
