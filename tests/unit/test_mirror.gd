extends TestCase


func _doc_with_throne_at(x: float) -> Dictionary:
	var d := FixtureTypes.chain_doc()
	d["items"][0]["placement"] = KitDoc.floor_placement(0.8, -0.4, 35)
	d["items"].append({"id": "seat", "type": "throne", "params": {}, "placement": KitDoc.floor_placement(x, 0.2), "locked": false})
	d["items"].append({"id": "rack", "type": "fx_rack", "params": {"wings": true}, "placement": KitDoc.floor_placement(-0.5, -0.6, -20), "locked": false})
	d["items"].append({"id": "wc", "type": "fx_clamp", "params": {}, "placement": KitDoc.mount_placement("rack", "wing_left", 0.3, 40), "locked": false})
	d["environment"]["riser"]["x"] = 0.7
	return d


func _assert_docs_near(a: Dictionary, b: Dictionary) -> void:
	assert_eq(a["items"].size(), b["items"].size())
	for i in a["items"].size():
		var pa: Dictionary = a["items"][i]["placement"]
		var pb: Dictionary = b["items"][i]["placement"]
		for k in pa:
			if typeof(pa[k]) == TYPE_FLOAT:
				assert_near(pa[k], pb[k], 1e-9, k)
			else:
				assert_eq(pa[k], pb[k], k)
		assert_eq(a["items"][i]["params"], b["items"][i]["params"])


func test_mirror_twice_is_identity() -> void:
	var d := _doc_with_throne_at(0.3)
	_assert_docs_near(KitMirror.mirrored(KitMirror.mirrored(d)), d)


func test_mirror_reflects_world_positions_across_throne() -> void:
	var d := _doc_with_throne_at(0.3)
	var a: Dictionary = KitWorld.compute(d)["xforms"]
	var b: Dictionary = KitWorld.compute(KitMirror.mirrored(d))["xforms"]
	for id in a:
		var o: Vector3 = (a[id] as Transform3D).origin
		assert_vec_near((b[id] as Transform3D).origin, Vector3(0.6 - o.x, o.y, o.z), 1e-6, id)


func test_mirror_swaps_paired_sockets_and_riser() -> void:
	var m := KitMirror.mirrored(_doc_with_throne_at(0.3))
	assert_eq(KitDoc.find_item(m, "wc")["placement"]["socket"], "wing_right")
	assert_near(m["environment"]["riser"]["x"], -0.1)


func test_mirror_params() -> void:
	var defs := [
		ParamDef.number("dir", "Dir", "deg", -180, 180, 0).mirrored("negate"),
		ParamDef.choice("side", "Side", [["left", "Left"], ["right", "Right"]], "left").mirrored("swap_enum"),
		ParamDef.number("left_reach", "L", "cm", 10, 35, 20).mirrored("pair:right_reach"),
		ParamDef.number("right_reach", "R", "cm", 10, 35, 20).mirrored("pair:left_reach"),
	]
	assert_eq(KitMirror.mirror_params(defs, {"dir": 30.0, "side": "left", "left_reach": 12.0, "right_reach": 30.0}),
		{"dir": -30.0, "side": "right", "left_reach": 30.0, "right_reach": 12.0})
