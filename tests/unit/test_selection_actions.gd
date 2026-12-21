extends TestCase

const VIEW := Rect2(0, 0, 400, 800)
const BOX := Vector2(200, 56)

func test_above_the_anchor() -> void:
	assert_eq(SelectionActions.place(Vector2(200, 400), BOX, VIEW, Rect2()), Vector2(100, 320))

func test_clamped_inside_the_view() -> void:
	assert_eq(SelectionActions.place(Vector2(10, 40), BOX, VIEW, Rect2()), Vector2(0, 0))

func test_no_anchor_goes_bottom_centre() -> void:
	assert_eq(SelectionActions.place(null, BOX, VIEW, Rect2()), Vector2(100, 728))
	assert_eq(SelectionActions.place(Vector2(900, 400), BOX, VIEW, Rect2()), Vector2(100, 728), "off screen")

func test_stays_clear_of_the_panel() -> void:
	var panel := Rect2(0, 440, 400, 360)
	assert_eq(SelectionActions.place(Vector2(200, 600), BOX, VIEW, panel), Vector2(100, 376))

func test_anchor_is_the_top_of_the_selection() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(400, 800)
	vp.own_world_3d = true
	Engine.get_main_loop().root.add_child(vp)
	var rig := CameraRig.new()
	vp.add_child(rig)
	var cam := rig.camera()
	assert_eq(TouchShell.anchor_for(cam, AABB()), null, "nothing selected")
	var box := AABB(rig.target - Vector3(0.2, 0.5, 0.2), Vector3(0.4, 0.5, 0.4))  # its top is at the target
	var a: Variant = TouchShell.anchor_for(cam, box)
	assert_true(a is Vector2)
	assert_near(a.x, 200.0, 0.5)
	assert_near(a.y, 400.0, 0.5, "the top of the box, not its middle")
	var behind := AABB(cam.global_position + cam.global_basis.z * 2.0, Vector3(0.1, 0.1, 0.1))
	assert_eq(TouchShell.anchor_for(cam, behind), null, "behind the camera")
	vp.free()

func test_buttons_are_drawn_icons_not_font_symbols() -> void:
	for n in TouchIcons.NAMES:
		var t := TouchIcons.texture(n)
		assert_true(t != null and t.get_width() > 0, "icon %s" % n)
	var a := SelectionActions.new()
	var tips := []
	for b: Button in a.find_children("*", "Button", true, false):
		assert_true(b.icon != null, "%s has an icon" % b.tooltip_text)
		assert_eq(b.text, "", "no symbol that a font may lack")
		tips.append(b.tooltip_text)
	assert_eq(tips, ["Turn left 15°", "Turn right 15°", "Duplicate", "Delete"])
	a.free()
