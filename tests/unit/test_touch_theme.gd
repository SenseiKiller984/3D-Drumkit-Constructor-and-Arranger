extends TestCase
## Every control a finger presses is at least 48 dp tall in the touch theme.

func _min_h(c: Control) -> float:
	c.theme = UiTheme.build_touch()
	var root: Window = Engine.get_main_loop().root
	root.add_child(c)
	var h := c.get_combined_minimum_size().y
	c.queue_free()
	return h

func test_touch_controls_are_finger_sized() -> void:
	var b := Button.new(); b.text = "Ab"
	assert_true(_min_h(b) >= 48.0, "Button")
	var e := LineEdit.new()
	assert_true(_min_h(e) >= 48.0, "LineEdit")
	var o := OptionButton.new(); o.add_item("Ab")
	assert_true(_min_h(o) >= 48.0, "OptionButton")
	var c := CheckBox.new(); c.text = "Ab"
	assert_true(_min_h(c) >= 48.0, "CheckBox")
	var m := MenuButton.new(); m.text = "Ab"
	assert_true(_min_h(m) >= 48.0, "MenuButton")

func test_touch_menus_and_lists_have_finger_rows() -> void:
	var t := UiTheme.build_touch()
	var font_h := float(t.default_font_size) * 1.2
	assert_true(font_h + t.get_constant("v_separation", "PopupMenu") >= 48.0, "PopupMenu row")
	assert_true(font_h + t.get_constant("v_separation", "ItemList") >= 48.0, "ItemList row")
	assert_eq(t.default_font_size, 16)

func test_desktop_theme_unchanged() -> void:
	assert_eq(UiTheme.build().default_font_size, UiTheme.FONT_SIZE)
