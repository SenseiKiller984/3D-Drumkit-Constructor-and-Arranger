extends TestCase
## The bodhrán: an Irish frame drum with a goatskin head tacked over a deep
## wooden rim, hung on a tom stand like the frame drum. Also the natural skin
## head kind and the tack rings the world drums share.

const IN := 0.0254


func after_each() -> void:
	Detail.set_level("normal")


func _t() -> PartType:
	return PartRegistry.get_type("bodhran")


func _has() -> bool:
	assert_true(_t() != null, "bodhran is in the catalog")
	return _t() != null


func _with(over: Dictionary) -> Dictionary:
	return _t().defaults().merged(over, true)


## Bounds of the first node called `node_name` under `root`, in `root`'s space.
static func _bounds_in(root: Node3D, node_name: String) -> AABB:
	var n := root.find_child(node_name, true, false) as Node3D
	if n == null:
		return AABB(Vector3(INF, INF, INF), Vector3.ZERO)
	var xf := Transform3D.IDENTITY
	var up := n.get_parent() as Node3D
	while up != null and up != root:
		xf = up.transform * xf
		up = up.get_parent() as Node3D
	return xf * MeshKit.aabb_of_node(n)


func test_bodhran_entry() -> void:
	if not _has():
		return
	var t := _t()
	assert_eq(t.name, "Bodhrán")
	assert_eq(t.category, "drums")
	assert_eq(t.subcategory, "World drums")
	assert_eq(t.mounts_on, PackedStringArray([Socket.TOM_POST]))
	assert_eq(t.default_holder, "tom_stand")
	for row in [["diameter", 14.0, 20.0, 18.0], ["depth", 3.5, 5.5, 4.5]]:
		var d := t.param(row[0])
		assert_true(d != null, row[0])
		if d != null:
			assert_eq([d.min_value, d.max_value, d.default_value], [row[1], row[2], row[3]], row[0])
	var bar := t.param("cross_bar")
	assert_true(bar != null and bar.default_value == true, "cross-bar on by default")
	var top := t.param("top_head")
	assert_true(top != null and top.default_value == "skin", "head defaults to natural skin")
	if top != null:
		var want := []
		for o in WorldCommon.SKIN_HEADS:
			want.append(o[0])
		assert_eq(Array(top.option_values()), want, "skin head options")
	var p := t.defaults()
	var strikes := t.strike_points(p)
	assert_eq(strikes.size(), 1, "one strike point")
	if strikes.size() == 1:
		assert_eq(strikes[0]["id"], "batter")
		assert_true((strikes[0]["pos"] as Vector3).distance_to(Vector3(0, 4.5 * IN / 2, 0)) < 1e-4, "batter at the head")
	var r := 18 * IN / 2
	var h := 4.5 * IN
	assert_true(t.mount_offset(p).origin.distance_to(-DrumCommon.side_rod_end(r, h)) < 1e-6, "hung by a side bracket")
	assert_eq(t.parts_label(p, "in"), "Bodhrán 18 × 4.5 in")


func test_skin_head() -> void:
	Detail.set_level("normal")
	var m := Materials.head("skin")
	var want := Color8(222, 200, 160)
	assert_true(absf(m.albedo_color.r - want.r) < 0.01 and absf(m.albedo_color.g - want.g) < 0.01 and absf(m.albedo_color.b - want.b) < 0.01, "Normal skin colour: %s" % m.albedo_color)
	assert_eq(m.transparency, BaseMaterial3D.TRANSPARENCY_DISABLED, "Normal skin is opaque")
	assert_true(Pbr.head("skin").normal_enabled, "High skin has a grain")
	if not _has():
		return
	for level in ["normal", "high"]:
		Detail.set_level(level)
		var n := _t().build(_t().defaults())
		var head := n.find_child("TopHead", true, false) as MeshInstance3D
		assert_true(head != null, level + ": a top head")
		if head != null:
			var mat := head.material_override as StandardMaterial3D
			assert_true(mat != null and mat.albedo_color.is_equal_approx(Materials.head("skin").albedo_color), level + ": the head is skin")
		n.free()


func test_tack_rings() -> void:
	assert_eq(TackRing.count_for(0.2286), 57, "tacks round a 18 in head")
	assert_eq(TackRing.count_for(0.01), 12, "at least 12 tacks")
	var m := MeshKit.rod_mesh(0.02, 0.003)
	var xforms: Array[Transform3D] = [Transform3D.IDENTITY, Transform3D(Basis(), Vector3(0.1, 0, 0)), Transform3D(Basis(Vector3.RIGHT, 1.0), Vector3(0, 0.1, 0))]
	var rep := MeshKit.repeated(m, xforms)
	var one: int = (m.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var three: int = (rep.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	assert_eq(three, one * 3, "three copies")
	for level in ["normal", "high"]:
		Detail.set_level(level)
		var ring := TackRing.mesh(0.2, 2, 0.006)
		assert_eq(ring.get_meta("tacks", 0), 2 * TackRing.count_for(0.2), level + " tack count")
		assert_near(float(ring.get_meta("lathe_radius", 0.0)), 0.2036, 1e-6, level + " lathe radius")
		assert_near(ring.get_aabb().size.x * 0.5, 0.2036, 0.001, level + " half-width")


func test_tacks_round_the_rim() -> void:
	if not _has():
		return
	for d in [14.0, 20.0]:
		var r: float = d * IN / 2
		for level in ["normal", "high"]:
			Detail.set_level(level)
			var n := _t().build(_with({"diameter": d}))
			var tacks := n.find_child("Tacks", true, false) as MeshInstance3D
			assert_true(tacks != null, "%s in %s: tacks" % [d, level])
			if tacks != null:
				assert_eq(tacks.mesh.get_meta("tacks", 0), TackRing.count_for(r + 0.001), "%s in %s: one tack per 2.5 cm" % [d, level])
			n.free()


func test_cross_bar_switch() -> void:
	if not _has():
		return
	var p := _t().defaults()
	var r := 18 * IN / 2
	var h := 4.5 * IN
	for level in ["normal", "high"]:
		Detail.set_level(level)
		var n := _t().build(p)
		assert_true(n.find_child("CrossBar", true, false) != null, level + ": a cross-bar")
		var b := _bounds_in(n, "CrossBar")
		for x in [b.position.x, b.end.x]:
			for z in [b.position.z, b.end.z]:
				assert_true(Vector2(x, z).length() < r - 0.008, level + ": the bar stays inside the rim: %s" % b)
		assert_true(b.position.y > -h / 2 and b.end.y < h / 2, level + ": the bar is inside the depth: %s" % b)
		n.free()
		var off := _t().build(_with({"cross_bar": false}))
		assert_true(off.find_child("CrossBar", true, false) == null, level + ": no cross-bar when off")
		off.free()


func test_hangs_on_a_tom_stand() -> void:
	if not _has():
		return
	var plan := PlanAdd.plan(KitDoc.new_doc(), "bodhran", "", Vector2.ZERO)
	var specs: Array = plan.get("specs", [])
	var types: Array = specs.map(func(s): return s["type"])
	assert_true(types.has("tom_stand"), "comes on a tom stand: %s" % [types])
	assert_true(types.has("bodhran"), "and the bodhran: %s" % [types])
	assert_eq(KitStore.new().try_add(specs)["reason"], "", "the guard lets it in")


func test_search_finds_the_bodhran() -> void:
	if not _has():
		return
	for q in ["bodhran", "bodhrán", "irish frame drum", "goatskin"]:
		assert_true(CatalogPanel.matches(_t(), q), q)
