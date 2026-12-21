extends TestCase

func _t(i: int, p: Vector2, down: bool, canceled := false) -> InputEventScreenTouch:
	var e := InputEventScreenTouch.new(); e.index = i; e.position = p; e.pressed = down; e.canceled = canceled
	return e

func _d(i: int, p: Vector2, rel: Vector2) -> InputEventScreenDrag:
	var e := InputEventScreenDrag.new(); e.index = i; e.position = p; e.relative = rel
	return e

func _kinds(evs: Array) -> Array:
	return evs.map(func(e): return e["kind"])

func test_tap() -> void:
	var g := TouchGestures.new()
	assert_eq(g.feed(_t(0, Vector2(100, 100), true), 0), [])
	assert_eq(g.feed(_d(0, Vector2(104, 103), Vector2(4, 3)), 50), [], "inside the slop")
	var up := g.feed(_t(0, Vector2(104, 103), false), 120)
	assert_eq(_kinds(up), ["tap"])
	assert_eq(up[0]["pos"], Vector2(100, 100), "tap where the finger went down")
	assert_false(g.active())

func test_hold_then_release() -> void:
	var g := TouchGestures.new()
	g.feed(_t(0, Vector2(50, 50), true), 1000)
	assert_eq(g.tick(1499), [])
	assert_eq(_kinds(g.tick(1500)), ["hold"])
	assert_eq(g.tick(1600), [], "hold fires once")
	assert_eq(_kinds(g.feed(_t(0, Vector2(50, 50), false), 1700)), ["hold_end"])

func test_drag_without_hold() -> void:
	var g := TouchGestures.new()
	g.feed(_t(0, Vector2(10, 10), true), 0)
	var b := g.feed(_d(0, Vector2(25, 10), Vector2(15, 0)), 40)
	assert_eq(_kinds(b), ["drag_begin"])
	assert_eq(b[0]["from"], Vector2(10, 10))
	assert_false(b[0]["held"])
	assert_eq(g.tick(2000), [], "no hold once dragging")
	var m := g.feed(_d(0, Vector2(30, 12), Vector2(5, 2)), 60)
	assert_eq(_kinds(m), ["drag_move"])
	assert_eq(m[0]["rel"], Vector2(5, 2))
	assert_eq(_kinds(g.feed(_t(0, Vector2(30, 12), false), 80)), ["drag_end"])

func test_drag_after_hold_is_marked_held() -> void:
	var g := TouchGestures.new()
	g.feed(_t(0, Vector2(10, 10), true), 0)
	g.tick(600)
	var b := g.feed(_d(0, Vector2(40, 10), Vector2(30, 0)), 700)
	assert_eq(_kinds(b), ["drag_begin"])
	assert_true(b[0]["held"])

func test_pinch_and_pan() -> void:
	var g := TouchGestures.new()
	g.feed(_t(0, Vector2(100, 100), true), 0)
	g.feed(_t(1, Vector2(200, 100), true), 10)
	var e := g.feed(_d(1, Vector2(300, 100), Vector2(100, 0)), 20)
	assert_eq(_kinds(e), ["pinch", "pan"])
	assert_near(e[0]["factor"], 2.0)
	assert_eq(e[1]["rel"], Vector2(50, 0))

func test_second_finger_ends_a_drag_then_pinches() -> void:
	var g := TouchGestures.new()
	g.feed(_t(0, Vector2(0, 0), true), 0)
	g.feed(_d(0, Vector2(20, 0), Vector2(20, 0)), 10)
	var e := g.feed(_t(1, Vector2(100, 0), true), 20)
	assert_eq(_kinds(e), ["drag_end"])
	assert_eq(e[0]["pos"], Vector2(20, 0))
	assert_eq(_kinds(g.feed(_d(1, Vector2(120, 0), Vector2(20, 0)), 30)), ["pinch", "pan"])

func test_no_new_gesture_until_all_fingers_lift() -> void:
	var g := TouchGestures.new()
	g.feed(_t(0, Vector2(0, 0), true), 0)
	g.feed(_t(1, Vector2(100, 0), true), 10)
	assert_eq(g.feed(_t(1, Vector2(100, 0), false), 20), [])
	assert_eq(g.feed(_d(0, Vector2(50, 0), Vector2(50, 0)), 30), [], "the finger left behind does not drag")
	assert_eq(g.tick(5000), [])
	assert_eq(g.feed(_t(0, Vector2(50, 0), false), 40), [], "and its release is no tap")
	assert_false(g.active())

func test_third_finger_ignored() -> void:
	var g := TouchGestures.new()
	g.feed(_t(0, Vector2(0, 0), true), 0)
	g.feed(_t(1, Vector2(100, 0), true), 0)
	assert_eq(g.feed(_t(2, Vector2(50, 50), true), 0), [])
	assert_eq(g.feed(_d(2, Vector2(60, 60), Vector2(10, 10)), 5), [])

func test_cancel() -> void:
	var g := TouchGestures.new()
	g.feed(_t(0, Vector2(0, 0), true), 0)
	g.feed(_d(0, Vector2(30, 0), Vector2(30, 0)), 10)
	assert_eq(_kinds(g.feed(_t(0, Vector2(30, 0), false, true), 20)), ["cancel"])
	assert_false(g.active())

func test_other_events_ignored() -> void:
	assert_eq(TouchGestures.new().feed(InputEventMouseMotion.new(), 0), [])
