extends TestCase
## Rope-laced taiko: the shime-daiko (small, high, on a low angled stand) and
## the okedo-daiko (staved body, on a slanted stand), and the rope zig-zag
## that ties their heads together.

const IN := 0.0254


func after_each() -> void:
	Detail.set_level("normal")


func _shime() -> ShimeDaiko:
	return PartRegistry.get_type("shime_daiko") as ShimeDaiko


func _okedo() -> OkedoDaiko:
	return PartRegistry.get_type("okedo_daiko") as OkedoDaiko


func _has() -> bool:
	assert_true(_shime() != null, "shime_daiko is in the catalog")
	assert_true(_okedo() != null, "okedo_daiko is in the catalog")
	return _shime() != null and _okedo() != null


## Exact bounds of the vertices under the first node called `node_name`
## (the whole model when empty), in `root`'s space.
static func _verts_in(root: Node3D, node_name := "") -> AABB:
	var n: Node3D = root if node_name == "" else root.find_child(node_name, true, false) as Node3D
	if n == null:
		return AABB(Vector3(INF, INF, INF), Vector3.ZERO)
	var xf := Transform3D.IDENTITY
	var up := n
	while up != null and up != root:
		xf = up.transform * xf
		up = up.get_parent() as Node3D
	var acc := {"box": AABB(), "has": false}
	_walk(n, xf, acc)
	return acc["box"]


static func _walk(n: Node, xf: Transform3D, acc: Dictionary) -> void:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		var mesh := (n as MeshInstance3D).mesh
		for si in mesh.get_surface_count():
			for v in (mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
				var w := xf * v
				if acc["has"]:
					acc["box"] = (acc["box"] as AABB).expand(w)
				else:
					acc["box"] = AABB(w, Vector3.ZERO)
					acc["has"] = true
	for c in n.get_children():
		if c is Node3D:
			_walk(c, xf * (c as Node3D).transform, acc)


## The widest distance from the local Y axis of the vertices under `n`, in
## `n`'s own frame.
static func _widest(n: Node3D) -> float:
	var out := 0.0
	var stack: Array = [[n, Transform3D.IDENTITY]]
	while not stack.is_empty():
		var it: Array = stack.pop_back()
		var node: Node = it[0]
		var xf: Transform3D = it[1]
		if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
			var mesh := (node as MeshInstance3D).mesh
			for si in mesh.get_surface_count():
				for v in (mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
					var w := xf * v
					out = maxf(out, Vector2(w.x, w.z).length())
		for c in node.get_children():
			if c is Node3D:
				stack.append([c, xf * (c as Node3D).transform])
	return out


static func _ring_radius(root: Node3D, node_name: String) -> float:
	var n := root.find_child(node_name, true, false) as MeshInstance3D
	if n == null or not (n.mesh is TorusMesh):
		return -1.0
	var tm := n.mesh as TorusMesh
	return (tm.inner_radius + tm.outer_radius) * 0.5


func test_rope_zigzag() -> void:
	var pts := RopeLacing.zigzag_points(0.2, 0.1, 0.2, -0.1, 8)
	assert_eq(pts.size(), 17, "2 × pairs + 1 points")
	assert_true(pts[0].is_equal_approx(pts[16]), "closed")
	for i in pts.size():
		assert_near(pts[i].y, 0.1 if i % 2 == 0 else -0.1, 1e-6, "point %d on its ring" % i)
		assert_near(Vector2(pts[i].x, pts[i].z).length(), 0.2, 1e-6, "point %d at the ring's radius" % i)
	assert_true(pts[0].is_equal_approx(Vector3(0, 0.1, 0.2)), "angle 0 is +Z")
	for level in ["normal", "high"]:
		Detail.set_level(level)
		var m := RopeLacing.zigzag(0.2, 0.1, 0.2, -0.1, 8, 0.004)
		assert_near(float(m.get_meta("lathe_radius", 0.0)), 0.204, 1e-6, level + " lathe radius")


func test_shime_entry() -> void:
	if not _has():
		return
	var t := _shime()
	assert_eq(t.name, "Shime-daiko")
	assert_eq(t.subcategory, "World drums")
	assert_true(t.is_floor(), "on the floor")
	for row in [["diameter", 12.0, 16.0, 14.0], ["depth", 5.0, 7.0, 6.0]]:
		var d := t.param(row[0])
		assert_true(d != null and [d.min_value, d.max_value, d.default_value] == [row[1], row[2], row[3]], row[0])
	var tension := t.param("tension")
	assert_true(tension != null and Array(tension.option_values()) == ["rope", "bolts"] and tension.default_value == "rope", "rope or bolts")
	assert_true(t.param("top_head") != null and t.param("top_head").default_value == "skin", "skin heads")
	assert_eq(t.parts_label(t.defaults(), "in"), "Shime-daiko 14 × 6 in, rope")
	assert_eq(t.parts_label(t.defaults().merged({"tension": "bolts"}, true), "in"), "Shime-daiko 14 × 6 in, bolts")
	assert_eq(t.pairs(t.defaults().merged({"diameter": 13.0}, true)), 10)
	assert_eq(t.pairs(t.defaults()), 12)


func test_okedo_entry() -> void:
	if not _has():
		return
	var t := _okedo()
	assert_eq(t.name, "Okedo-daiko")
	assert_eq(t.subcategory, "World drums")
	assert_true(t.is_floor(), "on the floor")
	for row in [["diameter", 14.0, 30.0, 20.0], ["length", 16.0, 36.0, 24.0]]:
		var d := t.param(row[0])
		assert_true(d != null and [d.min_value, d.max_value, d.default_value] == [row[1], row[2], row[3]], row[0])
	assert_true(t.param("top_head") != null and t.param("top_head").default_value == "skin", "skin heads")
	assert_eq(t.parts_label(t.defaults(), "in"), "Okedo-daiko 20 × 24 in")
	var p := t.defaults()
	assert_near(t.body_r(p), 10 * IN - 0.025, 1e-6, "body inside the heads")
	assert_eq([t.staves(p), t.pairs(p)], [18, 8], "20 in: 18 staves, 8 pairs")
	var big := p.merged({"diameter": 30.0}, true)
	assert_near(t.body_r(big), 15 * IN * 0.92, 1e-6, "big body")
	assert_eq([t.staves(big), t.pairs(big)], [24, 12], "30 in: 24 staves, 12 pairs")


func test_shime_heads_wider_than_the_body() -> void:
	if not _has():
		return
	var t := _shime()
	for tension in ["rope", "bolts"]:
		var p := t.defaults().merged({"tension": tension}, true)
		var r := 14 * IN / 2
		for level in ["normal", "high"]:
			Detail.set_level(level)
			var n := t.build(p)
			var label := "%s %s" % [tension, level]
			var body := n.find_child("Body", true, false) as Node3D
			assert_true(body != null, label + ": a body")
			if body != null:
				assert_near(_widest(body), ShimeDaiko.BODY * r, 0.002, label + ": body radius")
			assert_near(_ring_radius(n, "TopRing"), r, 0.003, label + ": top ring")
			assert_near(_ring_radius(n, "BottomRing"), r, 0.003, label + ": bottom ring")
			if tension == "rope":
				assert_true(n.find_child("Rope", true, false) != null, label + ": rope")
				assert_true(n.find_child("Bolts", true, false) == null, label + ": no bolts")
			else:
				var bolts := n.find_child("Bolts", true, false)
				assert_true(bolts != null and bolts.get_child_count() == t.pairs(p) - 2, label + ": pairs − 2 bolts")
				assert_true(n.find_child("Rope", true, false) == null, label + ": no rope")
			n.free()


func test_shime_leans_to_the_player() -> void:
	if not _has():
		return
	var t := _shime()
	var axis := Vector3(0, cos(deg_to_rad(30.0)), sin(deg_to_rad(30.0)))
	assert_true(t.head_axis().distance_to(axis) < 1e-4, "head axis")
	for size in [[12.0, 5.0], [14.0, 6.0], [16.0, 7.0]]:
		var p := t.defaults().merged({"diameter": size[0], "depth": size[1]}, true)
		var s: Dictionary = t.strike_points(p)[0]
		assert_eq(s["id"], "head")
		assert_true((s["normal"] as Vector3).distance_to(axis) < 1e-4, "%s: leans 30° to the player" % [size])
		assert_near((s["pos"] as Vector3).y, ShimeDaiko.HEAD_Y, 0.002, "%s: head 55 cm up" % [size])
		for level in ["normal", "high"]:
			Detail.set_level(level)
			var n := t.build(p)
			var all := _verts_in(n)
			assert_true(all.position.y >= -0.001 and all.position.y <= 0.02, "%s %s: on the floor: %s" % [size, level, all.position.y])
			n.free()


func test_okedo_body_and_heads() -> void:
	if not _has():
		return
	var t := _okedo()
	for size in [[14.0, 16.0], [30.0, 36.0]]:
		var p := t.defaults().merged({"diameter": size[0], "length": size[1]}, true)
		var r: float = size[0] * IN / 2
		for level in ["normal", "high"]:
			Detail.set_level(level)
			var n := t.build(p)
			var label := "%s %s" % [size, level]
			assert_near(_ring_radius(n, "FrontRing"), r, 0.003, label + ": front ring")
			assert_near(_ring_radius(n, "BackRing"), r, 0.003, label + ": back ring")
			var body := n.find_child("Body", true, false) as Node3D
			assert_true(body != null and _widest(body) <= t.body_r(p) + 0.004, label + ": body inside the heads")
			var hoops := n.find_child("Hoops", true, false)
			assert_true(hoops != null and hoops.get_child_count() == 2, label + ": two hoops")
			var rope := n.find_child("Rope", true, false) as MeshInstance3D
			assert_true(rope != null, label + ": rope")
			if rope != null:
				assert_near(float(rope.mesh.get_meta("lathe_radius", 0.0)), r + 0.005, 1e-6, label + ": rope round the heads")
			n.free()


func test_okedo_rests_on_its_stand() -> void:
	if not _has():
		return
	var t := _okedo()
	var axis := TaikoStand.axis("naname")
	for size in [[14.0, 16.0], [30.0, 36.0]]:
		var p := t.defaults().merged({"diameter": size[0], "length": size[1]}, true)
		var length: float = size[1] * IN
		var c := t.centre(p)
		var r: float = size[0] * IN * 0.5
		var radii: Array[float] = [t.rope_depth(p, -0.3 * length), t.rope_depth(p, 0.3 * length)]
		for rest in radii:
			var legs_low := r * cos(PI / t.pairs(p)) + OkedoDaiko.ROPE_R
			assert_true(rest >= legs_low - 1e-6 and rest <= r + OkedoDaiko.ROPE_R + 1e-6, "%s: it rests on its rope (%.4f)" % [size, rest])
		var pts := TaikoStand.cradle_points("naname", length, radii, c)
		for i in pts.size():
			var off := pts[i] - c
			assert_near((off - axis * off.dot(axis)).length(), radii[i], 1e-4, "%s: cradle under the rope" % [size])
		var s: Dictionary = t.strike_points(p)[0]
		assert_true((s["normal"] as Vector3).distance_to(axis) < 1e-4, "%s: head up to the player" % [size])
		assert_true((s["pos"] as Vector3).distance_to(c + axis * length / 2) < 1e-4, "%s: strike at the head" % [size])
		for level in ["normal", "high"]:
			Detail.set_level(level)
			var n := t.build(p)
			var label := "%s %s" % [size, level]
			assert_near(_verts_in(n, "Drum").position.y, TaikoStand.NANAME_LOW, 0.003, label + ": the back head's rim is the lowest point")
			assert_true(_verts_in(n).position.y >= -0.001, label + ": nothing under the floor")
			n.free()


## The okedo rests on its rope: nothing of the drum, rope included, is inside
## a crossbar, and each bar's top meets the rope. The
## rope's legs are straight from ring to ring, so its centre line is sampled.
func test_okedo_rope_clears_its_crossbars() -> void:
	if not _has():
		return
	var t := _okedo()
	for size in [[14.0, 16.0], [20.0, 24.0], [30.0, 36.0]]:
		var p := t.defaults().merged({"diameter": size[0], "length": size[1]}, true)
		var r: float = size[0] * IN * 0.5
		var ring_s: float = size[1] * IN * 0.5 + OkedoDaiko.SKIN_OUT - WorldCommon.WRAP
		var zig := RopeLacing.zigzag_points(r, ring_s, r, -ring_s, t.pairs(p))
		for level in ["normal", "high"]:
			Detail.set_level(level)
			var n := t.build(p)
			var label := "%s %s" % [size, level]
			var frame := (n.find_child("Drum", true, false) as Node3D).transform
			var line := PackedVector3Array()
			for k in zig.size() - 1:
				for j in 201:
					line.append(frame * zig[k].lerp(zig[k + 1], float(j) / 200.0))
			var drum := DrumContact.points(n, "Drum")
			for i in 2:
				var bar := DrumContact.bounds(DrumContact.points(n, "Cradle%d" % (i + 1)))
				assert_eq(DrumContact.inside(drum, bar), 0, label + ": nothing of the drum inside crossbar %d" % (i + 1))
				assert_eq(DrumContact.near(line, bar, OkedoDaiko.ROPE_R - 0.001), 0, label + ": the rope clears crossbar %d" % (i + 1))
				var gap := DrumContact.lowest_over(line, bar) - OkedoDaiko.ROPE_R - bar.end.y
				assert_true(gap >= -0.001 and gap <= 0.003, label + ": crossbar %d meets the rope (gap %.4f m)" % [i + 1, gap])
			n.free()


func test_search_finds_the_rope_taiko() -> void:
	if not _has():
		return
	for q in ["shime", "shime daiko", "rope"]:
		assert_true(CatalogPanel.matches(_shime(), q), "shime: " + q)
	for q in ["okedo", "rope"]:
		assert_true(CatalogPanel.matches(_okedo(), q), "okedo: " + q)
	assert_true(CatalogPanel.matches(_shime(), "taiko") and CatalogPanel.matches(_okedo(), "taiko"), "taiko finds both")
