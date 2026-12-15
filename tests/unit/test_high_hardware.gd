extends TestCase
## High detail stands, pedals, throne, racks and clamps (spec §8.3 "Stands and hardware").


func before_each() -> void:
	Detail.set_level("high")


func _build(type_id: String, over: Dictionary = {}) -> Node3D:
	var t := PartRegistry.get_type(type_id)
	var p := t.defaults()
	p.merge(over, true)
	return t.build(p)


func _tagged(root: Node, kind: String) -> Array[Node]:
	var out: Array[Node] = []
	if root.get_meta("detail_part", "") == kind:
		out.append(root)
	for c in root.get_children():
		out.append_array(_tagged(c, kind))
	return out


func _is_tiny(n: Node) -> bool:
	while n != null:
		if n.get_meta("detail_tiny", false):
			return true
		n = n.get_parent()
	return false


## The first material found on `n` or under it.
func _material(n: Node) -> Material:
	if n is MeshInstance3D and (n as MeshInstance3D).material_override != null:
		return (n as MeshInstance3D).material_override
	for c in n.get_children():
		var m := _material(c)
		if m != null:
			return m
	return null


func test_tripod_detail() -> void:
	var t := StandKit.tripod(55, 30, "chrome", "double")
	assert_eq(Detail.count(t, "leg_hinge"), 3)
	assert_true(Detail.count(t, "rivet") >= 6, "rivets: %d" % Detail.count(t, "rivet"))
	assert_eq(Detail.count(t, "rubber_foot"), 3)
	t.free()


func test_telescoping_detail() -> void:
	var t := StandKit.telescoping(90, "chrome", 3)
	assert_eq(Detail.count(t, "memory_lock"), 2)
	assert_eq(Detail.count(t, "key_bolt"), 2)
	assert_eq(Detail.count(t, "end_cap"), 1)
	assert_eq(Detail.count(t, "bushing"), 2)
	t.free()


func test_wing_bolt_has_wings() -> void:
	var w := StandKit.wing_bolt("chrome", Vector3.ZERO, Vector3.RIGHT)
	assert_eq(Detail.count(w, "wing"), 2)
	w.free()


func test_ratchet_teeth() -> void:
	var t := StandKit.tilter("chrome")
	assert_eq(Detail.count(t, "ratchet_teeth"), 1)
	t.free()
	var b := StandKit.boom(45, "chrome", true)
	assert_true(Detail.count(b, "ratchet_teeth") >= 1, "boom clamp has a ratchet face")
	b.free()
	var s := _build("snare_stand")
	assert_true(Detail.count(s, "ratchet_teeth") >= 1, "snare basket has an angle ratchet")
	s.free()


func test_kick_pedal_drive_variants() -> void:
	var chain := _build("kick_pedal", {"drive": "chain"})
	assert_true(Detail.count(chain, "chain_link") >= 12, "chain links: %d" % Detail.count(chain, "chain_link"))
	assert_eq(Detail.count(chain, "sprocket"), 1)
	var belt := _build("kick_pedal", {"drive": "belt"})
	assert_eq(Detail.count(belt, "belt"), 1)
	assert_eq(Detail.count(belt, "cam"), 1)
	assert_eq(Detail.count(belt, "chain_link"), 0)
	var direct := _build("kick_pedal", {"drive": "direct"})
	assert_eq(Detail.count(direct, "direct_link"), 1)
	for n in [chain, belt, direct]:
		assert_eq(Detail.count(n, "spring_coil"), 1)
		assert_eq(Detail.count(n, "beater_head"), 1)
		assert_eq(Detail.count(n, "footboard"), 1)
		assert_eq(Detail.count(n, "heel_hinge"), 1)
		assert_eq(Detail.count(n, "hoop_clamp_screw"), 1)
		n.free()
	var double := _build("kick_pedal", {"style": "double"})
	assert_eq(Detail.count(double, "u_joint"), 2)
	assert_eq(Detail.count(double, "footboard"), 2)
	double.free()


func test_footboard_has_grip() -> void:
	var k := _build("kick_pedal")
	var boards := _tagged(k, "footboard")
	assert_eq(boards.size(), 1)
	if boards.size() == 1:
		var m := _material(boards[0]) as StandardMaterial3D
		assert_true(m != null and m.normal_texture == SurfaceMaps.get_map("grip_normal"), "footboard uses the grip map")
	k.free()


func test_beater_heads_by_kind() -> void:
	var felt := _build("kick_pedal", {"beater": "felt"})
	var plastic := _build("kick_pedal", {"beater": "plastic"})
	var wood := _build("kick_pedal", {"beater": "wood"})
	for n in [felt, plastic, wood]:
		assert_eq(_tagged(n, "beater_head").size(), 1)
	if _tagged(felt, "beater_head").is_empty() or _tagged(plastic, "beater_head").is_empty() or _tagged(wood, "beater_head").is_empty():
		for n in [felt, plastic, wood]:
			n.free()
		return
	var mf := _material(_tagged(felt, "beater_head")[0]) as StandardMaterial3D
	var mp := _material(_tagged(plastic, "beater_head")[0]) as StandardMaterial3D
	var mw := _material(_tagged(wood, "beater_head")[0]) as StandardMaterial3D
	assert_eq(mf.normal_texture, SurfaceMaps.get_map("felt_normal"), "felt beater is felt")
	assert_true(mp.roughness <= 0.5, "plastic beater is smooth: %.2f" % mp.roughness)
	assert_eq(mw.albedo_texture, SurfaceMaps.get_map("wood_albedo"), "wood beater shows grain")
	felt.free()
	plastic.free()
	wood.free()


func test_hihat_stand_detail() -> void:
	var h := _build("hihat_stand")
	assert_eq(Detail.count(h, "pull_rod"), 1)
	assert_eq(Detail.count(h, "spring_housing"), 1)
	assert_eq(Detail.count(h, "footboard"), 1)
	assert_true(Detail.count(h, "chain_link") >= 6, "hi-hat pedal chain: %d" % Detail.count(h, "chain_link"))
	h.free()


## The bottom cymbal seat stands on a tilter post at the top of the tube: no
## gap between the tube's top (h − 3 cm) and the seat's underside (h − 1.2 cm).
func test_hihat_seat_sits_on_its_tube() -> void:
	for over in [{"height": 70.0}, {"height": 110.0, "legs": "two"}, {"height": 90.0, "tilt": 15.0}]:
		var s := _build("hihat_stand", over)
		var h: float = over["height"] / 100.0
		var posts := _tagged(s, "seat_post")
		assert_eq(posts.size(), 1, "seat post at %s" % [over])
		if posts.size() == 1:
			var b := MeshKit.aabb_of_node(posts[0])
			assert_true(b.position.y <= h - 0.03 + 0.001 and b.end.y >= h - 0.012 - 0.001, "seat post %.3f..%.3f spans the gap at %s" % [b.position.y, b.end.y, over])
			assert_true(b.size.x >= 0.016 and b.size.x <= 0.03, "seat post is wider than the pull rod: %.3f" % b.size.x)
			assert_true(absf(b.get_center().x) < 0.002 and absf(b.get_center().z) < 0.002, "seat post on the tube's axis")
		s.free()
	Detail.set_level("normal")
	var n := _build("hihat_stand")
	assert_eq(_tagged(n, "seat_post").size(), 0, "no seat post in Normal")
	n.free()

func test_throne_detail() -> void:
	for seat in ["round", "saddle"]:
		var t := _build("throne", {"seat": seat})
		assert_true(Detail.count(t, "seat_panel") >= 4, "%s seat panels: %d" % [seat, Detail.count(t, "seat_panel")])
		assert_true(Detail.count(t, "piping") >= 1, "%s seat piping" % seat)
		assert_eq(Detail.count(t, "height_lock"), 1)
		t.free()


func test_snare_stand_cradles() -> void:
	var s := _build("snare_stand")
	assert_eq(Detail.count(s, "cradle_tip"), 3)
	s.free()


func test_rack_clamps_have_t_bolts() -> void:
	var r := _build("drum_rack")
	var clamps := Detail.count(r, "rack_clamp")
	assert_true(clamps >= 4, "rack clamps: %d" % clamps)
	assert_true(Detail.count(r, "t_bolt") >= clamps, "t-bolts %d for %d clamps" % [Detail.count(r, "t_bolt"), clamps])
	assert_true(Detail.count(r, "end_cap") >= 2, "end caps: %d" % Detail.count(r, "end_cap"))
	r.free()


func test_small_hardware_is_tiny() -> void:
	var nodes: Array[Node] = []
	var k := _build("kick_pedal", {"drive": "chain"})
	var t := StandKit.tripod(55, 30, "chrome", "double")
	var s := StandKit.telescoping(90, "chrome", 3)
	for kind in ["chain_link", "rivet", "key_bolt"]:
		for root in [k, t, s]:
			nodes.append_array(_tagged(root, kind))
	assert_true(nodes.size() > 0, "found small parts")
	for n in nodes:
		assert_true(_is_tiny(n), "%s is tiny" % n.get_meta("detail_part"))
	k.free()
	t.free()
	s.free()


func test_normal_has_no_detail_parts() -> void:
	Detail.set_level("normal")
	var k := _build("kick_pedal")
	assert_eq(Detail.count(k, "chain_link"), 0)
	assert_eq(Detail.count(k, "footboard"), 0)
	k.free()
	var w := StandKit.wing_bolt("chrome", Vector3.ZERO, Vector3.RIGHT)
	assert_eq(Detail.count(w, "wing"), 0)
	w.free()
