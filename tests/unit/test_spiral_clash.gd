extends TestCase
## The spiral stacker lying on its base cymbal, and clash cymbals standing in
## their cradle.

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
		for v in mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			out.append(xf * v)
	return out


func test_spiral_rests_on_the_cymbal_below() -> void:
	for level in ["normal", "high"]:
		Detail.set_level(level)
		for over in [{}, {"base_kind": "crash", "base_size": 20.0, "spiral_size": 12.0}, {"base_kind": "splash", "base_size": 10.0}]:
			var p := _with("spiral_stacker", over)
			var tag := "%s %s" % [level, over]
			var n := _t("spiral_stacker").build(p)
			var base := CymbalMesh.profile(p["base_kind"], maxf(p["base_size"], p["spiral_size"]), "medium")
			var big_r: float = p["spiral_size"] * IN * 0.5
			var plate := SpiralStacker.PLATE_R
			var pts := _points(n, "Spiral")
			assert_true(pts.size() > 100, tag)
			var low := 1.0
			var high_out := -1.0
			for v in pts:
				var r := Vector2(v.x, v.z).length()
				if r <= plate + 0.001:
					continue
				var above := v.y - CymbalMesh.surface_y(base, r)
				low = minf(low, above)
				if r > plate + (big_r - plate) * 0.5:
					high_out = maxf(high_out, above)
			assert_true(low >= 0.0, "%s: never below the base (%.4f)" % [tag, low])
			assert_true(high_out <= 0.003 + SpiralStacker.STRIP_T, "%s: lies on the outer bow (%.4f)" % [tag, high_out])
			n.free()


func test_spiral_is_its_size_and_base_never_smaller() -> void:
	var t := _t("spiral_stacker")
	var p := _with("spiral_stacker", {"spiral_size": 12.0, "base_size": 10.0})
	var n := t.build(p)
	assert_near(MeshKit.aabb_of(n).size.x, 12 * IN, 0.004, "a 12 in base under a 12 in spiral")
	n.free()
	var far := 0.0
	var spiral := _spiral_only(_with("spiral_stacker", {}))
	for v in _points(spiral, "Spiral"):
		far = maxf(far, Vector2(v.x, v.z).length())
	spiral.free()
	assert_near(far, 5 * IN, 0.002, "the spiral reaches a 10 in circle")
	assert_eq(t.parts_label(p, "in"), "Spiral stacker 12 in on a 12 in china")
	var sp: Dictionary = t.strike_points(p)[0]
	assert_near(sp["ring"], 0.7 * 6 * IN, 1e-6)
	assert_eq(sp["limb"], "hand")


func _spiral_only(p: Dictionary) -> Node3D:
	var n := _t("spiral_stacker").build(p)
	var out := Node3D.new()
	for c in n.find_children("Spiral", "MeshInstance3D", true, false):
		c.get_parent().remove_child(c)
		out.add_child(c)
	n.free()
	return out


func test_spiral_label() -> void:
	var t := _t("spiral_stacker")
	assert_eq(t.parts_label(t.defaults(), "in"), "Spiral stacker 10 in on a 14 in china")
	assert_eq(t.subcategory, "Stacks")
	assert_eq(t.default_holder, "boom_cymbal_stand")
	assert_eq(t.param("spiral_size").step, 2.0)
	assert_eq(t.param("base_kind").option_values(), ["china", "crash", "splash"])


func test_clash_pair_stands_in_its_cradle() -> void:
	for level in ["normal", "high"]:
		Detail.set_level(level)
		var t := _t("clash_cymbals")
		var p := _with("clash_cymbals", {"size": 20.0, "cradle_height": 80.0})
		var n := t.build(p)
		var bodies := n.find_children("Cymbal", "Node3D", true, false)
		assert_eq(bodies.size(), 2, level)
		var d := 20 * IN
		for b in bodies:
			# The cymbal in the piece's space: its holder turns it on edge.
			var holder := b.get_parent() as Node3D
			var box := holder.transform * MeshKit.aabb_of_node(b as Node3D)
			assert_near(box.size.y, d, 0.004, level)
			assert_near(box.size.z, d, 0.004, level)
			assert_true(box.size.x < 0.1, "%s: face vertical" % level)
			assert_true(absf(box.position.y - 0.80) <= 0.02, "%s: lowest point %.3f" % [level, box.position.y])
			assert_near(box.end.y, 0.80 + d, 0.02, level)
		var xs := bodies.map(func(b): return ((b.get_parent() as Node3D).transform * MeshKit.aabb_of_node(b)).get_center().x)
		assert_true(xs[0] * xs[1] < 0.0, "%s: one each side" % level)
		var sp: Dictionary = t.strike_points(p)[0]
		assert_near((sp["pos"] as Vector3).y, 0.80 + d, 0.01)
		n.free()


func test_clash_has_two_straps() -> void:
	for level in ["normal", "high"]:
		Detail.set_level(level)
		var n := _t("clash_cymbals").build(_t("clash_cymbals").defaults())
		assert_eq(n.find_children("Strap", "MeshInstance3D", true, false).size(), 2, level)
		assert_eq(n.find_children("Pad", "MeshInstance3D", true, false).size(), 2, level)
		n.free()


func test_clash_is_a_floor_piece() -> void:
	var t := _t("clash_cymbals")
	assert_true(t.is_floor())
	assert_eq(t.subcategory, "Hand cymbals")
	assert_eq(t.category, "cymbals")
	var c := t.param("cradle_height")
	assert_eq([c.min_value, c.max_value, c.default_value, c.unit], [70.0, 100.0, 85.0, "cm"])
	var s := t.param("size")
	assert_eq([s.min_value, s.max_value, s.default_value], [14.0, 22.0, 18.0])
	assert_eq(t.defaults()["weight"], "medium")


func test_clash_label() -> void:
	var t := _t("clash_cymbals")
	assert_eq(t.parts_label(t.defaults(), "in"), "Clash cymbals 18 in (pair)")
