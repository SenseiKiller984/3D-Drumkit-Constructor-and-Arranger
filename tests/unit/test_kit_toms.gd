extends TestCase
## Pancake toms (rack toms down to 2 in deep) and concert floor toms.

const IN := 0.0254


func _t(id: String) -> PartType:
	return PartRegistry.get_type(id)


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


func test_rack_toms_go_down_to_pancake_depth() -> void:
	var t := _t("rack_tom")
	var d := t.param("depth")
	assert_near(d.min_value, 2.0, 1e-6)
	assert_near(d.max_value, 16.0, 1e-6)
	assert_near(d.default_value, 9.0, 1e-6)
	assert_true(t.description.contains("pancake"), t.description)


func test_pancake_bracket_stays_between_the_hoops() -> void:
	var t := _t("rack_tom")
	for level in ["normal", "high"]:
		Detail.set_level(level)
		for depth in [2.0, 3.0, 4.0]:
			for diameter in [12.0, 18.0]:
				for single in [false, true]:
					var p := t.defaults().merged({"depth": depth, "diameter": diameter, "single_headed": single}, true)
					var h: float = depth * IN
					var n := t.build(p)
					var b := _bounds_in(n, "Bracket")
					var what := "%s %s × %s single %s: %s" % [level, diameter, depth, single, b]
					assert_true(b.size != Vector3.ZERO, what + " has a bracket")
					assert_true(b.position.y >= -(h * 0.5 - 0.008) - 1e-6 and b.end.y <= h * 0.5 - 0.008 + 1e-6, what)
					n.free()


func test_deep_toms_keep_todays_bracket() -> void:
	var t := _t("rack_tom")
	var n := t.build(t.defaults())
	assert_near(_bounds_in(n, "Bracket").size.y, 0.06, 1e-6)
	n.free()
	assert_eq(RackTom.bracket_scale(5 * IN, 0.074), 1.0)


func test_pancake_tom_hangs_clear_of_its_arm() -> void:
	var t := _t("rack_tom")
	var p := t.defaults().merged({"depth": 2.0}, true)
	var h := 2 * IN
	var r: float = float(p["diameter"]) * IN * 0.5
	var off := t.mount_offset(p)
	assert_vec_near(off * Vector3(0, -(h * 0.5 + RackTom.ROD_GAP), -(r + 0.03)), Vector3.ZERO, 0.0005)
	assert_true(off.origin.y - h * 0.5 >= 0.02, "the shell clears the arm")
	var plan := PlanAdd.plan(KitDoc.new_doc(), "rack_tom", "", Vector2(0.5, 0))
	var specs: Array = plan["specs"]
	for spec in specs:
		if spec["type"] == "rack_tom":
			spec["params"] = {"depth": 2.0}
	assert_eq(KitStore.new().try_add(specs)["reason"], "")


func test_concert_floor_tom() -> void:
	var t := _t("floor_tom")
	var s := t.param("single_headed")
	assert_true(s != null, "floor toms have a single-headed switch")
	if s == null:
		return
	assert_eq(s.label, "Single-headed (concert tom)")
	assert_eq(s.default_value, false)
	for level in ["normal", "high"]:
		Detail.set_level(level)
		var single := t.build(t.defaults().merged({"single_headed": true}, true))
		assert_true(single.find_child("TopHead", true, false) != null, level + " single has a top head")
		assert_true(single.find_child("BottomHead", true, false) == null, level + " single has no bottom head")
		single.free()
		var both := t.build(t.defaults())
		assert_true(both.find_child("TopHead", true, false) != null and both.find_child("BottomHead", true, false) != null, level + " both heads")
		both.free()


func test_concert_floor_tom_label() -> void:
	var t := _t("floor_tom")
	assert_eq(t.parts_label(t.defaults().merged({"single_headed": true}, true), "in"), "Concert floor tom 16 × 16 in")
	assert_eq(t.parts_label(t.defaults(), "in"), "Floor tom 16 × 16 in")


func test_search_finds_pancake_and_concert_toms() -> void:
	for pair in [["rack_tom", "pancake"], ["rack_tom", "pancake tom"], ["floor_tom", "concert tom"], ["floor_tom", "concert floor tom"]]:
		assert_true(CatalogPanel.matches(_t(pair[0]), pair[1]), "%s finds %s" % [pair[1], pair[0]])
