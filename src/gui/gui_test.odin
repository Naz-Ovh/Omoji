#+build linux
package gui

import "core:os"
import "core:testing"

@(test)
test_scale_dim :: proc(t: ^testing.T) {
	testing.expect_value(t, scale_dim(100, 1000), i32(100))
	testing.expect_value(t, scale_dim(100, 1250), i32(125))
	testing.expect_value(t, scale_dim(100, 1500), i32(150))
	testing.expect_value(t, scale_dim(101, 1500), i32(152))
	testing.expect_value(t, scale_dim(3, 1250), i32(4))
	testing.expect_value(t, scale_dim(0, 1000), i32(1))
	testing.expect_value(t, scale_dim(100, 0), i32(1))
	testing.expect_value(t, scale_dim(1, 250), i32(1))
}

@(test)
test_instance_acquire_toggle_release :: proc(t: ^testing.T) {
	tmp_dir, mk_err := os.make_directory_temp("", "omoji-gui-test-", context.allocator)
	testing.expect_value(t, mk_err, nil)
	defer {
		_ = os.remove_all(tmp_dir)
		delete(tmp_dir)
	}

	first: Instance_Lock
	toggled1, err1 := instance_acquire_or_toggle(&first, tmp_dir)
	testing.expect_value(t, err1, nil)
	testing.expect(t, !toggled1, "first instance should acquire lock")
	testing.expect(t, first.open, "first instance should be open")
	testing.expect(t, !instance_poll_close(&first), "no close request yet")

	second: Instance_Lock
	toggled2, err2 := instance_acquire_or_toggle(&second, tmp_dir)
	testing.expect_value(t, err2, nil)
	testing.expect(t, toggled2, "second instance should toggle existing")
	testing.expect(t, !second.open, "second instance should not hold lock")

	testing.expect(t, instance_poll_close(&first), "first instance should see close request")
	testing.expect(t, !instance_poll_close(&first), "close queue should now be empty")

	instance_release(&first)
	testing.expect(t, !first.open, "released lock should be closed")
	instance_release(&first)

	third: Instance_Lock
	toggled3, err3 := instance_acquire_or_toggle(&third, tmp_dir)
	testing.expect_value(t, err3, nil)
	testing.expect(t, !toggled3, "third instance should re-acquire after release")
	testing.expect(t, third.open, "third instance should be open")
	instance_release(&third)
}
