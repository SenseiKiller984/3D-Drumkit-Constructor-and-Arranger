extends TestCase
## The side snare and the side snare holder.

const IN := 0.0254


func _t(id: String) -> PartType:
	return PartRegistry.get_type(id)


func _types(plan: Dictionary) -> Array:
	return plan.get("specs", []).map(func(s): return s["type"])


func _has(id: String) -> bool:
	assert_true(_t(id) != null, id + " is in the catalog")
	return _t(id) != null


func _mesh_count(n: Node) -> int:
	return n.find_children("*", "MeshInstance3D", true, false).size()


func test_side_snare_entry() -> void:
	if not _has("side_snare"):
		return
	var t := _t("side_snare")
	assert_eq(t.name, "Side snare")
	assert_eq(t.category, "drums")
	assert_eq(t.subcategory, "Snares")
	for row in [["diameter", 8.0, 14.0, 10.0], ["depth", 3.0, 6.0, 5.0]]:
		var d := t.param(row[0])
		assert_near(d.min_value, row[1], 1e-6, row[0] + " min")
		assert_near(d.max_value, row[2], 1e-6, row[0] + " max")
		assert_near(d.default_value, row[3], 1e-6, row[0] + " default")
	assert_eq(Array(t.mounts_on), [Socket.SNARE_BASKET])
	assert_eq(t.default_holder, "snare_stand")


func test_side_snare_names_follow_its_size() -> void:
	if not _has("side_snare"):
		return
	var t := _t("side_snare")
	var want := {8.0: "Sopranino snare 8 × 5 in", 10.0: "Sopranino snare 10 × 5 in", 10.5: "Popcorn snare 10.5 × 5 in",
		12.0: "Popcorn snare 12 × 5 in", 13.0: "Piccolo snare 13 × 5 in", 14.0: "Piccolo snare 14 × 5 in"}
	for d in want:
		assert_eq(t.parts_label(t.defaults().merged({"diameter": d}, true), "in"), want[d])


func test_side_snare_sits_like_a_snare() -> void:
	if not _has("side_snare"):
		return
	var t := _t("side_snare")
	var p := t.defaults()
	assert_near(t.mount_offset(p).origin.y, 5 * IN / 2 + 0.005, 0.0005)
	var sp: Dictionary = t.strike_points(p)[0]
	assert_eq(sp["limb"], "hand")
	assert_near((sp["pos"] as Vector3).y, 5 * IN / 2, 0.0005)
	var snare := _t("snare_drum")
	var a := t.build(p)
	var b := snare.build(snare.defaults().merged({"diameter": 10.0, "depth": 5.0}, true))
	assert_eq(_mesh_count(a), _mesh_count(b), "drawn like a snare")
	a.free()
	b.free()


func test_side_snare_alone_brings_a_snare_stand_that_fits_it() -> void:
	var plan := PlanAdd.plan(KitDoc.new_doc(), "side_snare", "", Vector2(0.5, 0))
	assert_eq(_types(plan), ["snare_stand", "side_snare"])
	if _types(plan).size() == 2:
		assert_eq(plan["specs"][0]["params"], {"basket": 10.0})


func test_other_pieces_bring_their_holders_as_before() -> void:
	for id in ["snare_drum", "darbuka", "rack_tom"]:
		var plan := PlanAdd.plan(KitDoc.new_doc(), id, "", Vector2(0.5, 0))
		assert_eq(_types(plan).size(), 2, id)
		if _types(plan).size() == 2:
			assert_eq(plan["specs"][0]["params"], {}, id)


func test_snare_stand_basket_closes_to_8_in() -> void:
	var d := _t("snare_stand").param("basket")
	assert_near(d.min_value, 8.0, 1e-6)
	assert_near(d.max_value, 15.0, 1e-6)
	assert_near(d.default_value, 14.0, 1e-6)


func test_holder_is_a_clamp_arm_with_a_basket() -> void:
	if not _has("side_snare_holder"):
		return
	var t := _t("side_snare_holder")
	assert_eq(t.category, "hardware")
	assert_eq(t.subcategory, "Clamps & arms")
	assert_eq(Array(t.mounts_on), [Socket.CLAMP_OUT])
	var socks := t.sockets(t.defaults())
	assert_eq(socks.size(), 1)
	if socks.size() != 1:
		return
	assert_eq(socks[0].kind, Socket.SNARE_BASKET)
	var pose := socks[0].pose(0.0)
	assert_near(pose.origin.x, 0.0, 1e-6)
	assert_true(pose.origin.z < 0.0, "reaches toward -Z: %s" % pose.origin)
	assert_near(pose.basis.y.x, 0.0, 1e-6)
	assert_true(pose.basis.y.z < 0.0, "leans toward its reach: %s" % pose.basis.y)
	var flat := t.sockets(t.defaults().merged({"tilt": 0.0}, true))[0].pose(0.0)
	assert_vec_near(flat.basis.y, Vector3.UP, 1e-6)


func test_holder_takes_any_basket_piece() -> void:
	if not _has("side_snare_holder"):
		return
	var b := KitBuilder.new()
	var stand := b.on_floor("straight_cymbal_stand", 0, 0)
	var clamp := b.on(stand, "tube", "multi_clamp", {}, 0.6)
	var holder := b.on(clamp, "out", "side_snare_holder")
	var doc := b.doc("Holder")
	for id in ["side_snare", "snare_drum", "darbuka", "mesh_pad", "multi_pad"]:
		var plan := PlanAdd.plan(doc, id, holder, Vector2.ZERO)
		assert_eq(_types(plan), [id], id)
		if _types(plan).size() == 1:
			var placement: Dictionary = plan["specs"][0]["placement"]
			assert_eq([placement.get("parent", ""), placement.get("socket", "")], [holder, "basket"], id)


func test_search_finds_side_snares() -> void:
	if not _has("side_snare") or not _has("side_snare_holder"):
		return
	for q in ["side snare", "popcorn", "popcorn snare", "piccolo snare", "sopranino"]:
		assert_true(CatalogPanel.matches(_t("side_snare"), q), q)
	assert_true(CatalogPanel.matches(_t("side_snare_holder"), "side snare holder"))
