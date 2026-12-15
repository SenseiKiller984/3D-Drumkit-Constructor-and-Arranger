extends TestCase
## Remaining drums, hand and orchestral drums, percussion accessories,
## electronic pads and the drum rug.


func _t(id: String) -> PartType:
	return PartRegistry.get_type(id)


func _doc_with(type_id: String, item_id: String) -> Dictionary:
	var d := KitDoc.new_doc()
	d["items"].append({"id": item_id, "type": type_id, "params": _t(type_id).defaults(), "placement": KitDoc.floor_placement(0, -0.5), "locked": false})
	return d


func _doc_with_trigger_pad() -> Dictionary:
	return _doc_with("kick_trigger_pad", "pad")


func test_tube_toms_strike_point_per_tube() -> void:
	var t := _t("tube_toms")
	var p := t.defaults()
	p["count"] = 6.0
	assert_eq(t.strike_points(p).size(), 6)


func test_tube_toms_run_from_shortest_to_longest() -> void:
	var t := _t("tube_toms")
	var p := t.defaults()
	p["count"] = 4.0
	var n := t.build(p)
	var b := MeshKit.aabb_of(n)
	n.free()
	assert_near(b.size.y, Units.to_m(23, "in"), 0.03, "the longest tube sets the height")
	var sp := t.strike_points(p)
	assert_true(sp[0]["pos"].x < sp[-1]["pos"].x, "tubes are laid out left to right")
	p["order"] = "long_left"
	var sp2 := t.strike_points(p)
	assert_near(sp2[0]["pos"].x, -sp[0]["pos"].x, 1e-5, "order flips the row")


func test_timpani_head_height() -> void:
	var t := _t("timpani")
	assert_near(t.strike_points(t.defaults())[0]["pos"].y, 0.85, 0.01)


func test_every_category_is_populated() -> void:
	for c in ["drums", "cymbals", "hardware", "percussion", "electronic"]:
		assert_true(PartRegistry.all().any(func(t): return t.category == c), c)


func test_kick_pedal_fits_trigger_pad() -> void:
	assert_eq(MountRules.can_mount(_doc_with_trigger_pad(), "kick_pedal", "", "pad", "pedal"), "")


func test_cowbell_fits_the_timbale_post() -> void:
	assert_eq(MountRules.can_mount(_doc_with("timbales", "timb"), "cowbell", "", "timb", "post"), "")


func test_hand_drum_pairs_swap_sides() -> void:
	for id in ["bongos", "timbales"]:
		var t := _t(id)
		var p := t.defaults()
		var small_x: float = t.strike_points(p)[0]["pos"].x
		p["small_side"] = "right"
		assert_near(t.strike_points(p)[0]["pos"].x, -small_x, 1e-5, id)
		assert_eq(t.param("small_side").mirror, "swap_enum", id)


func test_conga_label_follows_its_size() -> void:
	var t := _t("conga")
	var p := t.defaults()
	assert_true(t.parts_label(p, "in").begins_with("Conga"), t.parts_label(p, "in"))
	p["diameter"] = 10.0
	assert_true(t.parts_label(p, "in").begins_with("Quinto"))
	p["diameter"] = 12.5
	assert_true(t.parts_label(p, "in").begins_with("Tumba"))


func test_concert_bass_drum_tilts_its_head() -> void:
	var t := _t("concert_bass_drum")
	var p := t.defaults()
	p["tilt"] = 0.0
	var upright: Vector3 = t.strike_points(p)[0]["normal"]
	assert_near(upright.y, 0.0, 1e-5, "head faces the drummer at 0°")
	p["tilt"] = 90.0
	assert_near(t.strike_points(p)[0]["normal"].y, 1.0, 1e-5, "head faces up at 90°")


func test_gong_drum_is_single_headed_and_tilts_toward_the_drummer() -> void:
	var t := _t("gong_drum")
	var p := t.defaults()
	var sp: Dictionary = t.strike_points(p)[0]
	assert_near(sp["pos"].y, 0.6, 0.02)
	assert_true(sp["normal"].z > 0.1, "tilted toward the drummer")


func test_rug_is_flat_and_left_out_of_the_footprint() -> void:
	var t := _t("drum_rug")
	assert_false(t.in_footprint)
	assert_true(t.background)
	assert_eq(t.collision_shapes(t.defaults()).size(), 0)
	var n := t.build(t.defaults())
	var b := MeshKit.aabb_of(n)
	n.free()
	assert_near(b.size.x, 2.0, 0.01)
	assert_near(b.size.z, 1.6, 0.01)
	assert_true(b.size.y < 0.02)


func test_kit_settings_offer_the_rug() -> void:
	var panel := KitSettingsPanel.new()
	var store := KitStore.new(KitDoc.new_doc())
	panel.build(store)
	var found := false
	for c in panel.get_children():
		if c is Button and (c as Button).text == "Add rug":
			found = true
			assert_false((c as Button).disabled)
	panel.free()
	assert_true(found)


func test_pressing_an_unselected_rug_does_not_grab_it() -> void:
	var d := _doc_with("drum_rug", "rug")
	assert_false(Interaction.grabs_on_press(d, "rug", PackedStringArray()))
	assert_true(Interaction.grabs_on_press(d, "rug", PackedStringArray(["rug"])))
	d["items"].append({"id": "snare", "type": "snare_drum", "params": {}, "placement": KitDoc.floor_placement(0, 0), "locked": false})
	assert_true(Interaction.grabs_on_press(d, "snare", PackedStringArray()))


func test_electronic_pads_fit_their_holders() -> void:
	assert_eq(_t("mesh_pad").category, "electronic")
	assert_has(_t("mesh_pad").mounts_on, Socket.SNARE_BASKET)
	assert_has(_t("multi_pad").mounts_on, Socket.TOM_POST)
	assert_eq(_t("cymbal_pad").default_holder, "boom_cymbal_stand")
	assert_eq(_t("drum_module").default_holder, "tom_stand")


func test_percussion_accessories_hang_on_percussion_posts() -> void:
	for id in ["cowbell", "jam_block", "tambourine", "bar_chimes", "triangle"]:
		assert_eq(_t(id).category, "percussion", id)
		assert_has(_t(id).mounts_on, Socket.PERCUSSION_POST, id)
		assert_eq(_t(id).default_holder, "percussion_stand", id)
