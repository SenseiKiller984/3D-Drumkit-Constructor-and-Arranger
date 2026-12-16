extends TestCase
## Cup chimes and crotales: smaller pieces stacked up one threaded rod.

const IN := 0.0254


func _t(id: String) -> PartType:
	return PartRegistry.get_type(id)


func _with(id: String, over: Dictionary) -> Dictionary:
	return _t(id).defaults().merged(over, true)


func test_stack_has_count_pieces_each_smaller_above() -> void:
	for row in [["cup_chimes", "cup", 5.0, 0.75], ["crotales", "disc", 4.0, 0.5]]:
		var id: String = row[0]
		var p := _with(id, {"count": row[2], "largest": 6.0})
		var sp := _t(id).strike_points(p)
		assert_eq(sp.size(), int(row[2]), id)
		for i in sp.size():
			assert_eq(sp[i]["id"], "%s_%d" % [row[1], i + 1], id)
			assert_eq(sp[i]["limb"], "hand", id)
			if i > 0:
				assert_true((sp[i]["pos"] as Vector3).y > (sp[i - 1]["pos"] as Vector3).y, "%s %d rises" % [id, i])
				assert_true(sp[i]["ring"] < sp[i - 1]["ring"], "%s %d smaller" % [id, i])
		assert_eq(ChimeStack.sizes(id, p), [6.0, 6.0 - row[3], 6.0 - 2 * row[3], 6.0 - 3 * row[3], 6.0 - 4 * row[3]].slice(0, int(row[2])), id)
	# Never below the smallest piece made.
	assert_eq(ChimeStack.sizes("cup_chimes", _with("cup_chimes", {"count": 5.0, "largest": 2.5})), [2.5, 1.75, 1.5, 1.5, 1.5])
	assert_eq(ChimeStack.sizes("crotales", _with("crotales", {"count": 4.0, "largest": 3.5})), [3.5, 3.0, 2.5, 2.5])


func test_defaults_and_ranges() -> void:
	var c := _t("cup_chimes")
	assert_eq([c.param("count").min_value, c.param("count").max_value, c.param("count").default_value], [1.0, 5.0, 3.0])
	assert_eq([c.param("largest").min_value, c.param("largest").max_value, c.param("largest").default_value, c.param("largest").step], [2.5, 7.0, 6.0, 0.5])
	var k := _t("crotales")
	assert_eq([k.param("count").min_value, k.param("count").max_value, k.param("count").default_value], [1.0, 4.0, 2.0])
	assert_eq([k.param("largest").min_value, k.param("largest").max_value, k.param("largest").default_value, k.param("largest").step], [3.5, 6.0, 5.0, 0.5])
	for t in [c, k]:
		assert_eq(t.param("count").unit, "count", t.id)
		assert_eq(t.category, "cymbals", t.id)
		assert_eq(t.subcategory, "Bells & chimes", t.id)
		assert_true(t.param("finish") != null, t.id)


func test_largest_piece_sets_the_width() -> void:
	for level in ["normal", "high"]:
		Detail.set_level(level)
		for id in ["cup_chimes", "crotales"]:
			var t := _t(id)
			for largest in [t.param("largest").min_value, t.param("largest").max_value]:
				var n := t.build(_with(id, {"largest": largest, "count": t.param("count").max_value}))
				assert_near(MeshKit.aabb_of(n).size.x, largest * IN, 0.004, "%s %s %s" % [level, id, largest])
				n.free()


func test_crotales_are_thick_with_a_boss() -> void:
	var prof := ChimeStack.crotale_profile(5.0)
	var r := 2.5 * IN
	var flat := 0.0
	var top := 0.0
	for v in prof:
		top = maxf(top, v.y)
		if v.x > 0.03 and v.x < r - 0.001:
			flat = maxf(flat, v.y)
	assert_near(flat, 0.0045, 1e-6, "4.5 mm thick")
	assert_near(top - flat, 0.006, 1e-6, "boss 6 mm high")
	var boss_r := 0.0
	for v in prof:
		if v.y > flat + 1e-6:
			boss_r = maxf(boss_r, v.x)
	assert_true(boss_r <= 0.75 * IN + 1e-6 and boss_r > 0.6 * IN, "boss 1.5 in across: %s" % boss_r)


func test_cups_are_deep_and_clear_each_other() -> void:
	var t := _t("cup_chimes")
	var p := _with("cup_chimes", {"count": 5.0, "largest": 7.0})
	var n := t.build(p)
	var b := MeshKit.aabb_of(n)
	assert_true(b.position.y < -0.02, "the biggest cup hangs below its felt: %s" % b.position.y)
	n.free()
	var bases := ChimeStack.bases("cup_chimes", p)
	var sizes := ChimeStack.sizes("cup_chimes", p)
	for i in range(1, sizes.size()):
		var lower := ChimeStack.cup_profile(sizes[i - 1])
		var upper := ChimeStack.cup_profile(sizes[i])
		var up_r: float = sizes[i] * IN * 0.5
		for k in 20:
			var r := lerpf(0.008, up_r - 0.0005, k / 19.0)
			var gap: float = (bases[i] + ChimeStack.under_y(upper, r)) - (bases[i - 1] + CymbalMesh.surface_y(lower, r))
			assert_true(gap > 0.001, "cup %d clears cup %d at r %.3f: %.4f" % [i + 1, i, r, gap])


func test_more_pieces_make_a_taller_stack() -> void:
	for id in ["cup_chimes", "crotales"]:
		var t := _t(id)
		var heights := []
		for count in [1.0, 2.0, 3.0]:
			var n := t.build(_with(id, {"count": count}))
			heights.append(MeshKit.aabb_of(n).end.y)
			n.free()
		assert_true(heights[0] < heights[1] and heights[1] < heights[2], "%s: %s" % [id, heights])


func test_labels() -> void:
	var c := _t("cup_chimes")
	assert_eq(c.parts_label(c.defaults(), "in"), "Cup chimes, 3 (6, 5.25 and 4.5 in)")
	assert_eq(c.parts_label(_with("cup_chimes", {"count": 1.0}), "in"), "Cup chime 6 in")
	var k := _t("crotales")
	assert_eq(k.parts_label(k.defaults(), "in"), "Crotales, 2 (5 and 4.5 in)")
	assert_eq(k.parts_label(_with("crotales", {"count": 1.0}), "in"), "Crotale 5 in")


func test_they_go_on_a_boom_stand() -> void:
	for id in ["cup_chimes", "crotales"]:
		var t := _t(id)
		assert_eq(Array(t.mounts_on), [Socket.CYMBAL_POST], id)
		assert_eq(t.default_holder, "boom_cymbal_stand", id)
		var types: Array = PlanAdd.plan(KitDoc.new_doc(), id, "", Vector2(1.0, 0.0))["specs"].map(func(s): return s["type"])
		assert_eq(types, ["boom_cymbal_stand", id], id)


## The biggest mesh of a built piece: a cymbal's body.
func _body_material(n: Node) -> StandardMaterial3D:
	var best: MeshInstance3D = null
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		if best == null or (mi as MeshInstance3D).get_aabb().get_volume() > best.get_aabb().get_volume():
			best = mi
	return best.material_override as StandardMaterial3D


## The Zil-Bel is thick and unlathed: no lathe grooves in either detail level,
## in the finish's own bronze.
func test_zil_bel_is_unlathed() -> void:
	var t := _t("bell_cymbal")
	for level in ["normal", "high"]:
		Detail.set_level(level)
		for finish in ["traditional", "brilliant"]:
			var zil := t.build(_with("bell_cymbal", {"kind": "zil_bel", "finish": finish}))
			var bell := t.build(_with("bell_cymbal", {"finish": finish}))
			var zm := _body_material(zil)
			var bm := _body_material(bell)
			var what := "%s %s" % [level, finish]
			assert_eq(zm.albedo_color, bm.albedo_color, what + ": the finish's bronze")
			if level == "normal":
				assert_true(bm.albedo_texture != null, what + ": a bell shows lathe grooves")
				assert_true(zm.albedo_texture == null, what + ": the Zil-Bel has none")
			else:
				assert_eq(bm.normal_texture, SurfaceMaps.get_map("lathe_normal"), what + ": a bell is lathed")
				assert_eq(zm.normal_texture, SurfaceMaps.get_map("hammer_normal"), what + ": the Zil-Bel is hammered")
				assert_false(zm.anisotropy_enabled, what + ": no groove shine")
			zil.free()
			bell.free()
