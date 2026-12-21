extends TestCase
## The tabor: a rope-tension field drum with tall wooden hoops, a rope
## zig-zag gathered by leather tugs, and gut snares under the bottom head. It
## sits in a snare stand's basket by its bottom hoop.

const IN := 0.0254


func after_each() -> void:
	Detail.set_level("normal")


func _t() -> PartType:
	return PartRegistry.get_type("tabor")


func _has() -> bool:
	assert_true(_t() != null, "tabor is in the catalog")
	return _t() != null


func _range(key: String) -> Array:
	var d := _t().param(key)
	return [d.min_value, d.max_value, d.default_value] if d != null else []


func _p(over: Dictionary) -> Dictionary:
	return _t().defaults().merged(over, true)


## Exact bounds of the vertices under `n`, in `root`'s space.
static func _verts_of(root: Node3D, n: Node3D) -> AABB:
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


static func _first_mesh(n: Node) -> MeshInstance3D:
	if n is MeshInstance3D:
		return n
	for c in n.get_children():
		var m := _first_mesh(c)
		if m != null:
			return m
	return null


## Distance from `p` to the segment a–b.
static func _to_segment(p: Vector3, a: Vector3, b: Vector3) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return p.distance_to(a + ab * t)


func test_tabor_entry() -> void:
	if not _has():
		return
	var t := _t()
	assert_eq(t.name, "Tabor")
	assert_eq(t.subcategory, "World drums")
	assert_eq(Array(t.mounts_on), [Socket.SNARE_BASKET])
	assert_eq(t.default_holder, "snare_stand")
	assert_eq(_range("diameter"), [12.0, 18.0, 14.0])
	assert_eq(_range("depth"), [8.0, 16.0, 12.0])
	assert_eq(t.param("top_head").default_value, "skin")
	assert_eq(t.param("bottom_head").default_value, "skin")
	assert_eq(t.param("top_head").label, "Batter head")
	assert_eq(t.param("bottom_head").label, "Snare-side head")
	assert_eq(t.param("finish").default_value, "wood_natural")
	assert_eq(t.param("color").default_value, "#9a6a3a")
	assert_true(t.param("shell") == null, "no shell choice: a tabor is wood")
	assert_eq(t.parts_label(t.defaults(), "in"), "Tabor 14 × 12 in")
	var p := t.defaults()
	var s: Dictionary = t.strike_points(p)[0]
	assert_true((s["pos"] as Vector3).distance_to(Vector3(0, 6.0 * IN, 0)) < 1e-6, "strike at the batter: %s" % [s])


func test_rope_and_tugs() -> void:
	if not _has():
		return
	var t := _t() as Tabor
	for size in [[12.0, 8.0], [18.0, 16.0]]:
		var p := _p({"diameter": size[0], "depth": size[1]})
		var r: float = size[0] * IN * 0.5
		var h: float = size[1] * IN
		var pairs := t.pairs(p)
		assert_eq(pairs, 8 if size[0] < 15.0 else 10, "%s: pairs" % [size])
		var legs := RopeLacing.zigzag_points(r + Tabor.HOOP_OUT + 0.003, h * 0.5 + 0.01, r + Tabor.HOOP_OUT + 0.003, -(h * 0.5 + 0.01), pairs)
		for level in ["normal", "high"]:
			Detail.set_level(level)
			var label := "%s %s" % [size, level]
			var n := t.build(p)
			var tugs := n.find_child("Tugs", true, false) as Node3D
			assert_true(tugs != null and tugs.get_child_count() == pairs, label + ": a tug per pair")
			if tugs != null:
				for i in tugs.get_child_count():
					var c := _verts_of(n, tugs.get_child(i) as Node3D).get_center()
					# The two legs that meet at bottom point 2i + 1.
					var d1 := _to_segment(c, legs[2 * i], legs[2 * i + 1])
					var d2 := _to_segment(c, legs[2 * i + 1], legs[2 * i + 2])
					assert_true(d1 < 0.01 and d2 < 0.01, label + ": tug %d gathers its two legs (%.4f, %.4f)" % [i, d1, d2])
			var rope := n.find_child("Rope", true, false)
			var rm := _first_mesh(rope) if rope != null else null
			assert_true(rm != null, label + ": rope")
			if rm != null:
				assert_near(float(rm.mesh.get_meta("lathe_radius", 0.0)), r + Tabor.HOOP_OUT + 0.007, 1e-5, label + ": the rope looks round to the overlap guard")
			n.free()


func test_gut_snares_under_the_bottom_head() -> void:
	if not _has():
		return
	var t := _t()
	for size in [[12.0, 8.0], [14.0, 12.0], [18.0, 16.0]]:
		var p := _p({"diameter": size[0], "depth": size[1]})
		var h: float = size[1] * IN
		for level in ["normal", "high"]:
			Detail.set_level(level)
			var label := "%s %s" % [size, level]
			var n := t.build(p)
			var gut := n.find_child("GutSnares", true, false) as Node3D
			assert_true(gut != null and gut.get_child_count() > 0, label + ": gut snares")
			if gut != null:
				var g := _verts_of(n, gut)
				assert_true(g.position.y >= -h * 0.5 - 0.01 and g.end.y <= -h * 0.5, label + ": the gut lies just under the bottom head: %s" % g)
				assert_true(g.size.x > size[0] * IN * 0.5 or g.size.z > size[0] * IN * 0.5, label + ": across the head: %s" % g)
			var all := _verts_of(n, n)
			assert_near(all.position.y, -(h * 0.5 + Tabor.HOOP_RISE), 0.001, label + ": the bottom hoop's edge is the lowest point")
			n.free()


func test_sits_in_the_snare_stand_basket() -> void:
	if not _has():
		return
	var store := KitStore.new(KitBuilder.new().doc("Empty"))
	var plan := PlanAdd.plan(store.doc, "tabor", "", Vector2.ZERO)
	assert_false(plan.has("error"), "plans: %s" % plan.get("error", ""))
	var specs: Array = plan.get("specs", [])
	assert_eq(specs.size(), 2, "a stand and the drum")
	if specs.size() != 2:
		return
	assert_eq(specs[0]["type"], "snare_stand")
	assert_eq(specs[1]["type"], "tabor")
	assert_eq(specs[1]["placement"]["socket"], "basket")
	assert_eq(store.try_add(specs)["reason"], "", "the guard lets it in")
	var ids := store.add_items(specs)
	var xforms: Dictionary = KitWorld.compute(store.doc)["xforms"]
	var stand := KitDoc.find_item(store.doc, ids[0])
	var basket := PartRegistry.get_type("snare_stand").socket(stand["params"], "basket").pose(0.0)
	var basket_at: Vector3 = (xforms[ids[0]] as Transform3D) * basket.origin
	var h := 12 * IN
	var hoop_at: Vector3 = (xforms[ids[1]] as Transform3D) * Vector3(0, -(h / 2 + Tabor.HOOP_RISE), 0)
	assert_near(basket_at.distance_to(hoop_at), 0.003, 0.001, "the bottom hoop's edge sits 3 mm into the basket")
	assert_true(hoop_at.y < basket_at.y, "below the basket's plane")


func test_search_finds_the_tabor() -> void:
	if not _has():
		return
	for q in ["tabor", "field drum", "rope tension", "gut snares"]:
		assert_true(CatalogPanel.matches(_t(), q), q)
