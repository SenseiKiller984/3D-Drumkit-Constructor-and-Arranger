extends TestCase
## Stands, pedals, arms and clamps: where their sockets and strike points land.


func test_boom_tip_follows_params() -> void:
	var t := PartRegistry.get_type("boom_cymbal_stand")
	var p := t.defaults()
	p["boom_angle"] = 90.0
	p["boom_direction"] = 0.0
	p["height"] = 120.0
	p["boom_length"] = 45.0
	# Level boom toward -Z (the tilter adds at most 3 cm).
	assert_vec_near(t.socket(p, "top").pose(0).origin, Vector3(0, 1.2, -0.45), 0.03)


func test_boom_direction_swings_the_boom_around() -> void:
	var t := PartRegistry.get_type("boom_cymbal_stand")
	var p := t.defaults()
	p["boom_angle"] = 90.0
	p["boom_direction"] = 90.0
	assert_vec_near(t.socket(p, "top").pose(0).origin, Vector3(-0.45, 1.2, 0), 0.03)
	var boom := t.socket(p, "boom")
	assert_true(boom.is_tube())
	assert_vec_near(boom.pose(0).origin, Vector3(0, 1.2, 0), 0.001)


func test_cymbal_tilt_leans_toward_the_drummer() -> void:
	var t := PartRegistry.get_type("straight_cymbal_stand")
	var p := t.defaults()
	p["tilt"] = 30.0
	p["tilt_direction"] = 0.0
	var axis := t.socket(p, "top").pose(0).basis.y
	assert_vec_near(axis, Vector3(0, cos(deg_to_rad(30)), sin(deg_to_rad(30))), 1e-4)
	assert_near(t.socket(p, "top").pose(0).origin.y, 1.4, 0.03)


func test_hihat_stand_height_is_cymbal_seat() -> void:
	var t := PartRegistry.get_type("hihat_stand")
	var p := t.defaults()
	p["height"] = 95.0
	assert_near(t.socket(p, "top").pose(0).origin.y, 0.95, 0.002)
	var foot: Dictionary = t.strike_points(p)[0]
	assert_eq(foot["limb"], "foot")
	assert_true((foot["pos"] as Vector3).z > 0.1, "footboard toward the drummer")


func test_double_pedal_slave_on_chosen_side() -> void:
	var t := PartRegistry.get_type("kick_pedal")
	var p := t.defaults()
	assert_eq(t.strike_points(p).size(), 1)
	p["style"] = "double"
	var sp := t.strike_points(p)
	assert_eq(sp.size(), 2)
	assert_true(sp[1]["pos"].x < -0.2)
	p["slave_side"] = "right"
	assert_true(t.strike_points(p)[1]["pos"].x > 0.2)


func test_pedal_primary_footboard() -> void:
	var t := PartRegistry.get_type("kick_pedal")
	var sp: Dictionary = t.strike_points(t.defaults())[0]
	assert_eq(sp["limb"], "foot")
	assert_vec_near(sp["pos"], Vector3(0, 0.04, 0.17), 0.03)


func test_snare_stand_basket_height() -> void:
	var t := PartRegistry.get_type("snare_stand")
	var p := t.defaults()
	p["height"] = 62.0
	var s := t.socket(p, "basket")
	assert_eq(s.kind, Socket.SNARE_BASKET)
	assert_near(s.pose(0).origin.y, 0.62, 0.002)
	assert_true(t.socket(p, "tube").is_tube())


func test_tom_stand_post_reaches_away_from_the_drummer() -> void:
	var t := PartRegistry.get_type("tom_stand")
	var p := t.defaults()
	var o := t.socket(p, "post").pose(0).origin
	assert_near(o.z, -0.20, 0.01)
	assert_near(o.x, 0.0, 1e-5)


func test_double_tom_stand_posts_are_a_mirror_pair() -> void:
	var t := PartRegistry.get_type("double_tom_stand")
	var p := t.defaults()
	var l := t.socket(p, "post_left")
	var r := t.socket(p, "post_right")
	assert_eq(l.mirror_id, "post_right")
	var lo := l.pose(0).origin
	var ro := r.pose(0).origin
	assert_vec_near(lo, Vector3(-ro.x, ro.y, ro.z), 1e-5)
	assert_true(lo.x < -0.05)


func test_multi_clamp_out_is_six_cm_from_the_tube() -> void:
	var t := PartRegistry.get_type("multi_clamp")
	var p := t.defaults()
	var s := t.socket(p, "out")
	assert_eq(s.kind, Socket.CLAMP_OUT)
	assert_vec_near(s.pose(0).origin, Vector3(0, 0, 0.06), 1e-5)
	assert_vec_near(s.pose(0).basis.y, Vector3.UP, 1e-5)
	p["out_angle"] = 90.0
	assert_vec_near(t.socket(p, "out").pose(0).basis.y, Vector3(0, 0, 1), 1e-5)


func test_throne_seat_height() -> void:
	var t := PartRegistry.get_type("throne")
	var p := t.defaults()
	p["seat_height"] = 60.0
	var n := t.build(p)
	assert_near(MeshKit.aabb_of(n).end.y, 0.60, 0.015)
	n.free()


func test_stands_have_a_clamp_tube() -> void:
	for id in ["hihat_stand", "straight_cymbal_stand", "boom_cymbal_stand", "snare_stand", "tom_stand", "double_tom_stand"]:
		var t := PartRegistry.get_type(id)
		var s := t.socket(t.defaults(), "tube")
		assert_true(s != null and s.is_tube(), id)


func test_default_holders() -> void:
	var want := {"snare_drum": "snare_stand", "rack_tom": "tom_stand", "crash_cymbal": "boom_cymbal_stand", "cymbal_stack": "boom_cymbal_stand", "hihat_cymbals": "hihat_stand", "kick_pedal": "kick_drum"}
	for id in want:
		assert_eq(PartRegistry.get_type(id).default_holder, want[id], id)


func test_snare_with_nothing_selected_brings_its_stand() -> void:
	var r := PlanAdd.plan(KitDoc.new_doc(), "snare_drum", "", Vector2(0.1, -0.3))
	assert_false(r.has("error"))
	assert_eq(r["specs"].size(), 2)
	assert_eq(r["specs"][0]["type"], "snare_stand")


# Arms and clamps have no default holder, so the conformance mirror check skips
# them: mount them on a clamp on a stand here and mirror the whole chain.
func _world_points(doc: Dictionary, id: String) -> PackedVector3Array:
	var out := PackedVector3Array()
	var it := KitDoc.find_item(doc, id)
	var t := PartRegistry.get_type(it["type"])
	var xf: Transform3D = KitWorld.compute(doc)["xforms"][id]
	for s in t.sockets(it["params"]):
		out.append((xf * s.pose(0.5)).origin)
	for sp in t.strike_points(it["params"]):
		out.append(xf * (sp["pos"] as Vector3))
	return out


func test_arms_mirror_cleanly() -> void:
	for arm in ["tom_arm", "double_tom_holder", "cymbal_arm"]:
		var at := PartRegistry.get_type(arm)
		var p := at.defaults()
		if p.has("tilt_direction"):
			p["tilt_direction"] = 25.0
		if p.has("left_out"):
			p["left_out"] = 20.0
			p["right_reach"] = 30.0
		var d := KitDoc.new_doc()
		var items: Array = d["items"]
		items.append({"id": "seat", "type": "throne", "params": PartRegistry.get_type("throne").defaults(), "placement": KitDoc.floor_placement(0, 0.6), "locked": false})
		items.append({"id": "st", "type": "straight_cymbal_stand", "params": PartRegistry.get_type("straight_cymbal_stand").defaults(), "placement": KitDoc.floor_placement(0.4, -0.2, 30), "locked": false})
		var cp := PartRegistry.get_type("multi_clamp").defaults()
		cp["out_angle"] = 30.0
		items.append({"id": "cl", "type": "multi_clamp", "params": cp, "placement": KitDoc.mount_placement("st", "tube", 0.6, 15), "locked": false})
		items.append({"id": "x", "type": arm, "params": p, "placement": KitDoc.mount_placement("cl", "out", 0.5, 20), "locked": false})
		var before := _world_points(d, "x")
		var after := _world_points(KitMirror.mirrored(d), "x")
		assert_eq(before.size(), after.size(), arm)
		for q in before:
			var want := Vector3(-q.x, q.y, q.z)
			var best := INF
			for r in after:
				best = minf(best, r.distance_to(want))
			assert_true(best < 0.001, "%s: %s has no mirror image (off by %s)" % [arm, q, best])
