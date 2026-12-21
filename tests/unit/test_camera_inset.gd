extends TestCase
## The phone's panel covers part of the 3D view; the camera keeps its target
## in the middle of the part left free.

func _rig() -> CameraRig:
	var vp := SubViewport.new()
	vp.size = Vector2i(400, 800)
	vp.own_world_3d = true
	Engine.get_main_loop().root.add_child(vp)
	var rig := CameraRig.new()
	vp.add_child(rig)
	return rig

func _at(rig: CameraRig) -> Vector2:
	return rig.camera().unproject_position(rig.target)

func test_no_inset_keeps_the_target_centred() -> void:
	var rig := _rig()
	var p := _at(rig)
	assert_near(p.x, 200.0, 0.5)
	assert_near(p.y, 400.0, 0.5)
	assert_near(rig.camera().h_offset, 0.0)
	assert_near(rig.camera().v_offset, 0.0)
	rig.get_parent().free()

func test_bottom_panel_lifts_the_target() -> void:
	var rig := _rig()
	rig.set_inset(Vector2(0, 360), true)
	var p := _at(rig)
	assert_near(p.x, 200.0, 0.5)
	assert_near(p.y, 220.0, 0.5, "centred in the 440 px above the panel")
	rig.zoom(0.5)
	assert_near(_at(rig).y, 220.0, 0.5, "and stays there when zooming")
	rig.ortho = true
	rig.zoom(1.0)
	assert_near(_at(rig).y, 220.0, 0.5, "in the top view too")
	rig.get_parent().free()

func test_side_panel_moves_the_target_left() -> void:
	var rig := _rig()
	rig.set_inset(Vector2(160, 0), true)
	var p := _at(rig)
	assert_near(p.x, 120.0, 0.5, "centred in the 240 px left of the panel")
	assert_near(p.y, 400.0, 0.5)
	rig.get_parent().free()

func test_shell_inset_follows_the_panel() -> void:
	var host := Vector2(412, 800)
	assert_eq(TouchShell.inset_for("phone", false, SlidePanel.State.HALF, host), Vector2(0, 360))
	assert_eq(TouchShell.inset_for("phone", false, SlidePanel.State.CLOSED, host), Vector2.ZERO)
	assert_eq(TouchShell.inset_for("phone", false, SlidePanel.State.FULL, host), Vector2.ZERO, "nothing to keep in view")
	assert_eq(TouchShell.inset_for("phone", true, SlidePanel.State.FULL, Vector2(835, 412)), Vector2(360, 0))
	assert_eq(TouchShell.inset_for("tablet", false, SlidePanel.State.HALF, host), Vector2.ZERO)

func test_inset_kept_while_a_part_is_dragged_out() -> void:
	var p := SlidePanel.new()
	p.add_page("parts", Control.new())
	p.open("parts", SlidePanel.State.HALF)
	p.hide_for_drag()
	assert_eq(p.resting_state(), SlidePanel.State.HALF, "the camera doesn't jump mid-drag")
	p.restore_after_drag()
	assert_eq(p.resting_state(), SlidePanel.State.HALF)
	p.close()
	assert_eq(p.resting_state(), SlidePanel.State.CLOSED)
	p.free()
