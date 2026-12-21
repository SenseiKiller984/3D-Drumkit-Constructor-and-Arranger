extends TestCase

func test_tabs_and_current() -> void:
	var s := TabStrip.new()
	Engine.get_main_loop().root.add_child(s)
	s.set_tabs(LayoutRules.PHONE_TABS)
	assert_eq(s.button_for("kit").text, "Kit")
	var got := []
	s.tab_pressed.connect(func(id: String) -> void: got.append(id))
	s.button_for("edit").pressed.emit()
	assert_eq(got, ["edit"])
	s.set_current("tools")
	assert_eq(s.current, "tools")
	assert_true(s.button_for("tools").button_pressed)
	assert_eq(got, ["edit"], "set_current sends no signal")
	s.queue_free()

func test_a_rail_is_as_wide_as_its_labels() -> void:
	var s := TabStrip.new()
	s.theme = UiTheme.build_touch()
	Engine.get_main_loop().root.add_child(s)
	s.set_tabs(LayoutRules.PHONE_TABS)
	s.set_vertical(true)
	var b := s.button_for("tools")
	var font := b.get_theme_font("font")
	var text_w := font.get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, b.get_theme_font_size("font_size")).x
	var pad := b.get_theme_stylebox("normal").get_minimum_size().x
	assert_true(b.get_combined_minimum_size().x >= text_w + pad, "\"Tools\" is not cut off in the sideways rail")
	s.set_vertical(false)
	assert_near(b.get_combined_minimum_size().x, LayoutRules.TOUCH_TARGET, 0.5, "a bottom bar shares its width")
	s.queue_free()
