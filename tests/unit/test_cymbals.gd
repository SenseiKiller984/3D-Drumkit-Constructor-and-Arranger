extends TestCase
## Cymbals, hi-hat pairs and stacks: sizes, gaps, strike rings and labels.

const IN := 0.0254


func test_cymbal_sizes_true_to_scale() -> void:
	for kind in ["ride", "crash", "china", "splash", "bell"]:
		var t := PartRegistry.get_type("cymbal")
		var p := t.defaults()
		p["kind"] = kind
		p["size"] = 16.0
		var n := t.build(p)
		assert_near(MeshKit.aabb_of(n).size.x, 16 * IN, 0.004, kind)
		n.free()


func test_every_cymbal_kind_builds_to_its_size() -> void:
	var t := PartRegistry.get_type("cymbal")
	for kind in t.param("kind").option_values():
		for size in [4.0, 26.0]:
			var p := t.defaults()
			p["kind"] = kind
			p["size"] = size
			var n := t.build(p)
			assert_near(MeshKit.aabb_of(n).size.x, size * IN, 0.004, "%s %s" % [kind, size])
			n.free()


func test_cymbal_rests_on_its_origin() -> void:
	var t := PartRegistry.get_type("cymbal")
	var n := t.build(t.defaults())
	var b := MeshKit.aabb_of(n)
	assert_true(b.position.y < 0.0, "the bow hangs below the felt")
	assert_true(b.end.y > 0.0 and b.end.y < 0.08, "bell, felt and nut above: %s" % b.end.y)
	n.free()


func test_cymbal_strike_ring_is_three_quarters_out() -> void:
	var t := PartRegistry.get_type("cymbal")
	var p := t.defaults()
	var sp: Dictionary = t.strike_points(p)[0]
	assert_eq(sp["limb"], "hand")
	assert_near(sp["ring"], 0.75 * 9 * IN, 0.0005)
	assert_near((sp["pos"] as Vector3).x, 0.0, 1e-6)
	var c: Dictionary = t.collision_shapes(p)[0]
	assert_near(c["radius"], 9 * IN, 0.0005)
	assert_near(c["half_height"], 0.015, 1e-6)


func test_hihat_gap_moves_top_cymbal() -> void:
	var t := PartRegistry.get_type("hihat_cymbals")
	var p := t.defaults()
	p["gap"] = 3.0
	var n := t.build(p)
	assert_true(MeshKit.aabb_of(n).size.y >= 0.03)
	n.free()


func test_hihat_top_cymbal_rises_with_the_gap() -> void:
	var t := PartRegistry.get_type("hihat_cymbals")
	var p := t.defaults()
	p["gap"] = 0.0
	var closed: float = (t.strike_points(p)[0]["pos"] as Vector3).y
	p["gap"] = 4.0
	var open: float = (t.strike_points(p)[0]["pos"] as Vector3).y
	assert_near(open - closed, 0.04, 1e-4)
	assert_near(t.strike_points(p)[0]["ring"], 0.7 * 7 * IN, 0.0005)


func test_stack_puts_the_top_cymbal_above_the_bottom() -> void:
	var t := PartRegistry.get_type("cymbal_stack")
	var p := t.defaults()
	var n := t.build(p)
	var b := MeshKit.aabb_of(n)
	assert_near(b.size.x, 14 * IN, 0.004)
	assert_true((t.strike_points(p)[0]["pos"] as Vector3).y > 0.01)
	n.free()


func test_cymbal_labels() -> void:
	var c := PartRegistry.get_type("cymbal")
	assert_eq(c.parts_label(c.defaults(), "in"), "Crash cymbal 18 in")
	var h := PartRegistry.get_type("hihat_cymbals")
	assert_eq(h.parts_label(h.defaults(), "in"), "Hi-hat cymbals 14 in (pair)")
	var s := PartRegistry.get_type("cymbal_stack")
	assert_eq(s.parts_label(s.defaults(), "in"), "Cymbal stack 10 in china over 14 in crash")
