extends TestCase
## Racks, clamps, arms, special stands, remote hi-hat, gongs and cables.


func _t(id: String) -> PartType:
	return PartRegistry.get_type(id)


func test_rack_shape_changes_sockets() -> void:
	var t := _t("drum_rack")
	var p := t.defaults()
	assert_true(t.socket(p, "wing_left") != null)
	assert_true(t.socket(p, "leg_left_back") != null, "wrap has back legs")
	p["shape"] = "straight"
	assert_eq(t.socket(p, "wing_left"), null)
	assert_eq(t.socket(p, "leg_left_back"), null, "straight has two legs")
	assert_true(t.socket(p, "leg_left_front") != null)


func test_rack_bar_height() -> void:
	var t := _t("drum_rack")
	var p := t.defaults()
	p["height"] = 100.0
	assert_near(t.socket(p, "front_left").pose(0.5).origin.y, 1.0, 0.01)


func test_rack_front_bars_run_from_the_centre_outward() -> void:
	var t := _t("drum_rack")
	var p := t.defaults()
	p["shape"] = "straight"
	var l := t.socket(p, "front_left")
	var r := t.socket(p, "front_right")
	assert_near(l.pose(0.0).origin.x, 0.0, 1e-6)
	assert_near(l.pose(1.0).origin.x, -0.6, 0.001, "half of 120 cm to the left")
	assert_near(r.pose(1.0).origin.x, 0.6, 0.001)
	assert_eq(l.mirror_id, "front_right")


func test_curved_rack_ends_come_toward_the_drummer() -> void:
	var t := _t("drum_rack")
	var p := t.defaults()
	p["shape"] = "curved"
	p["curve"] = 20.0
	var end := t.socket(p, "front_right").pose(1.0).origin
	assert_near(end.z, 0.2, 0.005)


func test_wings_angle_back_toward_the_drummer() -> void:
	var t := _t("drum_rack")
	var p := t.defaults()
	p["wing_angle"] = 90.0
	var w := t.socket(p, "wing_right")
	var a := w.pose(0.0).origin
	var b := w.pose(1.0).origin
	assert_near(b.z - a.z, 0.8, 0.005, "80 cm straight back")
	assert_near(b.x - a.x, 0.0, 0.005)


func test_gong_hangs_below_bar() -> void:
	var s := _t("gong_stand")
	var g := _t("gong")
	var bar_y := s.socket(s.defaults(), "hang").pose(0).origin.y
	var centre := (s.socket(s.defaults(), "hang").pose(0) * g.mount_offset(g.defaults())).origin
	assert_near(bar_y - centre.y, 32 * 0.0254 / 2 + 0.05, 0.005)


func test_gong_faces_the_drummer_with_a_hand_ring() -> void:
	var g := _t("gong")
	var sp: Dictionary = g.strike_points(g.defaults())[0]
	assert_eq(sp["limb"], "hand")
	assert_vec_near(sp["normal"], Vector3(0, 0, 1))
	assert_near(sp["ring"], 0.5 * 32 * 0.0254 / 2, 1e-6)
	assert_vec_near(g.collision_shapes(g.defaults())[0]["axis"], Vector3(0, 0, 1))
	assert_eq(g.parts_label(g.defaults(), "in"), "Chau gong 32 in")


func test_special_cymbal_stands() -> void:
	var mini := _t("mini_boom_stand")
	assert_near(mini.defaults()["height"], 80.0)
	assert_true(mini.socket(mini.defaults(), "boom") != null)
	var low := _t("low_profile_stand")
	assert_true(low.socket(low.defaults(), "top").pose(0).origin.y < 0.7, "low profile stays low")
	var flat := _t("flat_base_stand")
	var p := flat.defaults()
	assert_true(flat.socket(p, "boom") != null)
	p["style"] = "straight"
	assert_eq(flat.socket(p, "boom"), null)
	assert_near(flat.socket(p, "top").pose(0).origin.y, 1.1 + StandKit.TILTER_POST, 0.01)


func test_clamps_and_arms() -> void:
	var hc := _t("hoop_clamp")
	assert_eq(hc.socket(hc.defaults(), "out").kind, Socket.CLAMP_OUT)
	assert_true(hc.mounts_on.has(Socket.TUBE))
	var arm := _t("percussion_arm")
	var post := arm.socket(arm.defaults(), "post")
	assert_eq(post.kind, Socket.PERCUSSION_POST)
	assert_vec_near(post.pose(0).basis.y, Vector3.UP, 1e-5)
	var st := _t("cymbal_stacker")
	var p := st.defaults()
	assert_near(st.socket(p, "top").pose(0).origin.y - st.socket(p, "lower").pose(0).origin.y, 0.15, 1e-5)
	var x := _t("closed_hihat_arm")
	assert_eq(x.socket(x.defaults(), "top").kind, Socket.HIHAT)


func test_remote_hihat_pair() -> void:
	var pedal := _t("remote_hihat_pedal")
	var top := _t("remote_hihat_top")
	assert_true(pedal.cable_anchor(pedal.defaults()) is Vector3)
	assert_true(top.cable_anchor(top.defaults()) is Vector3)
	assert_eq(top.param("pedal").kind, "ref")
	assert_eq(pedal.strike_points(pedal.defaults())[0]["limb"], "foot")
	assert_eq(top.socket(top.defaults(), "top").kind, Socket.HIHAT)


func test_required_cable_length() -> void:
	assert_near(Cables.required_length(Vector3.ZERO, Vector3(1, 0, 0)), 1.35)


func _remote_doc() -> Dictionary:
	var d := KitDoc.new_doc()
	d["items"] = [
		{"id": "hh", "type": "hihat_stand", "params": {}, "placement": KitDoc.floor_placement(-0.4, 0), "locked": false},
		{"id": "rp", "type": "remote_hihat_pedal", "params": {}, "placement": KitDoc.floor_placement(0.3, 0.1), "locked": false},
		{"id": "cl", "type": "multi_clamp", "params": {}, "placement": KitDoc.mount_placement("hh", "tube", 0.5), "locked": false},
		{"id": "rt", "type": "remote_hihat_top", "params": {"pedal": "rp"}, "placement": KitDoc.mount_placement("cl", "out"), "locked": false},
	]
	for it in d["items"]:
		var t := _t(it["type"])
		it["params"] = ParamDef.sanitize(t.params, it["params"], false)
	return d


func test_kit_view_draws_a_cable_for_a_linked_remote_hihat() -> void:
	var s := KitStore.new(_remote_doc())
	var v := KitView.new()
	v.bind(s)
	assert_eq(v.cable_count(), 1)
	s.update_params("rt", {"pedal": ""})
	assert_eq(v.cable_count(), 0, "unlinked: no cable")
	v.free()


func test_cable_sags_but_stays_above_the_floor() -> void:
	var pts := Cables.curve(Vector3(0, 0.05, 0), Vector3(1, 0.9, 0), 2.0)
	var lowest := INF
	for p in pts:
		lowest = minf(lowest, p.y)
	assert_true(lowest >= 0.01 - 1e-6, "never below the floor")
	assert_true(lowest < 0.05 + 1e-6)
	assert_vec_near(pts[0], Vector3(0, 0.05, 0))
	assert_vec_near(pts[pts.size() - 1], Vector3(1, 0.9, 0))


# --- adding to a rack ------------------------------------------------------

func _rack_doc() -> Dictionary:
	var d := KitDoc.new_doc()
	d["items"] = [
		{"id": "seat", "type": "throne", "params": _t("throne").defaults(), "placement": KitDoc.floor_placement(0, 0.4), "locked": false},
		{"id": "rack", "type": "drum_rack", "params": _t("drum_rack").defaults(), "placement": KitDoc.floor_placement(0, -0.7), "locked": false},
	]
	return d


func _types_of(r: Dictionary) -> Array:
	return r["specs"].map(func(s): return s["type"])


func test_spin_toward_turns_local_z_to_the_target() -> void:
	var pose := Socket.frame(Vector3.ZERO, Vector3(1, 0, 0))  # local z = +Z, local x = -Y
	var spin := PlanAdd.spin_toward(pose, Vector3.UP)
	assert_near(spin, -90.0, 1e-4)
	var turned := pose * Transform3D(Basis(Vector3.UP, deg_to_rad(spin)))
	assert_vec_near(turned.basis.z, Vector3.UP, 1e-5)


func test_tom_on_a_selected_rack_comes_upright_on_a_clamp_and_arm() -> void:
	var s := KitStore.new(_rack_doc())
	var r := PlanAdd.plan(s.doc, "rack_tom", "rack", Vector2.ZERO)
	assert_eq(_types_of(r), ["multi_clamp", "tom_arm", "rack_tom"])
	var ids := s.add_items(r["specs"])
	assert_eq(ids.size(), 3)
	var xf: Dictionary = KitWorld.compute(s.doc)["xforms"]
	var clamp := KitDoc.find_item(s.doc, ids[0])
	var out := (xf[ids[0]] as Transform3D) * _t("multi_clamp").socket(clamp["params"], "out").pose(0)
	assert_true(out.basis.y.normalized().dot(Vector3.UP) > 0.99, "arm stands upright on the bar")
	var arm: Transform3D = xf[ids[1]]
	assert_true(arm.basis.z.normalized().z > 0.9, "the tom hangs toward the drummer")


func test_cymbal_on_a_selected_rack_gets_a_cymbal_arm() -> void:
	var r := PlanAdd.plan(_rack_doc(), "cymbal", "rack", Vector2.ZERO)
	assert_eq(_types_of(r), ["multi_clamp", "cymbal_arm", "cymbal"])


func test_pieces_added_to_a_rack_spread_out() -> void:
	var s := KitStore.new(_rack_doc())
	var a := s.add_items(PlanAdd.plan(s.doc, "rack_tom", "rack", Vector2.ZERO)["specs"])
	var b := s.add_items(PlanAdd.plan(s.doc, "rack_tom", "rack", Vector2.ZERO)["specs"])
	var pa: Dictionary = KitDoc.find_item(s.doc, a[0])["placement"]
	var pb: Dictionary = KitDoc.find_item(s.doc, b[0])["placement"]
	assert_true(pa["socket"] != pb["socket"] or absf(pa["along"] - pb["along"]) > 0.1, "second clamp not on top of the first")


func test_clamp_on_a_vertical_tube_keeps_its_defaults() -> void:
	var d := KitDoc.new_doc()
	d["items"] = [{"id": "st", "type": "straight_cymbal_stand", "params": _t("straight_cymbal_stand").defaults(), "placement": KitDoc.floor_placement(0, 0), "locked": false}]
	var r := PlanAdd.plan(d, "cymbal_arm", "st", Vector2.ZERO)
	assert_eq(_types_of(r), ["multi_clamp", "cymbal_arm"])
	assert_eq(r["specs"][0]["params"], {})
	assert_near(r["specs"][0]["placement"]["spin"], 0.0)
