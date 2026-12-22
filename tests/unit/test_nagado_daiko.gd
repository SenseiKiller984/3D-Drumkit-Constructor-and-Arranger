extends TestCase
## The nagado-daiko: a Japanese barrel taiko with tacked skin heads, on a
## slanted (naname) or low flat (beta) wooden stand.

const IN := 0.0254


func after_each() -> void:
	Detail.set_level("normal")


func _t() -> NagadoDaiko:
	return PartRegistry.get_type("nagado_daiko") as NagadoDaiko


func _has() -> bool:
	assert_true(_t() != null, "nagado_daiko is in the catalog")
	return _t() != null


func _with(over: Dictionary) -> Dictionary:
	return _t().defaults().merged(over, true)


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


func test_nagado_entry() -> void:
	if not _has():
		return
	var t := _t()
	assert_eq(t.name, "Nagado-daiko")
	assert_eq(t.category, "drums")
	assert_eq(t.subcategory, "World drums")
	assert_true(t.is_floor(), "stands on the floor")
	var p := t.defaults()
	assert_eq(t.sockets(p).size(), 0, "no sockets")
	var d := t.param("diameter")
	assert_true(d != null and [d.min_value, d.max_value, d.default_value] == [12.0, 36.0, 18.0], "head diameter 12–36 (18)")
	var stand := t.param("stand")
	assert_true(stand != null and Array(stand.option_values()) == ["naname", "beta"] and stand.default_value == "naname", "stand naname/beta")
	var top := t.param("top_head")
	assert_true(top != null and top.default_value == "skin", "skin heads")
	assert_eq(t.parts_label(p, "in"), "Nagado-daiko 18 in on a slanted stand")
	assert_eq(t.parts_label(_with({"stand": "beta"}), "in"), "Nagado-daiko 18 in on a low flat stand")


func test_barrel_bulges_and_heads_are_tacked() -> void:
	if not _has():
		return
	for row in [[12.0, 1], [18.0, 1], [36.0, 2]]:
		var p := _with({"diameter": row[0]})
		var r: float = row[0] * IN / 2
		var t := _t()
		var length := t.length_m(p)
		assert_near(length, 1.15 * row[0] * IN, 1e-6, "%s in length" % row[0])
		assert_near(t.belly_r(p), 1.22 * r, 1e-6, "%s in belly" % row[0])
		assert_near(t.radius_at(p, length / 2), r, 1e-6, "%s in front end" % row[0])
		assert_near(t.radius_at(p, -length / 2), r, 1e-6, "%s in back end" % row[0])
		assert_near(t.radius_at(p, 0.0), t.belly_r(p), 1e-6, "%s in belly at the middle" % row[0])
		assert_eq(t.rows(p), row[1], "%s in rows" % row[0])
		var want: int = row[1] * TackRing.count_for(t.radius_at(p, length / 2 - 0.025) + 0.002)
		for level in ["normal", "high"]:
			Detail.set_level(level)
			var n := t.build(p)
			var label := "%s in %s" % [row[0], level]
			var tacks := n.find_children("Tacks", "MeshInstance3D", true, false)
			assert_eq(tacks.size(), 2, label + ": a tack ring at each head")
			for m in tacks:
				assert_eq((m as MeshInstance3D).mesh.get_meta("tacks", 0), want, label + ": tacks")
			var h1 := _verts_in(n, "Handle1")
			var h2 := _verts_in(n, "Handle2")
			assert_true(h1.get_center().x > 0.1 * r and h2.get_center().x < -0.1 * r, label + ": handles either side: %s %s" % [h1, h2])
			n.free()


func test_slanted_stand_tilts_the_head_to_the_player() -> void:
	if not _has():
		return
	var axis := Vector3(0, sin(deg_to_rad(30.0)), cos(deg_to_rad(30.0)))
	for dia in [12.0, 18.0, 36.0]:
		var p := _with({"diameter": dia})
		var s: Dictionary = _t().strike_points(p)[0]
		assert_true((s["normal"] as Vector3).distance_to(axis) < 1e-4, "%s in head faces the player and up" % dia)
		assert_true((s["pos"] as Vector3).distance_to(_t().centre(p) + axis * _t().length_m(p) / 2) < 1e-4, "%s in strike at the head" % dia)
		assert_eq(s["id"], "head")
		for level in ["normal", "high"]:
			Detail.set_level(level)
			var n := _t().build(p)
			assert_near(_verts_in(n, "Barrel").position.y, TaikoStand.NANAME_LOW, 0.003, "%s in %s: barrel's lowest point" % [dia, level])
			n.free()


func test_low_flat_stand_lays_it_level() -> void:
	if not _has():
		return
	for dia in [12.0, 18.0, 36.0]:
		var p := _with({"diameter": dia, "stand": "beta"})
		var s: Dictionary = _t().strike_points(p)[0]
		assert_true((s["normal"] as Vector3).distance_to(Vector3(0, 0, 1)) < 1e-4, "%s in head upright, facing the player" % dia)
		for level in ["normal", "high"]:
			Detail.set_level(level)
			var n := _t().build(p)
			assert_near(_verts_in(n, "Barrel").position.y, TaikoStand.BETA_LOW, 0.003, "%s in %s: barrel's lowest point" % [dia, level])
			n.free()


func test_the_stand_carries_the_barrel() -> void:
	if not _has():
		return
	for stand in ["naname", "beta"]:
		for dia in [12.0, 36.0]:
			var p := _with({"diameter": dia, "stand": stand})
			var t := _t()
			var length := t.length_m(p)
			var centre := t.centre(p)
			var axis := TaikoStand.axis(stand)
			var radii: Array[float] = [t.radius_at(p, -0.3 * length), t.radius_at(p, 0.3 * length)]
			var pts := TaikoStand.cradle_points(stand, length, radii, centre)
			assert_eq(pts.size(), 2, "two cradle points")
			for i in pts.size():
				var s := -0.3 * length if i == 0 else 0.3 * length
				var off := pts[i] - centre
				var from_axis := (off - axis * off.dot(axis)).length()
				assert_near(from_axis, t.radius_at(p, s), 0.002, "%s %s in cradle %d on the barrel" % [stand, dia, i + 1])
			for level in ["normal", "high"]:
				Detail.set_level(level)
				var n := t.build(p)
				var label := "%s %s in %s" % [stand, dia, level]
				var all := _verts_in(n)
				assert_true(all.position.y >= -0.001 and all.position.y <= 0.02, label + ": stands on the floor: %s" % all.position.y)
				var barrel := _verts_in(n, "Barrel")
				var st := _verts_in(n, "Stand")
				assert_true(st.position.x >= barrel.position.x - 0.15 and st.end.x <= barrel.end.x + 0.15
					and st.position.z >= barrel.position.z - 0.15 and st.end.z <= barrel.end.z + 0.15, label + ": the stand stays under the drum: %s vs %s" % [st, barrel])
				n.free()


## The barrel sits on each crossbar, not in it: nothing of the drum is inside
## a bar, and the bar's top meets the barrel's underside where it is lowest
## over the bar's depth (on the slanted stand the underside slopes across it).
func test_the_barrel_sits_on_its_crossbars() -> void:
	if not _has():
		return
	var t := _t()
	for stand in ["naname", "beta"]:
		for dia in [12.0, 18.0, 36.0]:
			var p := _with({"diameter": dia, "stand": stand})
			var length := t.length_m(p)
			var c := t.centre(p)
			var ax := TaikoStand.axis(stand)
			var up := TaikoStand.up_of(stand)
			var under := PackedVector3Array()  # the barrel's true lowest line
			for k in 801:
				var s := -length * 0.5 + float(k) * length / 800.0
				under.append(c + ax * s - up * t.radius_at(p, s))
			for level in ["normal", "high"]:
				Detail.set_level(level)
				var n := t.build(p)
				var label := "%s %s in %s" % [stand, dia, level]
				var drum := DrumContact.points(n, "Drum")
				for i in 2:
					var bar := DrumContact.bounds(DrumContact.points(n, "Cradle%d" % (i + 1)))
					assert_eq(DrumContact.inside(drum, bar), 0, label + ": nothing of the drum inside crossbar %d" % (i + 1))
					var gap := DrumContact.lowest_over(under, bar) - bar.end.y
					assert_true(gap >= -0.001 and gap <= 0.002, label + ": crossbar %d meets the barrel's underside (gap %.4f m)" % [i + 1, gap])
				n.free()


func test_search_finds_the_nagado() -> void:
	if not _has():
		return
	for q in ["taiko", "nagado", "chu daiko", "naname", "beta"]:
		assert_true(CatalogPanel.matches(_t(), q), q)


## A second row of tacks on a big drum sits on the barrel, not inside it.
func test_second_row_of_tacks_sits_on_the_barrel() -> void:
	if not _has():
		return
	var p := _with({"diameter": 36.0})
	var t := _t()
	var length := t.length_m(p)
	var first := TackRing.mesh(0.4, 2, 0.006, 0.005)
	var flat := TackRing.mesh(0.4, 2, 0.006)
	assert_near(float(first.get_meta("lathe_radius", 0.0)), 0.4 + 0.005 + 0.0036, 1e-6, "flared rings reach their last row")
	assert_near(float(flat.get_meta("lathe_radius", 0.0)), 0.4036, 1e-6, "flat rings unchanged")
	Detail.set_level("high")
	var n := t.build(p)
	var ring := n.find_children("Tacks", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var second_y := length / 2 - 0.025 - TackRing.ROW_GAP
	var need := t.radius_at(p, second_y)
	var lowest_row_r := INF
	for v in (ring.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
		var w := ring.transform * v
		if w.y < length / 2 - 0.025 - TackRing.ROW_GAP * 0.5:
			lowest_row_r = minf(lowest_row_r, Vector2(w.x, w.z).length())
	assert_true(lowest_row_r >= need - 0.0005, "second-row tacks sit on the barrel: %s vs %s" % [lowest_row_r, need])
	n.free()
