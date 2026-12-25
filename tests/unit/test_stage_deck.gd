extends TestCase
## The Stage category and its first piece, the stage deck: true-to-scale deck
## sizes on a 1 m or 4 ft grid, legs and braces by the leg rules, and a deck
## that stands on the ground whatever is under it.


func _deck(p: Dictionary) -> Node3D:
	var t := PartRegistry.get_type("stage_deck")
	return t.build(t.defaults().merged(p, true))


## A kit with one deck at the origin, in `units` with `deck_set` decks.
func _doc_with_deck(params: Dictionary, units: String = "cm", deck_set: String = "metric") -> Dictionary:
	var d := KitDoc.new_doc()
	d["units"] = units
	d["environment"]["deck_set"] = deck_set
	var t := PartRegistry.get_type("stage_deck")
	d["items"].append({"id": "deck", "type": "stage_deck", "params": t.defaults().merged(params, true), "placement": KitDoc.floor_placement(0, 0), "locked": false})
	return d


## The parts list as label -> qty.
func _rows(doc: Dictionary) -> Dictionary:
	var out := {}
	for r in PartsList.rows(doc):
		out[r["label"]] = r["qty"]
	return out


func _leg_rows(rows: Dictionary) -> Array:
	return rows.keys().filter(func(l: String) -> bool:
		return l.begins_with("Deck leg") or l.begins_with("Scaffold upright") or l.begins_with("Cross brace"))


func test_deck_sizes_are_true_to_scale() -> void:
	assert_eq(StageDecks.size_of("2x1"), Vector2(2.0, 1.0))
	assert_vec_near(Vector3(StageDecks.size_of("8x4").x, 0, StageDecks.size_of("8x4").y), Vector3(2.4384, 0, 1.2192))
	assert_eq(StageDecks.full("metric"), "2x1")
	assert_eq(StageDecks.square("imperial"), "4x4")
	assert_eq(StageDecks.full("imperial"), "8x4")
	assert_eq(StageDecks.square("metric"), "1x1")
	var want := {
		"2x1": [2.0, 1.0, "2 × 1 m", "metric"], "1x1": [1.0, 1.0, "1 × 1 m", "metric"],
		"2x0.5": [2.0, 0.5, "2 × 0.5 m", "metric"], "1x0.5": [1.0, 0.5, "1 × 0.5 m", "metric"],
		"8x4": [2.4384, 1.2192, "8 × 4 ft", "imperial"], "4x4": [1.2192, 1.2192, "4 × 4 ft", "imperial"],
		"8x2": [2.4384, 0.6096, "8 × 2 ft", "imperial"], "4x2": [1.2192, 0.6096, "4 × 2 ft", "imperial"],
	}
	assert_eq(StageDecks.SIZES.keys(), want.keys(), "the eight sizes, metric first")
	for id in want:
		var s: Dictionary = StageDecks.SIZES[id]
		# Vectors are single precision: within a micrometre.
		assert_near(s["size"].x, want[id][0], 1e-6, id)
		assert_near(s["size"].y, want[id][1], 1e-6, id)
		assert_eq(s["label"], want[id][2], id)
		assert_eq(s["set"], want[id][3], id)
	assert_eq(StageDecks.GRID, {"metric": 1.0, "imperial": 1.2192})
	assert_eq(StageDecks.THICKNESS, 0.10)
	var t := PartRegistry.get_type("stage_deck")
	assert_eq(t.param("size").option_values(), want.keys(), "a deck offers every size")
	assert_eq(t.defaults(), {"size": "2x1", "height": 0.6, "top": "black", "base": 0.0})
	# Its top above the ground: up to a 0.8 m riser on a 2 m stage.
	assert_eq([t.param("height").min_value, t.param("height").max_value, t.param("height").unit], [0.2, 2.8, "m"])
	assert_true(t.param("base").hidden, "the base is the app's, not the user's")
	# A deck's height less its frame: a deck can stand on the highest deck there is.
	assert_eq([t.param("base").min_value, t.param("base").max_value, t.param("base").unit], [0.0, 2.7, "m"])
	assert_eq(t.param("top").options, [["phenolic", "Phenolic hexa"], ["black", "Black paint"], ["carpet", "Carpet"]])
	assert_eq([t.param("size").label, t.param("height").label, t.param("top").label], ["Size", "Height", "Top"])
	assert_eq([t.name, t.category, t.subcategory], ["Stage deck", "stage", "Decks"])
	assert_eq(t.description, "Aluminium frame with a 21 mm birch top. Rated 750 kg/m².")
	assert_true(t.background and t.on_ground and not t.in_footprint and t.is_floor(), "a background piece on the ground, out of the footprint")


func test_deck_top_stands_at_its_height() -> void:
	for level in [Detail.NORMAL, Detail.HIGH]:
		Detail.set_level(level)
		var n := _deck({"size": "2x1", "height": 0.6, "base": 0.0})
		var b := MeshKit.aabb_of(n)
		assert_near(b.end.y, 0.6, 0.002, level + " top")
		assert_near(b.position.y, 0.0, 0.002, level + " bottom")
		assert_near(b.size.x, 2.0, 0.002, level + " x span")
		assert_near(b.size.z, 1.0, 0.002, level + " z span")
		n.free()
	var big := _deck({"size": "8x4", "height": 1.2})
	var bb := MeshKit.aabb_of(big)
	assert_near(bb.size.x, 2.4384, 0.002, "an 8 × 4 ft deck")
	assert_near(bb.size.z, 1.2192, 0.002)
	assert_near(bb.end.y, 1.2, 0.002)
	big.free()
	var shapes := ModelShapes.of(PartRegistry.get_type("stage_deck"), PartRegistry.get_type("stage_deck").defaults())
	assert_true(shapes.size() > 0, "the deck has shapes to pick it by")


func test_legs_reach_down_to_the_base() -> void:
	var n := _deck({"size": "2x1", "height": 1.0, "base": 0.6})
	var b := MeshKit.aabb_of(n)
	assert_near(b.position.y, 0.6, 0.002, "lowest point")
	assert_near(b.end.y, 1.0, 0.002, "top")
	n.free()
	# A leg shorter than 2 cm is left out: the frame stands on the base.
	var low := _deck({"size": "2x1", "height": 0.7, "base": 0.59})
	assert_near(MeshKit.aabb_of(low).position.y, 0.6, 0.002, "no leg under 2 cm")
	assert_eq(_parts(low, "Leg"), 0)
	low.free()
	# The model has the legs and braces the parts list counts.
	for c in [[0.6, 4, 0], [1.2, 4, 2], [1.7, 4, 4]]:
		var n2 := _deck({"size": "2x1", "height": c[0]})
		assert_eq([_parts(n2, "Leg"), _parts(n2, "Foot"), _parts(n2, "Brace")], [c[1], c[1], c[2]], "at %s m" % c[0])
		n2.free()


func _parts(root: Node, part: String) -> int:
	return root.get_children().filter(func(c: Node) -> bool: return str(c.name).contains(part)).size()


func test_footprint_turns_in_quarter_steps() -> void:
	assert_eq(StageDecks.footprint(1.0, 0.0, 90.0, Vector2(2, 1)), Rect2(0.5, -1.0, 1.0, 2.0))
	assert_eq(StageDecks.footprint(1.0, 0.0, 80.0, Vector2(2, 1)), Rect2(0.5, -1.0, 1.0, 2.0))
	assert_eq(StageDecks.footprint(1.0, 0.0, 0.0, Vector2(2, 1)), Rect2(0.0, -0.5, 2.0, 1.0))
	assert_eq(StageDecks.footprint(1.0, 0.0, 170.0, Vector2(2, 1)), Rect2(0.0, -0.5, 2.0, 1.0))
	assert_eq(StageDecks.footprint(1.0, 0.0, -90.0, Vector2(2, 1)), Rect2(0.5, -1.0, 1.0, 2.0))


func test_snap_keeps_sizes_on_the_grid() -> void:
	assert_near(StageDecks.snap(7.4, "metric", 2, 20), 7.0)
	assert_near(StageDecks.snap(7.6, "metric", 2, 20), 8.0)
	assert_near(StageDecks.snap(7.0, "imperial", 2, 20), 7.3152)
	assert_near(StageDecks.snap(1.0, "imperial", 2, 20), 2.4384)
	assert_near(StageDecks.snap_up(7.5, "metric", 2, 20), 8.0)
	assert_near(StageDecks.snap(25.0, "metric", 2, 20), 20.0, 1e-4, "kept inside the top limit")
	assert_near(StageDecks.snap(25.0, "imperial", 2, 20), 16 * 1.2192, 1e-4, "the last whole step under 20 m")
	assert_near(StageDecks.snap_up(7.3152, "imperial", 2, 20), 7.3152, 1e-9, "a whole step stays put")
	assert_near(StageDecks.snap_up(7.1, "metric", 2, 20), 8.0)
	assert_near(StageDecks.snap_up(1.0, "metric", 2, 20), 2.0, 1e-9, "kept inside the bottom limit")


func test_parts_rows_count_legs_and_braces() -> void:
	var rows := _rows(_doc_with_deck({"size": "2x1", "height": 1.2, "base": 0.0, "top": "black"}))
	assert_eq(rows.get("Stage deck, 2 × 1 m, black paint top"), 1)
	assert_eq(rows.get("Deck leg, " + Units.format_short(1.10, "cm")), 4, str(rows))
	assert_eq(rows.get("Cross brace, " + Units.format_short(2.0, "cm")), 2, str(rows))
	assert_eq(_leg_rows(rows).size(), 2, "legs and long-side braces only: %s" % str(rows))
	var tall := _rows(_doc_with_deck({"size": "2x1", "height": 1.7, "base": 0.0}))
	assert_eq(tall.get("Scaffold upright, " + Units.format_short(1.60, "cm")), 4, str(tall))
	assert_eq(tall.get("Cross brace, " + Units.format_short(2.0, "cm")), 2, str(tall))
	assert_eq(tall.get("Cross brace, " + Units.format_short(1.0, "cm")), 2, str(tall))
	assert_false(tall.keys().any(func(l: String) -> bool: return l.begins_with("Deck leg")), "uprights, not legs")
	var flat := _rows(_doc_with_deck({"size": "2x1", "height": 0.1, "base": 0.0}))
	assert_eq(_leg_rows(flat), [], "no legs under a deck on its frame")
	assert_eq(flat.get("Stage deck, 2 × 1 m, black paint top"), 1)
	# Legs round up to the next 5 cm; under 1 m they have no braces.
	var short := _rows(_doc_with_deck({"size": "1x1", "height": 0.62, "top": "carpet"}))
	assert_eq(short.get("Stage deck, 1 × 1 m, carpet top"), 1)
	assert_eq(short.get("Deck leg, " + Units.format_short(0.55, "cm")), 4, str(short))
	assert_eq(_leg_rows(short).size(), 1, str(short))
	var ft := _rows(_doc_with_deck({"size": "8x4", "height": 1.2, "top": "phenolic"}, "in", "imperial"))
	assert_eq(ft.get("Stage deck, 8 × 4 ft, phenolic hexa top"), 1)
	assert_eq(ft.get("Deck leg, " + Units.format_short(1.10, "in")), 4, str(ft))
	assert_eq(ft.get("Cross brace, " + Units.format_short(2.4384, "in")), 2, str(ft))
	var t := PartRegistry.get_type("stage_deck")
	assert_eq(t.parts_extras(t.defaults(), "cm"), StageDecks.leg_rows(0.6, 0.0, Vector2(2, 1), "cm"))
	assert_eq(PartType.new().parts_extras({}, "cm"), PackedStringArray(), "most pieces have no extra rows")


func test_parts_list_groups_decks_under_stage() -> void:
	var rows := PartsList.rows(_doc_with_deck({}))
	assert_true(rows.size() > 0 and rows.all(func(r: Dictionary) -> bool: return r["category"] == "Stage"), str(rows))


func test_stage_is_a_category() -> void:
	assert_eq(PartRegistry.CATEGORY_ORDER, ["drums", "cymbals", "hardware", "percussion", "electronic", "sound", "stage", "room"])
	assert_eq(PartsList.CATEGORY_NAMES["stage"], "Stage")
	assert_eq(CatalogPanel.CATEGORY_NAMES["stage"], "Stage")
	assert_true(Setting.is_stage_type("stage_deck"))


func test_a_deck_from_the_catalog_takes_the_kit_set() -> void:
	var t := PartRegistry.get_type("stage_deck")
	var metric := KitStore.new()
	metric.set_setting("environment.deck_set", "metric")
	assert_eq(t.defaults_in(metric.doc)["size"], "2x1")
	var imperial := KitStore.new()
	imperial.set_setting("environment.deck_set", "imperial")
	assert_eq(t.defaults_in(imperial.doc)["size"], "8x4")
	imperial.set_setting("environment.mode", "stage")
	imperial.set_setting("environment.stage.top", "phenolic")
	imperial.set_setting("environment.stage.height", 1.1)
	var p := t.defaults_in(imperial.doc)
	assert_eq(p["top"], "phenolic", "the top follows the stage's")
	assert_near(p["height"], 1.1, 1e-9, "and the height")
	assert_eq(p["base"], 0.0)
	assert_eq(PartRegistry.get_type("snare_drum").defaults_in(imperial.doc), PartRegistry.get_type("snare_drum").defaults(), "other pieces take their own defaults")
	# A catalog add, click or drop, gets them. Beside the stage, as decks
	# can't overlap at one level.
	var plan := PlanAdd.plan(imperial.doc, "stage_deck", "", Vector2(8, 2))
	var ids := imperial.add_items(plan["specs"], plan.get("updates", {}), true)
	assert_eq(ids.size(), 1)
	var added := KitDoc.find_item(imperial.doc, ids[0]) if ids.size() == 1 else {}
	assert_eq(added.get("params", {}).get("size"), "8x4", "an imperial kit's deck is 8 × 4 ft")
	assert_eq(added.get("params", {}).get("top"), "phenolic")
	var drop := DropPlan.compute(imperial, "stage_deck", "", Vector2(-8, 1))
	assert_eq(drop["reason"], "")
	var dropped := KitDoc.find_item(drop["work"], drop["ids"][0]) if drop["ids"].size() == 1 else {}
	assert_eq(dropped.get("params", {}).get("size"), "8x4", "a dropped deck too")


## A deck stands at y 0 on the Floor, on the riser and on the stage: its own
## height says how tall it is.
func test_ground_pieces_stand_at_zero() -> void:
	var d := _doc_with_deck({})
	d["environment"]["riser"]["enabled"] = true
	d["environment"]["riser"]["x"] = 0.0
	d["environment"]["riser"]["z"] = 0.0
	d["items"].append({"id": "seat", "type": "throne", "params": PartRegistry.get_type("throne").defaults(), "placement": KitDoc.floor_placement(0, 0), "locked": false})
	StageRules.sync(d)
	var w := KitWorld.compute(d)
	assert_eq((w["xforms"]["deck"] as Transform3D).origin.y, 0.0, "a deck on the riser's spot")
	assert_near((w["xforms"]["seat"] as Transform3D).origin.y, 0.4, 1e-6, "the throne stands on the riser")
	d["environment"]["mode"] = "stage"
	StageRules.relay(d)
	StageRules.sync(d)
	w = KitWorld.compute(d)
	assert_eq((w["xforms"]["deck"] as Transform3D).origin.y, 0.0, "a deck on the stage's spot")
	var pl: Dictionary = d["items"][0]["placement"]
	pl["x"] = 1.5
	pl["rot_y"] = 90.0
	var xf: Transform3D = KitWorld.compute(d)["xforms"]["deck"]
	assert_vec_near(xf.origin, Vector3(1.5, 0, 0), 1e-9)
	assert_vec_near(xf.basis.x, Vector3(0, 0, -1), 1e-6, "turned like any floor piece")


func test_decks_go_with_their_setting() -> void:
	var s := KitStore.new()
	s.set_setting("environment.deck_set", "metric")
	s.set_setting("environment.mode", "stage")
	# Beside the stage: decks can't overlap at one level.
	var deck := s.add_item("stage_deck", KitDoc.floor_placement(6, 1, 90))
	assert_true(deck != "", "added on Stage")
	var placed: Dictionary = KitDoc.find_item(s.doc, deck).duplicate(true)
	s.set_setting("environment.mode", "outdoor")
	assert_true(KitDoc.find_item(s.doc, deck).is_empty(), "gone on Outdoor")
	s.set_setting("environment.mode", "stage")
	assert_eq(KitDoc.find_item(s.doc, deck), placed, "back on Stage with the same id and placement")
