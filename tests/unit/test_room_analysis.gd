extends TestCase
## The room model and its analysis: ringing, booms, loudness, the mics
## verdict, panel spots and tips. A practice room with the walls on and the
## Rock 5-piece unless a test says otherwise.


## A starter kit with the walls on, in a practice room or ("stage") a hall.
func _store(kit: String = "Rock 5-piece", mode: String = "floor") -> KitStore:
	var s := KitStore.new(StarterKits.build(kit))
	if mode == "stage":
		s.set_setting("environment.mode", "stage")
	s.set_setting("environment.room.enabled", true)
	return s


## Walls of `walls`, the ceiling and the floor of their own materials.
func _dress(s: KitStore, walls: String, ceiling: String, floor_id: String) -> void:
	for wall in RoomGeometry.WALLS:
		s.set_setting("environment.room.materials.%s" % wall, walls)
	s.set_setting("environment.room.materials.ceiling", ceiling)
	s.set_setting("environment.room.materials.floor", floor_id)


func _model(s: KitStore) -> Dictionary:
	return RoomModel.build(s.doc, KitWorld.compute(s.doc))


func _result(s: KitStore) -> Dictionary:
	return RoomAnalysis.compute(s.doc, KitWorld.compute(s.doc))


func _tips(r: Dictionary, kind: String) -> Array:
	return r["tips"].filter(func(t: Dictionary) -> bool: return t["kind"] == kind)


func _first(s: KitStore, type_id: String) -> String:
	for it in s.doc["items"]:
		if it["type"] == type_id:
			return it["id"]
	return ""


## The model's room constant in the middle bands.
func _mid_room_constant(m: Dictionary) -> float:
	var absorption := 0.0
	for p in m["pairs"]:
		absorption += (p["absorption"][2] + p["absorption"][3]) * 0.5
	return RoomAcoustics.room_constant(absorption, m["area"])


## Fails for every number in `v` that is not finite, naming where it is.
func _assert_finite(v: Variant, where: String) -> void:
	match typeof(v):
		TYPE_FLOAT:
			assert_true(is_finite(v), "%s is %s" % [where, v])
		TYPE_VECTOR2, TYPE_VECTOR3:
			for i in (2 if typeof(v) == TYPE_VECTOR2 else 3):
				assert_true(is_finite(v[i]), "%s is %s" % [where, v])
		TYPE_PACKED_FLOAT64_ARRAY, TYPE_ARRAY:
			for i in v.size():
				_assert_finite(v[i], "%s[%d]" % [where, i])
		TYPE_DICTIONARY:
			for k in v:
				_assert_finite(v[k], "%s.%s" % [where, k])


func test_ears_sit_beside_the_eyes() -> void:
	var b := BodyDims.compute(175, 0.56)
	var eye: Vector3 = b["eye"]
	assert_near(b["ear_l"].x, -0.0761, 1e-4)
	assert_near(b["ear_l"].x, -b["ear_r"].x, 1e-9)
	for key in ["ear_l", "ear_r"]:
		assert_near(b[key].y, eye.y, 1e-9, key)
		assert_near(b[key].z, eye.z + 0.0805, 1e-9, key)


func test_model_areas_and_volume() -> void:
	var m := _model(_store())
	assert_near(m["volume"], 40.95, 1e-6)
	assert_near(m["area"], 73.1, 1e-6)
	var expected := [23.4, 31.5, 18.2]
	for i in 3:
		assert_near(m["pairs"][i]["area"], expected[i], 1e-6, "pair %d" % i)


func test_a_rug_counts_as_carpet() -> void:
	var s := _store()
	var before: float = _model(s)["surfaces"]["floor"]["absorption"][4]
	var id := s.add_item("drum_rug", KitDoc.floor_placement(0.0, -0.2))
	assert_true(id != "", "the rug goes in")
	var p: Dictionary = KitDoc.find_item(s.doc, id)["params"]
	var expected := float(p["width"]) / 100.0 * float(p["depth"]) / 100.0 * (0.60 - 0.06)
	var rise: float = _model(s)["surfaces"]["floor"]["absorption"][4] - before
	assert_near(rise, expected, expected * 0.01)


func test_a_panel_lowers_the_ringing() -> void:
	var s := _store()
	var r := _result(s)
	var panels := _tips(r, "panel")
	assert_false(panels.is_empty(), "the bare practice room gets panel tips")
	assert_eq(s.add_items([panels[0]["add"]], {}, false).size(), 1)
	var after := _result(s)
	assert_true(after["rt"][2] < r["rt"][2], "500 Hz rings less")
	assert_true(after["rt"][3] < r["rt"][3], "1 kHz rings less")


func test_full_audience_lowers_hall_ringing() -> void:
	var s := _store("Rock 5-piece", "stage")
	s.set_setting("environment.room.audience", "empty")
	var empty: float = _result(s)["ringing"]["mid"]
	s.set_setting("environment.room.audience", "full")
	var full: float = _result(s)["ringing"]["mid"]
	assert_true(full < empty, "full %s, empty %s" % [full, empty])


func test_levels_use_the_direct_and_room_sound() -> void:
	for s in [_store(), _store("Rock 5-piece", "stage")]:
		var world := KitWorld.compute(s.doc)
		var m := RoomModel.build(s.doc, world)
		var room_constant := _mid_room_constant(m)
		var levels: Array = RoomAnalysis.compute(s.doc, world)["levels"]
		assert_eq(levels.size(), m["listeners"].size())
		for i in levels.size():
			var d: float = (m["listeners"][i]["pos"] as Vector3).distance_to(m["origin"])
			assert_eq(levels[i]["name"], m["listeners"][i]["name"])
			assert_near(levels[i]["distance"], d, 1e-6)
			assert_eq(levels[i]["db"], roundi(RoomAcoustics.level_at(100.0, d, room_constant)), levels[i]["name"])


func test_no_throne_ears_at_the_drummer_spot() -> void:
	var s := _store()
	s.remove(PackedStringArray([_first(s, "throne")]))
	var m := _model(s)
	assert_eq(m["listeners"][0]["name"], "Left ear")
	assert_eq(m["listeners"][1]["name"], "Right ear")
	var expected: Vector3 = BodyDims.compute(175, 0.56)["ear_l"] + Vector3(0, 0, 0.35)
	assert_vec_near(m["listeners"][0]["pos"], expected, 1e-6)


func test_practice_verdict_lines() -> void:
	assert_eq(RoomAnalysis.practice_verdict(84)["lines"], [])
	var v := RoomAnalysis.practice_verdict(85)
	assert_eq(v["title"], "No mics needed: the kit is about 85 dB at your ears")
	assert_eq(v["lines"], ["Wear hearing protection"])


func test_stage_verdict_thresholds() -> void:
	assert_eq(RoomAnalysis.stage_verdict(94, 10, 3, 0.8), "Mics needed")
	assert_eq(RoomAnalysis.stage_verdict(95, 10, 3, 1.3), "Mics needed for clarity")
	assert_eq(RoomAnalysis.stage_verdict(95, 9, 3, 1.3), "Loud enough on its own")
	assert_eq(RoomAnalysis.stage_verdict(95, 10, 3, 1.2), "Loud enough on its own")


## The verdicts compare the ringing as the Room tab shows it, in tenths of a
## second, so they never disagree with the number beside them.
func test_verdicts_compare_the_shown_ringing() -> void:
	var aim := RoomAnalysis.target("floor", 50.0)
	assert_false(RoomAnalysis.is_too_long(snappedf(0.5, 0.1), aim), "0.5 s suits 0.3-0.5 s")
	assert_true(RoomAnalysis.is_too_long(snappedf(0.6, 0.1), aim), "0.6 s is too long")
	var hall := RoomAnalysis.target("stage", 9000.0)
	assert_near(hall.y, 1.2, 1e-6)
	assert_false(RoomAnalysis.is_too_long(snappedf(1.2, 0.1), hall), "1.2 s suits up to 1.2 s")
	assert_true(RoomAnalysis.is_too_long(snappedf(1.3, 0.1), hall))
	assert_false(RoomAnalysis.is_boomy(snappedf(1.5, 0.1), snappedf(1.0, 0.1)), "1.5 s is not more than half again 1.0 s")
	assert_false(RoomAnalysis.is_boomy(snappedf(0.3, 0.1), snappedf(0.2, 0.1)))
	assert_true(RoomAnalysis.is_boomy(snappedf(1.6, 0.1), snappedf(1.0, 0.1)))
	assert_eq(RoomAnalysis.stage_verdict(95, 10, 3, snappedf(1.2, 0.1)), "Loud enough on its own", "1.2 s is not over 1.2 s")


## A room whose middle ringing reads 0.5 s suits a practice room: it is not
## too long, and only the surfaces that echo get panel tips.
func test_ringing_that_reads_in_range_is_not_too_long() -> void:
	var s := _store()
	s.set_setting("environment.room.materials.ceiling", "acoustic_tiles")
	s.set_setting("environment.room.materials.floor", "carpet")
	s.set_setting("environment.room.height", 2.4)
	var r := _result(s)
	assert_true(r["ringing"]["mid_raw"] > 0.5 and r["ringing"]["mid_raw"] < 0.55, "raw %s" % r["ringing"]["mid_raw"])
	assert_eq("%.1f s" % r["ringing"]["mid"], "0.5 s")
	assert_false(r["too_long"], "0.5 s is in 0.3-0.5 s")
	# One flutter (front and back), a hard ceiling and a hard right wall.
	s = _store()
	s.set_setting("environment.room.materials.left", "curtains")
	s.set_setting("environment.room.materials.floor", "carpet")
	s.set_setting("environment.room.height", 2.0)
	r = _result(s)
	assert_true(r["ringing"]["mid_raw"] > 0.5 and r["ringing"]["mid_raw"] < 0.55, "raw %s" % r["ringing"]["mid_raw"])
	assert_false(r["too_long"])
	assert_eq(r["echoes"], [{"kind": "flutter", "surfaces": PackedStringArray(["front", "back"])}])
	var panels := _tips(r, "panel")
	assert_false(panels.is_empty(), "the echoing walls still get panels")
	for tip in panels:
		assert_true(tip["spot"]["surface"] in ["front", "back"], "a ringing-driven tip on the %s" % tip["spot"]["surface"])
	assert_eq(_tips(r, "damped"), [])


## The tips and the back row give distances only as precisely as an
## estimate is: 0.1 m, or whole inches in feet and inches.
func test_distances_are_as_precise_as_estimates() -> void:
	var want := {"cm": RegEx.create_from_string("^\\d+(\\.\\d)? m$"), "in": RegEx.create_from_string("^(\\d+ ft )?\\d+ in$")}
	var distance := RegEx.create_from_string("(?:wall, |Ceiling panel |dB at )(.+?)(?: from the |, playing)")
	for units in want:
		for mode in ["floor", "stage"]:
			var s := _store("Rock 5-piece", mode)
			s.set_setting("units", units)
			var r := _result(s)
			var lines := PackedStringArray()
			for tip in _tips(r, "panel"):
				lines.append(tip["text"])
			if mode == "stage":
				lines.append_array(r["verdict"]["lines"])
			assert_true(lines.size() >= 2, "%s %s: %s" % [units, mode, lines])
			for line in lines:
				var m := distance.search(line)
				assert_true(m != null and want[units].search(m.get_string(1)) != null, "%s: '%s'" % [units, line])


func test_empty_kit_shows_ringing_and_booms_only() -> void:
	var s := KitStore.new()
	s.set_setting("environment.room.enabled", true)
	var r := _result(s)
	assert_true(r["enabled"])
	assert_true(r["ringing"]["mid"] > 0.0, "ringing shows")
	assert_false(r["booms"].is_empty(), "booms show")
	assert_eq(r["levels"], [])
	assert_eq(r["verdict"], {})
	assert_eq(r["spots"], [])
	assert_eq(_tips(r, "panel"), [])
	assert_eq(_tips(r, "echo"), [])
	assert_false(r["has_kit"])


func test_spots_lie_on_walls_and_ceiling() -> void:
	for s in [_store(), _store("Rock 5-piece", "stage")]:
		var env: Dictionary = s.doc["environment"]
		var spots: Array = _result(s)["spots"]
		assert_false(spots.is_empty(), "%s has spots" % env["mode"])
		for spot in spots:
			var surface: String = spot["surface"]
			assert_true(RoomGeometry.WALLS.has(surface) or surface == "ceiling", surface)
			var half := AcousticPanel.panel_size({"size": spot["size"], "turned": spot["turned"]}) * 0.5
			var extent := RoomGeometry.surface_size(env, surface)
			var at := Vector2(spot["u"], spot["v"])
			# Within a Vector2's precision.
			assert_true(at.x - half.x >= -1e-5 and at.y - half.y >= -1e-5, "%s inside its surface" % str(spot))
			assert_true(at.x + half.x <= extent.x + 1e-5 and at.y + half.y <= extent.y + 1e-5, "%s inside its surface" % str(spot))


func test_well_damped_room_gets_no_panel_tips() -> void:
	var s := _store()
	_dress(s, "curtains", "acoustic_tiles", "carpet")
	var r := _result(s)
	assert_false(r["too_long"])
	assert_eq(_tips(r, "panel"), [])
	assert_eq(_tips(r, "damped"), [])


func test_flutter_tip_for_two_bare_facing_walls() -> void:
	var s := _store()
	_dress(s, "curtains", "acoustic_tiles", "carpet")
	s.set_setting("environment.room.materials.left", "glass")
	s.set_setting("environment.room.materials.right", "glass")
	var world := KitWorld.compute(s.doc)
	var r := RoomAnalysis.compute(s.doc, world)
	assert_has(r["echoes"], {"kind": "flutter", "surfaces": PackedStringArray(["left", "right"])})
	var echo := _tips(r, "echo")
	assert_false(echo.is_empty(), "an echo tip")
	var add: Dictionary = echo[0]["add"]
	assert_eq(add["type"], "wall_panel")
	assert_eq(add["placement"]["surface"], "left")
	assert_near(add["placement"]["v"], BodyDims.for_kit(s.doc, world)["ear_l"].y, 0.05)


func test_slap_back_on_a_deep_hall() -> void:
	var s := _store("Rock 5-piece", "stage")
	s.set_setting("environment.room.audience", "empty")
	assert_has(_result(s)["echoes"], {"kind": "slap", "surfaces": PackedStringArray(["front"])})


## A full audience covers the hall's floor, so the floor and the ceiling no
## longer flutter; an empty hall still does.
func test_audience_softens_the_hall_floor() -> void:
	var floor_ceiling := {"kind": "flutter", "surfaces": PackedStringArray(["floor", "ceiling"])}
	var s := _store("Rock 5-piece", "stage")
	s.set_setting("environment.room.audience", "empty")
	var empty := _result(s)
	assert_has(empty["echoes"], floor_ceiling)
	s.set_setting("environment.room.audience", "full")
	var full := _result(s)
	assert_false(full["echoes"].has(floor_ceiling), "echoes %s" % [full["echoes"]])
	for tip in _tips(full, "echo"):
		assert_false(tip["text"].contains("floor and the ceiling"), tip["text"])


func test_boomy_room_gets_trap_tips_back_corners_first() -> void:
	var s := _store()
	_dress(s, "curtains", "acoustic_tiles", "carpet")
	var r := _result(s)
	assert_true(r["boomy"], "low %s, mid %s" % [r["ringing"]["low"], r["ringing"]["mid"]])
	var traps := _tips(r, "trap")
	assert_true(traps.size() >= 2, "trap tips")
	assert_eq(traps[0]["add"]["placement"]["corner"], "back_left")
	assert_eq(traps[1]["add"]["placement"]["corner"], "back_right")


## A trap tip is offered only for a corner a trap fits in: in a 2 x 2 m room
## the Metal kit fills the front corners.
func test_trap_tips_only_where_a_trap_fits() -> void:
	var s := _store("Metal double-kick")
	s.set_setting("environment.room.length", 2.0)
	s.set_setting("environment.room.width", 2.0)
	var traps := _tips(_result(s), "trap")
	assert_eq(traps.map(func(t: Dictionary) -> String: return t["add"]["placement"]["corner"]), ["back_left", "back_right"])
	for tip in traps:
		assert_eq(s.try_add([tip["add"]])["reason"], "", tip["text"])


## Spots that are all taken (each with a panel in the way) don't make the
## room well damped while it still rings too long.
func test_no_damped_tip_while_spots_are_only_taken() -> void:
	var s := _store()
	var r := _result(s)
	for round in 3:
		if r["spots"].is_empty():
			break
		for spot in r["spots"]:
			var spec := {"type": "ceiling_panel" if spot["surface"] == "ceiling" else "wall_panel", "params": {"size": "60x60", "thickness": "5"},
				"placement": KitDoc.surface_placement(spot["surface"], spot["u"], spot["v"])}
			assert_eq(s.add_items([spec], {}, false).size(), 1, "a small panel on %s" % spot["surface"])
		r = _result(s)
	assert_eq(r["spots"], [], "every spot is taken")
	assert_true(r["too_long"], "mid %s" % r["ringing"]["mid_raw"])
	assert_eq(_tips(r, "damped"), [])


## When every surface that could take a panel absorbs well already, no panel
## would help.
func test_damped_when_every_surface_absorbs_already() -> void:
	var s := _store()
	s.set_setting("environment.room.length", 100.0)
	s.set_setting("environment.room.width", 100.0)
	s.set_setting("environment.room.height", 30.0)
	_dress(s, "curtains", "acoustic_tiles", "carpet")
	var r := _result(s)
	assert_true(r["too_long"])
	assert_eq(_tips(r, "panel"), [])
	assert_eq(_tips(r, "damped").size(), 1)
	assert_eq(r["tips"][-1]["text"], RoomAnalysis.DAMPED)


func test_echo_tip_slides_to_a_free_spot() -> void:
	var s := _store()
	_dress(s, "curtains", "acoustic_tiles", "carpet")
	s.set_setting("environment.room.materials.left", "glass")
	s.set_setting("environment.room.materials.right", "glass")
	var first: Dictionary = _tips(_result(s), "echo")[0]["add"]
	assert_eq(s.add_items([first], {}, false).size(), 1)
	var r := _result(s)
	assert_has(r["echoes"], {"kind": "flutter", "surfaces": PackedStringArray(["left", "right"])})
	var echo := _tips(r, "echo")
	assert_false(echo.is_empty(), "the flutter still has a tip")
	var next: Dictionary = echo[0]["add"]
	assert_eq(next["placement"]["surface"], "left")
	assert_true(absf(float(next["placement"]["u"]) - float(first["placement"]["u"])) > 0.5, "a different spot")
	assert_eq(s.try_add([next])["reason"], "")


## No two tips' panels meet, so the first two go in together.
func test_first_two_tips_go_in_together() -> void:
	for s in [_store(), _store("Rock 5-piece", "stage")]:
		var panels := _tips(_result(s), "panel")
		assert_true(panels.size() >= 2, "two panel tips")
		var count: int = s.doc["items"].size()
		assert_eq(s.add_items([panels[0]["add"], panels[1]["add"]], {}, false).size(), 2)
		assert_eq(s.doc["items"].size(), count + 2)


## Every panel and echo tip goes in at once, in a small room too: tips skip
## or slide off each other's panels and the pieces.
func test_all_tips_go_in_together() -> void:
	var small := _store("Metal double-kick")
	small.set_setting("environment.room.length", 3.0)
	small.set_setting("environment.room.width", 3.0)
	small.set_setting("environment.room.height", 2.4)
	for s in [_store(), _store("Rock 5-piece", "stage"), small]:
		var specs := []
		for tip in _result(s)["tips"]:
			if tip["kind"] == "panel" or tip["kind"] == "echo":
				specs.append(tip["add"])
		assert_true(specs.size() >= 4, "%d tips" % specs.size())
		assert_eq(s.try_add(specs)["reason"], "")


func test_tip_add_then_undo() -> void:
	var s := _store()
	var r := _result(s)
	var tip: Dictionary = r["tips"].filter(func(t: Dictionary) -> bool: return not t["add"].is_empty())[0]
	var count: int = s.doc["items"].size()
	assert_eq(s.add_items([tip["add"]], {}, false).size(), 1)
	assert_eq(s.doc["items"].size(), count + 1)
	assert_true(_result(s)["ringing"]["mid_raw"] < r["ringing"]["mid_raw"], "the ringing drops")
	assert_true(s.undo())
	assert_eq(s.doc["items"].size(), count)
	assert_near(_result(s)["ringing"]["mid_raw"], r["ringing"]["mid_raw"], 1e-12)


func test_extreme_rooms_give_finite_results() -> void:
	var rooms := [[1.5, 1.5, 2.0, "glass", "glass", "tiles"], [100.0, 100.0, 30.0, "curtains", "acoustic_tiles", "carpet"]]
	for room in rooms:
		var s := _store("Metal double-kick")
		s.set_setting("environment.room.length", room[0])
		s.set_setting("environment.room.width", room[1])
		s.set_setting("environment.room.height", room[2])
		_dress(s, room[3], room[4], room[5])
		var r := _result(s)
		_assert_finite(r, "%s m room" % room[0])
		assert_true(r["booms"].size() <= RoomAcoustics.MODE_LIMIT, "%d booms" % r["booms"].size())


## The starter kit with the most pieces in the biggest room, the default
## practice room (the most spots) and the hall. The world is worked out
## first, as the app has it. Times are at the reference speed; a reading over
## budget gets more tries, as in test_detail_budget.gd.
func test_recalculation_is_fast() -> void:
	var biggest := ""
	var most := -1
	for n in StarterKits.names():
		var count: int = StarterKits.build(n)["items"].size()
		if count > most:
			biggest = n
			most = count
	var big := _store(biggest)
	big.set_setting("environment.room.length", 100.0)
	big.set_setting("environment.room.width", 100.0)
	big.set_setting("environment.room.height", 30.0)
	var cases := {"the 100 x 100 x 30 m room": big, "the practice room": _store(biggest), "the hall": _store(biggest, "stage")}
	for label in cases:
		var doc: Dictionary = cases[label].doc
		var world := KitWorld.compute(doc)
		var work := func() -> void: RoomAnalysis.compute(doc, world)
		var best := INF
		var runs := 0
		while runs < 3 or (best >= 5.0 and runs < 7):
			best = minf(best, KitStats.timed(work))
			runs += 1
		assert_true(best < 5.0, "%s: %.2f ms at the reference speed (budget 5, best of %d)" % [label, best, runs])
