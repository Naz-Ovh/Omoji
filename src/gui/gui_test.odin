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
test_surface_and_content_margins :: proc(t: ^testing.T) {
	margins := Window_Margins{
		left   = 24,
		right  = 24,
		top    = 16,
		bottom = 40,
	}
	surf_w, surf_h := surface_size_from_content(530, 448, margins)
	testing.expect_value(t, surf_w, i32(578))
	testing.expect_value(t, surf_h, i32(504))

	content_w, content_h := content_size_from_surface(surf_w, surf_h, margins)
	testing.expect_value(t, content_w, i32(530))
	testing.expect_value(t, content_h, i32(448))

	clamped_w, clamped_h := content_size_from_surface(10, 20, margins)
	testing.expect_value(t, clamped_w, i32(1))
	testing.expect_value(t, clamped_h, i32(1))

	testing.expect_value(t, scale_dim(surf_w, 1000), i32(578))
	testing.expect_value(t, scale_dim(surf_h, 1000), i32(504))
	testing.expect_value(t, scale_dim(surf_w, 1250), i32(723))
	testing.expect_value(t, scale_dim(surf_h, 1250), i32(630))
	testing.expect_value(t, scale_dim(surf_w, 1500), i32(867))
	testing.expect_value(t, scale_dim(surf_h, 1500), i32(756))
	testing.expect_value(t, scale_dim(surf_w, 2000), i32(1156))
	testing.expect_value(t, scale_dim(surf_h, 2000), i32(1008))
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
