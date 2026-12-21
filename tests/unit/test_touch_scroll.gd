extends TestCase

func test_decide() -> void:
	var s := Vector2(100, 100)
	assert_eq(TouchScroll.decide(s, s + Vector2(3, 4), 100, false), "wait")
	assert_eq(TouchScroll.decide(s, s + Vector2(3, 4), 500, false), "pass", "a still finger held long enough")
	assert_eq(TouchScroll.decide(s, s + Vector2(0, 30), 100, false), "scroll")
	assert_eq(TouchScroll.decide(s, s + Vector2(0, 30), 100, true), "scroll", "up/down over a slider still scrolls")
	assert_eq(TouchScroll.decide(s, s + Vector2(30, 5), 100, true), "pass", "sideways over a slider moves it")
	assert_eq(TouchScroll.decide(s, s + Vector2(30, 5), 100, false), "scroll", "sideways over a button is no click")
	assert_eq(TouchScroll.decide(s, s + Vector2(0, 30), 900, false), "scroll", "moved before the hold")

func test_slider_at() -> void:
	var root := Control.new()
	var b := Button.new(); b.position = Vector2(0, 0); b.size = Vector2(200, 48)
	var sl := HSlider.new(); sl.position = Vector2(0, 52); sl.size = Vector2(200, 48)
	root.add_child(b); root.add_child(sl)
	Engine.get_main_loop().root.add_child(root)
	assert_false(TouchScroll.slider_at(root, Vector2(20, 20)), "over the button")
	assert_true(TouchScroll.slider_at(root, Vector2(100, 76)), "over the slider")
	assert_false(TouchScroll.slider_at(root, Vector2(100, 160)), "below both")
	root.queue_free()

func test_replay() -> void:
	var tap := TouchScroll.replay("tap", Vector2(5, 6))
	assert_eq(tap.size(), 2)
	assert_true(tap[0].pressed)
	assert_false(tap[1].pressed)
	assert_eq(tap[0].position, Vector2(5, 6))
	assert_eq(tap[0].button_index, MOUSE_BUTTON_LEFT)
	assert_eq(TouchScroll.replay("pass", Vector2(5, 6)).size(), 1)

func test_number_fields_ask_for_the_number_keyboard() -> void:
	var f := ParamField.create(ParamDef.number("height", "Height", "cm", 75, 185, 140), 140.0, "cm", false)
	Engine.get_main_loop().root.add_child(f)
	assert_eq(f.box.virtual_keyboard_type, LineEdit.KEYBOARD_TYPE_NUMBER_DECIMAL)
	f.queue_free()

func test_touch_sliders_are_finger_sized() -> void:
	var was := TouchMode.on
	TouchMode.on = true
	var f := ParamField.create(ParamDef.number("height", "Height", "cm", 75, 185, 140), 140.0, "cm", false)
	Engine.get_main_loop().root.add_child(f)
	assert_true(f.slider.get_combined_minimum_size().y >= 48.0)
	f.queue_free()
	TouchMode.on = was
