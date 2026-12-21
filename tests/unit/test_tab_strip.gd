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
