extends TestCase
## The marching snare: a high-tension drumline snare with tall hoops, separate
## tube lugs and cable snares, sitting in an ordinary snare stand's basket.

const IN := 0.0254


func after_each() -> void:
	Detail.set_level("normal")


func _t() -> PartType:
	return PartRegistry.get_type("marching_snare")


func _has() -> bool:
	assert_true(_t() != null, "marching_snare is in the catalog")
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


func test_marching_snare_entry() -> void:
	if not _has():
		return
	var t := _t()
	assert_eq(t.name, "Marching snare")
	assert_eq(t.category, "drums")
	assert_eq(t.subcategory, "Marching")
	assert_eq(t.mounts_on, PackedStringArray([Socket.SNARE_BASKET]))
	assert_eq(t.default_holder, "snare_stand")
	assert_eq(t.holder_params, {"height": 45.0})
	for row in [["diameter", 13.0, 14.0, 14.0], ["depth", 9.0, 12.0, 12.0]]:
		var d := t.param(row[0])
		assert_true(d != null, row[0])
		if d != null:
			assert_eq([d.min_value, d.max_value, d.default_value], [row[1], row[2], row[3]], row[0])
	var top := t.param("top_head")
	assert_true(top != null and top.default_value == "kevlar", "batter head defaults to kevlar")
	if top != null:
		assert_true(top.option_values().has("kevlar"), "kevlar is a batter head option")
	var bottom := t.param("bottom_head")
	assert_true(bottom != null and bottom.default_value == "clear", "snare-side head defaults to clear")
	var p := t.defaults()
	assert_eq(t.sockets(p).filter(func(s: Socket) -> bool: return s.kind != Socket.HOOP).size(), 0, "no sockets but the hoops")
	var strikes := t.strike_points(p)
	assert_eq(strikes.size(), 1, "one strike point")
	if strikes.size() == 1:
		assert_eq(strikes[0]["id"], "batter")
		assert_true((strikes[0]["pos"] as Vector3).distance_to(Vector3(0, 12 * IN / 2, 0)) < 1e-4, "batter at the top head")
	assert_eq(t.parts_label(p, "in"), "Marching snare 14 × 12 in")


func test_kevlar_head_is_white_and_woven() -> void:
	if not _has():
		return
	Detail.set_level("normal")
	var m := Materials.head("kevlar")
	assert_true(m.albedo_color.r > 0.85 and m.albedo_color.g > 0.85 and m.albedo_color.b > 0.85, "Normal kevlar is white: %s" % m.albedo_color)
	assert_eq(m.transparency, BaseMaterial3D.TRANSPARENCY_DISABLED, "Normal kevlar is opaque")
	var hm := Pbr.head("kevlar")
	assert_true(hm.normal_enabled, "High kevlar has a weave")
	assert_true(hm.albedo_color.r > 0.85, "High kevlar is white")
	for level in ["normal", "high"]:
		Detail.set_level(level)
		var n := _t().build(_t().defaults())
		var head := n.find_child("TopHead", true, false) as MeshInstance3D
		assert_true(head != null, level + ": a top head")
		if head != null:
			var mat := head.material_override as StandardMaterial3D
			var want := Materials.head("kevlar").albedo_color
			assert_true(mat != null and mat.albedo_color.is_equal_approx(want), level + ": the top head is kevlar")
		n.free()


func test_tall_hoops_and_separate_tube_lugs() -> void:
	if not _has():
		return
	for size in [[13.0, 9.0, 20], [14.0, 12.0, 24]]:
		var p := _with({"diameter": size[0], "depth": size[1]})
		var h: float = size[1] * IN
		assert_eq(MarchingSnare.lug_count(size[0]) * 2, size[2], "lug count at %s in" % size[0])
		for level in ["normal", "high"]:
			Detail.set_level(level)
			var n := _t().build(p)
			var label := "%s × %s %s" % [size[0], size[1], level]
			var top := _bounds_in(n, "TallHoopTop")
			var bottom := _bounds_in(n, "TallHoopBottom")
			assert_near(top.end.y, h / 2 + 0.02, 0.001, label + " top hoop rises 2 cm past the head")
			assert_near(bottom.position.y, -(h / 2 + 0.02), 0.001, label + " bottom hoop drops 2 cm past the head")
			var lugs := n.find_child("TubeLugs", true, false) as Node3D
			assert_true(lugs != null, label + " has tube lugs")
			if lugs != null:
				assert_eq(lugs.get_child_count(), size[2], label + " lug count")
				for lug in lugs.get_children():
					var b := lugs.transform * MeshKit.aabb_of_node(lug as Node3D)
					assert_true(b.position.y > 0.0 or b.end.y < 0.0, label + " lug crosses the middle: %s" % b)
			n.free()


func test_nothing_hangs_below_the_bottom_hoop() -> void:
	if not _has():
		return
	for size in [[13.0, 9.0], [14.0, 12.0]]:
		var p := _with({"diameter": size[0], "depth": size[1]})
		var h: float = size[1] * IN
		for level in ["normal", "high"]:
			Detail.set_level(level)
			var n := _t().build(p)
			var label := "%s × %s %s" % [size[0], size[1], level]
			assert_near(MeshKit.aabb_of(n).position.y, -(h / 2 + 0.02), 0.001, label + " lowest point is the bottom hoop")
			var cables := _bounds_in(n, "CableSnares")
			assert_true(cables.end.y <= -h / 2 + 1e-6, label + " cables under the bottom head: %s" % cables.end.y)
			assert_true(cables.position.y >= -(h / 2 + 0.02) - 1e-6, label + " cables inside the hoop: %s" % cables.position.y)
			n.free()


func test_sits_in_the_snare_stand_basket() -> void:
	if not _has():
		return
	var store := KitStore.new(KitBuilder.new().doc("Empty"))
	var plan := PlanAdd.plan(store.doc, "marching_snare", "", Vector2.ZERO)
	assert_false(plan.has("error"), "plans: %s" % plan.get("error", ""))
	var specs: Array = plan.get("specs", [])
	assert_eq(specs.size(), 2, "a stand and the drum")
	if specs.size() != 2:
		return
	assert_eq(specs[0]["type"], "snare_stand")
	assert_eq(float(specs[0]["params"].get("height", 0.0)), 45.0, "stand at its lowest")
	assert_eq(specs[1]["type"], "marching_snare")
	assert_eq(specs[1]["placement"]["socket"], "basket")
	assert_eq(store.try_add(specs)["reason"], "", "the guard lets it in")
	var ids := store.add_items(specs)
	var xforms: Dictionary = KitWorld.compute(store.doc)["xforms"]
	var stand := KitDoc.find_item(store.doc, ids[0])
	var basket := PartRegistry.get_type("snare_stand").socket(stand["params"], "basket").pose(0.0)
	var basket_at: Vector3 = (xforms[ids[0]] as Transform3D) * basket.origin
	var h := 12 * IN
	var hoop_at: Vector3 = (xforms[ids[1]] as Transform3D) * Vector3(0, -(h / 2 + 0.02), 0)
	assert_near(basket_at.distance_to(hoop_at), 0.003, 0.001, "the bottom hoop's edge sits 3 mm into the basket")
	assert_true(hoop_at.y < basket_at.y, "below the basket's plane")


func test_search_finds_the_marching_snare() -> void:
	if not _has():
		return
	for q in ["marching snare", "drumline snare", "kevlar", "high tension"]:
		assert_true(CatalogPanel.matches(_t(), q), q)
