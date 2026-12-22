extends TestCase

func test_steps_for_each_gesture() -> void:
	var p := Vector2(10, 20)
	assert_eq(Interaction.touch_steps({"kind": "tap", "pos": p}), [["down", p, false], ["up", p]])
	assert_eq(Interaction.touch_steps({"kind": "hold", "pos": p}), [["down", p, true]])
	assert_eq(Interaction.touch_steps({"kind": "hold_end", "pos": p}), [["up", p]])
	assert_eq(Interaction.touch_steps({"kind": "drag_begin", "from": Vector2.ZERO, "pos": p, "held": false}), [["down", Vector2.ZERO, false], ["move", p]])
	assert_eq(Interaction.touch_steps({"kind": "drag_begin", "from": Vector2.ZERO, "pos": p, "held": true}), [["move", p]])
	assert_eq(Interaction.touch_steps({"kind": "drag_move", "pos": p, "rel": Vector2(1, 0)}), [["move", p]])
	assert_eq(Interaction.touch_steps({"kind": "drag_end", "pos": p}), [["up", p]])
	assert_eq(Interaction.touch_steps({"kind": "pinch", "factor": 2.0, "centre": p}), [["zoom", 0.5]])
	assert_eq(Interaction.touch_steps({"kind": "pan", "rel": Vector2(3, 4)}), [["pan", Vector2(3, 4)]])
	assert_eq(Interaction.touch_steps({"kind": "cancel"}), [["cancel"]])

func test_steps_for_two_finger_sequence() -> void:
	# A piece drag interrupted by a second finger: the drag ends (one undo
	# step, kept), then only camera steps follow.
	var g := TouchGestures.new()
	var steps := []
	var feed := func(e: InputEvent, t: int) -> void:
		for ev in g.feed(e, t):
			steps.append_array(Interaction.touch_steps(ev))
	var t0 := InputEventScreenTouch.new(); t0.index = 0; t0.position = Vector2(0, 0); t0.pressed = true
	var d0 := InputEventScreenDrag.new(); d0.index = 0; d0.position = Vector2(30, 0); d0.relative = Vector2(30, 0)
	var t1 := InputEventScreenTouch.new(); t1.index = 1; t1.position = Vector2(100, 0); t1.pressed = true
	var d1 := InputEventScreenDrag.new(); d1.index = 1; d1.position = Vector2(150, 0); d1.relative = Vector2(50, 0)
	feed.call(t0, 0); feed.call(d0, 10); feed.call(t1, 20); feed.call(d1, 30)
	assert_eq(steps.map(func(s): return s[0]), ["down", "move", "up", "zoom", "pan"])

func test_emulated_mouse_is_recognised() -> void:
	var m := InputEventMouseButton.new()
	assert_false(Interaction.is_emulated(m))
	m.device = InputEvent.DEVICE_ID_EMULATION
	assert_true(Interaction.is_emulated(m))
	var t := InputEventScreenTouch.new(); t.device = InputEvent.DEVICE_ID_EMULATION
	assert_false(Interaction.is_emulated(t), "only mouse events made from touches")

func test_finger_offsets() -> void:
	var o := Interaction.finger_offsets(24.0)
	assert_eq(o.size(), 16)
	assert_vec_near(Vector3(o[0].x, o[0].y, 0), Vector3(12, 0, 0))
	assert_vec_near(Vector3(o[8].x, o[8].y, 0), Vector3(24, 0, 0))
	for i in 8:
		assert_near(o[i].length(), 12.0)
		assert_near(o[i + 8].length(), 24.0)

## The 24 dp search round a finger is for when nothing is exactly under it: a
## piece under the finger beats the turning ring near it.
func test_a_piece_under_the_finger_beats_a_ring_near_it() -> void:
	assert_true(Interaction.press_on_ring(true, true, true), "the ring exactly under the finger wins, as with the mouse")
	assert_false(Interaction.press_on_ring(false, true, true), "a piece exactly under the finger beats a ring near it")
	assert_true(Interaction.press_on_ring(false, false, true), "a ring near the finger, nothing under it")
	assert_false(Interaction.press_on_ring(false, false, false))
	assert_false(Interaction.press_on_ring(false, true, false))
