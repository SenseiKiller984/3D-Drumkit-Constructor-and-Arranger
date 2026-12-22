extends TestCase

func _panel() -> SlidePanel:
	var p := SlidePanel.new()
	p.add_page("parts", Control.new())
	p.add_page("edit", Control.new())
	return p

func test_toggle() -> void:
	var p := _panel()
	p.toggle("parts")
	assert_eq([p.state, p.page], [SlidePanel.State.HALF, "parts"])
	p.toggle("edit")
	assert_eq([p.state, p.page], [SlidePanel.State.HALF, "edit"], "another tab switches page")
	p.toggle("edit")
	assert_eq(p.state, SlidePanel.State.CLOSED)
	p.side = true
	p.toggle("parts")
	assert_eq(p.state, SlidePanel.State.FULL, "a side panel opens fully")
	p.free()

func test_heights_and_snap() -> void:
	assert_near(SlidePanel.height_for(SlidePanel.State.HALF, 800.0), 360.0)
	assert_near(SlidePanel.height_for(SlidePanel.State.FULL, 800.0), 800.0)
	assert_eq(SlidePanel.snap(150.0, 800.0), SlidePanel.State.CLOSED)
	assert_eq(SlidePanel.snap(400.0, 800.0), SlidePanel.State.HALF)
	assert_eq(SlidePanel.snap(600.0, 800.0), SlidePanel.State.FULL)
	assert_near(SlidePanel.side_width(915.0), 360.0)
	assert_near(SlidePanel.side_width(400.0), 280.0)

func test_hide_and_restore_for_a_drag() -> void:
	var p := _panel()
	p.open("parts", SlidePanel.State.FULL)
	p.hide_for_drag()
	assert_eq(p.state, SlidePanel.State.CLOSED)
	p.hide_for_drag()
	p.restore_after_drag()
	assert_eq([p.state, p.page], [SlidePanel.State.FULL, "parts"])
	p.free()

func test_state_signal() -> void:
	var p := _panel()
	var seen := []
	p.state_changed.connect(func(s: int, pg: String) -> void: seen.append([s, pg]))
	p.open("edit")
	p.close()
	assert_eq(seen, [[SlidePanel.State.HALF, "edit"], [SlidePanel.State.CLOSED, "edit"]])
	p.free()

func test_take_page() -> void:
	var p := _panel()
	var c := p.take_page("parts")
	assert_true(c != null and c.get_parent() == null)
	assert_false(p.has_page("parts"))
	c.free(); p.free()

func test_keyboard_promotes_half_panel() -> void:
	var p := _panel()
	p.open("edit", SlidePanel.State.HALF)
	p.set_keyboard_height(300.0)
	assert_eq(p.state, SlidePanel.State.FULL)
	p.set_keyboard_height(0.0)
	assert_eq(p.state, SlidePanel.State.HALF)
	p.open("edit", SlidePanel.State.FULL)
	p.set_keyboard_height(300.0)
	p.set_keyboard_height(0.0)
	assert_eq(p.state, SlidePanel.State.FULL, "a panel the user opened fully stays full")
	p.free()
