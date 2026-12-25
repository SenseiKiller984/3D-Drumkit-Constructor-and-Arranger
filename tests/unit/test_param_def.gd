extends TestCase


func test_number_clamps_to_real_range() -> void:
	var d := ParamDef.number("height", "Height", "cm", 75, 185, 140)
	assert_eq(d.clamp_value(300.0, false), 185.0)
	assert_eq(d.clamp_value(300.0, true), 300.0)
	assert_eq(d.clamp_value(900.0, true), 555.0)
	assert_false(d.in_range(300.0))


func test_default_steps_follow_unit() -> void:
	assert_eq(ParamDef.number("a", "A", "in", 1, 2, 1).step, 0.25)
	assert_eq(ParamDef.number("a", "A", "cm", 1, 2, 1).step, 0.5)
	assert_eq(ParamDef.number("a", "A", "m", 1, 2, 1).step, 0.01)
	assert_eq(ParamDef.number("a", "A", "deg", 1, 2, 1).step, 1.0)
	assert_eq(ParamDef.number("a", "A", "count", 1, 2, 1).step, 1.0)


func test_sanitize_fills_drops_and_coerces() -> void:
	var defs := [
		ParamDef.number("size", "Size", "in", 6, 26, 18),
		ParamDef.choice("kind", "Kind", [["ride", "Ride"], ["crash", "Crash"]], "ride"),
		ParamDef.boolean("rivets", "Rivets", false),
		ParamDef.color("color", "Colour", "#aa2222"),
	]
	var out := ParamDef.sanitize(defs, {"size": "20", "kind": "bogus", "junk": 1, "color": "red"}, false)
	assert_eq(out, {"size": 20.0, "kind": "ride", "rivets": false, "color": "#aa2222"})


func test_defaults() -> void:
	var defs := [ParamDef.number("size", "Size", "in", 6, 26, 18), ParamDef.ref("pedal", "Pedal", PackedStringArray(["x"]))]
	assert_eq(ParamDef.defaults(defs), {"size": 18.0, "pedal": ""})


func test_unit_toggle_never_changes_stored_values() -> void:
	var d := ParamDef.number("depth", "Depth", "in", 3, 9, 5.5)
	var v := 5.5
	for i in 50:
		Units.format_param(v, d.unit, "cm" if i % 2 == 0 else "in")
	assert_eq(v, 5.5)
	assert_near(Units.from_m(Units.to_m(35.6, "cm"), "cm"), 35.6, 1e-9)


func test_fluent_group_and_mirror() -> void:
	var d := ParamDef.number("dir", "Direction", "deg", -180, 180, 0).in_group("Boom").mirrored("negate")
	assert_eq(d.group, "Boom")
	assert_eq(d.mirror, "negate")
