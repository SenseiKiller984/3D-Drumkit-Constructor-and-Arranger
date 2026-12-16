extends TestCase
## Jingles, chain sizzlers, low-volume and jingle-ring hi-hats.

const IN := 0.0254


func _t(id: String) -> PartType:
	return PartRegistry.get_type(id)


func _with(id: String, over: Dictionary) -> Dictionary:
	return _t(id).defaults().merged(over, true)


## Every vertex of the meshes named `name` under root, in root's space.
func _points(root: Node3D, name: String) -> PackedVector3Array:
	var out := PackedVector3Array()
	for n in root.find_children(name, "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		var xf := Transform3D.IDENTITY
		var cur: Node = mi
		while cur != root:
			xf = (cur as Node3D).transform * xf
			cur = cur.get_parent()
		for s in mi.mesh.get_surface_count():
			for v in mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
				out.append(xf * v)
	return out


func test_jingle_pairs_by_size() -> void:
	Detail.set_level("high")
	for row in [[10.0, 6], [16.0, 8], [20.0, 12]]:
		var c := _t("crash_cymbal").build(_with("crash_cymbal", {"size": row[0], "jingles": true}))
		assert_eq(Detail.count(c, "jingle"), row[1], "%s in" % row[0])
		c.free()
	var plain := _t("crash_cymbal").build(_with("crash_cymbal", {}))
	assert_eq(Detail.count(plain, "jingle"), 0)
	plain.free()


func test_chain_lies_on_the_bow_and_hangs_past_the_edge() -> void:
	for level in ["normal", "high"]:
		Detail.set_level(level)
		for inverted in [false, true]:
			var tag := "%s%s" % [level, " upside down" if inverted else ""]
			var p := _with("ride_cymbal", {"chain": true, "inverted": inverted})
			var c := _t("ride_cymbal").build(p)
			var prof := CymbalMesh.mesh_profile("ride", p["size"], p["weight"])
			var top := CymbalMesh.top_y(prof)
			var big_r: float = p["size"] * IN * 0.5
			var pts := _points(c, "Chain")
			assert_true(pts.size() > 0, tag)
			var low := 0.0
			for v in pts:
				var r := Vector2(v.x, v.z).length()
				if r < CymbalMesh.HOLE_R * 3.0 or r > big_r - 0.003:
					continue
				var surface := top - CymbalMesh.underside_y(prof, r) if inverted else CymbalMesh.surface_y(prof, r)
				low = minf(low, v.y - surface)
			assert_true(low >= -0.0005, "%s: %.4f below the surface" % [tag, low])
			var box := MeshKit.aabb_of(c)
			assert_true(maxf(box.end.x, maxf(-box.position.x, maxf(box.end.z, -box.position.z))) > big_r + 0.002, "%s: hangs past the edge" % tag)
			c.free()


func test_hihat_low_volume_cuts_both_cymbals_in_high() -> void:
	Detail.set_level("high")
	var h := _t("hihat_cymbals").build(_with("hihat_cymbals", {"low_volume": true}))
	var cut := 0
	for n in h.find_children("*", "MeshInstance3D", true, false):
		var m := (n as MeshInstance3D).material_override as ShaderMaterial
		if m != null and m.get_meta("cymbal_holes", false) and m.get_shader_parameter("use_lattice") and m.get_shader_parameter("cut"):
			cut += 1
	assert_eq(cut, 2)
	h.free()


func test_jingle_ring_sits_above_the_top_cymbal() -> void:
	for level in ["normal", "high"]:
		Detail.set_level(level)
		var t := _t("hihat_cymbals") as HihatCymbals
		var p := _with("hihat_cymbals", {"jingle_ring": true})
		var h := t.build(p)
		var rings := h.find_children("JingleRing", "Node3D", true, false)
		assert_eq(rings.size(), 1, level)
		var box := MeshKit.aabb_of_node(rings[0] as Node3D)
		var ring_r := 6.3 * IN * 0.5
		assert_near(box.size.x, 6.3 * IN, 0.01, level)
		var top := CymbalMesh.profile("hihat", p["size"], p["top_weight"])
		assert_true(box.position.y > t.top_origin_y(p) + CymbalMesh.surface_y(top, ring_r), "%s: above the top cymbal" % level)
		if level == "high":
			assert_eq(Detail.count(h, "jingle"), 12)
		h.free()


func test_extras_leave_strike_points_alone() -> void:
	for id in ["crash_cymbal", "ride_cymbal", "splash_cymbal"]:
		var t := _t(id)
		assert_eq(t.strike_points(t.defaults()), t.strike_points(_with(id, {"jingles": true, "chain": true})), id)
	var h := _t("hihat_cymbals")
	assert_eq(h.strike_points(h.defaults()), h.strike_points(_with("hihat_cymbals", {"low_volume": true, "jingle_ring": true})))


func test_every_single_cymbal_has_jingles_and_chain() -> void:
	for id in Cymbal.SINGLES:
		var t := _t(id)
		assert_eq(t.param("jingles").label, "Jingles", id)
		assert_eq(t.param("chain").label, "Chain sizzler", id)
		assert_eq(t.param("chain").group, "Extras", id)
	assert_eq(_t("hihat_cymbals").param("jingle_ring").label, "Jingle ring")
	assert_eq(_t("hihat_cymbals").param("low_volume").group, "Extras")


func test_label_with_every_extra() -> void:
	var c := _t("crash_cymbal")
	var all := _with("crash_cymbal", {"holes": "perforated", "low_volume": true, "rivets": true, "jingles": true, "chain": true, "inverted": true})
	assert_eq(c.parts_label(all, "in"), "Crash cymbal 18 in, low volume, with perforations, rivets, jingles and a chain sizzler")
	assert_eq(c.parts_label(_with("crash_cymbal", {"chain": true}), "in"), "Crash cymbal 18 in with a chain sizzler")
	var h := _t("hihat_cymbals")
	assert_eq(h.parts_label(_with("hihat_cymbals", {"low_volume": true, "jingle_ring": true}), "in"), "Hi-hat cymbals 14 in (pair), low volume, with a jingle ring")
	assert_eq(h.parts_label(_with("hihat_cymbals", {"low_volume": true}), "in"), "Hi-hat cymbals 14 in (pair), low volume")
	assert_eq(h.parts_label(h.defaults(), "in"), "Hi-hat cymbals 14 in (pair)")


## Rivets keep clear of holes: none sits in a hole or on its edge (in High it
## would hang in the air), and all six stay on every size and pattern.
func test_rivets_keep_clear_of_holes() -> void:
	for pattern in ["trash", "o_zone", "perforated"]:
		for size in range(6, 27):
			var c := CymbalMesh.build("crash", size, "medium", "traditional", {"holes": pattern, "rivets": true})
			var rivets: Array[Vector3] = []
			for mi in c.find_children("*", "MeshInstance3D", true, false):
				if (mi as MeshInstance3D).get_aabb().size.x < 0.006 and mi.get_parent().get_parent() == c:
					rivets.append((mi as Node3D).position)
			assert_eq(rivets.size(), 6, "%s %d in: six rivets" % [pattern, size])
			for r in rivets:
				for h in CymbalHoles.layout(pattern, size):
					var gap := Vector2(r.x, r.z).distance_to(Vector2(h.x, h.y)) - h.z
					assert_true(gap >= 0.0025 + 0.001, "%s %d in: a rivet %.1f mm from a hole's edge" % [pattern, size, gap * 1000.0])
			c.free()
