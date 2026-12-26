extends TestCase
## Built for you: the stage's and the riser's sliders lay them out in real
## decks of the kit's deck set, in rows from the front with staggered joins,
## and every change to them lays them out again, reusing the decks' ids.


func _metric_stage() -> KitStore:
	var s := KitStore.new()
	s.set_setting("environment.deck_set", "metric")
	s.set_setting("environment.mode", "stage")
	return s


func _decks(s: KitStore, built := "stage") -> Array:
	return s.doc["items"].filter(func(it): return it["type"] == "stage_deck" and it.get("built", "") == built)


func _ids(items: Array) -> Array:
	return items.map(func(it: Dictionary) -> String: return it["id"])


func _sizes(items: Array) -> Array:
	var out := items.map(func(it: Dictionary) -> String: return it["params"]["size"])
	out.sort()
	return out


## A laid-out deck's rectangle [x0, z0, x1, z1] in double precision: its size
## in whole grid steps of `g` (a deck's Vector2 size is single precision).
func _rect(d: Dictionary, g: float) -> Array:
	var cells: Vector2 = (StageDecks.size_of(d["size"]) / g).round()
	var w := cells.x * g
	var dz := cells.y * g
	if posmod(roundi(float(d["rot_y"]) / 90.0), 2) == 1:
		var swap := w
		w = dz
		dz = swap
	return [float(d["x"]) - w * 0.5, float(d["z"]) - dz * 0.5, float(d["x"]) + w * 0.5, float(d["z"]) + dz * 0.5]


## Laid-out items as grid entries ({"size", "x", "z", "rot_y"}).
func _as_grid(items: Array) -> Array:
	return items.map(func(it: Dictionary) -> Dictionary:
		var p: Dictionary = it["placement"]
		return {"size": it["params"]["size"], "x": p["x"], "z": p["z"], "rot_y": p["rot_y"]})


## The middle of what `items` cover: [x, z].
func _centre(items: Array, g: float) -> Array:
	var lo := Vector2(INF, INF)
	var hi := -lo
	for d in _as_grid(items):
		var r := _rect(d, g)
		lo = lo.min(Vector2(r[0], r[1]))
		hi = hi.max(Vector2(r[2], r[3]))
	return [(lo.x + hi.x) * 0.5, (lo.y + hi.y) * 0.5]


func test_metric_8_by_6_lays_21_full_and_6_square_decks() -> void:
	var g := StageLayout.grid(8.0, 6.0, "metric")
	assert_eq(g.size(), 27)
	assert_eq(g.filter(func(d): return d["size"] == "2x1").size(), 21)
	assert_eq(g.filter(func(d): return d["size"] == "1x1").size(), 6)
	assert_eq(g.filter(func(d): return d["rot_y"] == 0.0).size(), 27, "no deck is turned")


func test_imperial_24_by_20_ft_lays_13_full_and_4_square() -> void:
	var g := StageLayout.grid(7.3152, 6.096, "imperial")
	assert_eq(g.size(), 17)
	assert_eq(g.filter(func(d): return d["size"] == "8x4").size(), 13)
	assert_eq(g.filter(func(d): return d["size"] == "4x4").size(), 4)


func test_every_size_is_covered_without_overlaps() -> void:
	var cases := []
	for w in range(2, 21):
		for d in range(2, 16):
			cases.append(["metric", w, d])
	for w in range(2, 17):
		for d in range(2, 13):
			cases.append(["imperial", w, d])
	var bad := 0
	for c in cases:
		var deck_set: String = c[0]
		var g := StageDecks.grid(deck_set)
		var across: int = c[1]
		var rows: int = c[2]
		var width := across * g
		var depth := rows * g
		var name := "%s %d x %d steps" % c
		var laid := StageLayout.grid(width, depth, deck_set)
		var x0 := PackedFloat64Array()
		var z0 := PackedFloat64Array()
		var x1 := PackedFloat64Array()
		var z1 := PackedFloat64Array()
		var area := 0.0
		var outside := 0
		var misplaced := 0
		for d in laid:
			var r := _rect(d, g)
			x0.append(r[0])
			z0.append(r[1])
			x1.append(r[2])
			z1.append(r[3])
			area += (r[2] - r[0]) * (r[3] - r[1])
			if r[0] < -width * 0.5 - 1e-9 or r[2] > width * 0.5 + 1e-9 or r[1] < -depth * 0.5 - 1e-9 or r[3] > depth * 0.5 + 1e-9:
				outside += 1
			if d["size"] == StageDecks.square(deck_set):
				# Rows count from the front (-Z); cells from the left (-X).
				var row := roundi((float(d["z"]) + depth * 0.5) / g - 0.5)
				var cell := roundi((float(d["x"]) + width * 0.5) / g - 0.5)
				var right := cell == across - 1 and (across % 2 == 1) == (row % 2 == 0)
				var left := cell == 0 and row % 2 == 1
				if not (left or right):
					misplaced += 1
			elif d["size"] != StageDecks.full(deck_set):
				misplaced += 1
		var overlap := 0.0
		for i in laid.size():
			for j in range(i + 1, laid.size()):
				var ox := minf(x1[i], x1[j]) - maxf(x0[i], x0[j])
				var oz := minf(z1[i], z1[j]) - maxf(z0[i], z0[j])
				if ox > 0.0 and oz > 0.0:
					overlap += ox * oz
		if absf(area - width * depth) > 1e-6 or overlap > 1e-9 or outside > 0 or misplaced > 0:
			bad += 1
			if bad <= 5:
				fail("%s: area %s of %s, overlap %s, %d outside, %d squares or sizes where the rule has none" % [name, area, width * depth, overlap, outside, misplaced])
	assert_eq(bad, 0, "every size tiles")


func test_joins_are_staggered() -> void:
	for across in [8, 7]:
		var laid := StageLayout.grid(float(across), 6.0, "metric")
		var joins := {}
		for d in laid:
			var r := _rect(d, 1.0)
			var row := roundi(r[1] + 3.0)
			if r[2] < across * 0.5 - 1e-9:
				(joins.get_or_add(row, []) as Array).append(r[2])
		assert_eq(joins.size(), 6, "W %d: every row has joins" % across)
		for row in range(0, 5):
			for x in joins[row]:
				for y in joins[row + 1]:
					if absf(x - y) < 1e-6:
						fail("W %d: rows %d and %d both join at x %s" % [across, row, row + 1, x])


func test_first_visit_lays_the_stage() -> void:
	var s := _metric_stage()
	assert_eq(_decks(s).size(), 27)
	for it in _decks(s):
		assert_eq([it["params"]["height"], it["params"]["top"], it["params"]["base"]], [0.6, "black", 0.0])
	assert_eq(_sizes(_decks(s)).count("2x1"), 21)
	var c := _centre(_decks(s), 1.0)
	assert_near(c[0], 0.0, 1e-9, "centred on the origin")
	assert_near(c[1], 0.0, 1e-9)
	var ids := {}
	for it in s.doc["items"]:
		ids[it["id"]] = true
	assert_eq(ids.size(), s.doc["items"].size(), "every id is unique")


func test_a_slider_change_is_one_undo_step_and_keeps_ids() -> void:
	var s := _metric_stage()
	var before := _ids(_decks(s))
	var steps := s._undo.size()
	s.set_setting("environment.stage.width", 10.0)
	assert_eq(s._undo.size(), steps + 1, "one undo step")
	var after := _decks(s)
	assert_eq(after.size(), 33)
	assert_eq(_sizes(after).count("2x1"), 27)
	assert_eq(_sizes(after).count("1x1"), 6)
	assert_eq(_ids(after).slice(0, 27), before, "the first 27 ids reused in order")
	assert_true(s.undo())
	assert_eq(_decks(s).size(), 27)
	assert_eq(s.doc["environment"]["stage"]["width"], 8.0)
	assert_eq(_ids(_decks(s)), before)


func test_sizes_snap_to_the_grid() -> void:
	var s := _metric_stage()
	s.set_setting("environment.stage.width", 7.4)
	assert_eq(s.doc["environment"]["stage"]["width"], 7.0)
	s.set_setting("environment.stage.depth", 5.6)
	assert_eq(s.doc["environment"]["stage"]["depth"], 6.0)
	s.set_setting("environment.riser.width", 2.4)
	assert_eq(s.doc["environment"]["riser"]["width"], 2.0)
	s.set_setting("environment.riser.depth", 3.6)
	assert_eq(s.doc["environment"]["riser"]["depth"], 4.0)
	var ft := KitStore.new()
	ft.set_setting("environment.mode", "stage")
	ft.set_setting("environment.stage.width", 7.0)
	assert_near(ft.doc["environment"]["stage"]["width"], 7.3152, 1e-9, "24 ft")
	ft.set_setting("environment.riser.width", 2.4)
	assert_near(ft.doc["environment"]["riser"]["width"], 2.4384, 1e-9, "8 ft")
	# The metric limits hold the imperial ones: 8-64 ft, 8-48 ft, risers 4-12 ft.
	ft.set_setting("environment.stage.width", 20.0)
	assert_near(ft.doc["environment"]["stage"]["width"], 19.5072, 1e-9, "64 ft")
	ft.set_setting("environment.stage.width", 2.0)
	assert_near(ft.doc["environment"]["stage"]["width"], 2.4384, 1e-9, "8 ft")
	ft.set_setting("environment.stage.depth", 15.0)
	assert_near(ft.doc["environment"]["stage"]["depth"], 14.6304, 1e-9, "48 ft")
	ft.set_setting("environment.riser.depth", 4.0)
	assert_near(ft.doc["environment"]["riser"]["depth"], 3.6576, 1e-9, "12 ft")
	ft.set_setting("environment.riser.depth", 1.0)
	assert_near(ft.doc["environment"]["riser"]["depth"], 1.2192, 1e-9, "4 ft")
	var walled := _metric_stage()
	walled.set_setting("environment.room.enabled", true)
	walled.set_setting("environment.stage.stairs", false)  # the hall round the decks alone
	walled.set_setting("environment.room.width", 9.5)
	walled.set_setting("environment.stage.width", 20.0)
	assert_eq(walled.doc["environment"]["stage"]["width"], 9.0, "the whole steps inside the hall")
	assert_eq(walled.doc["environment"]["room"]["width"], 9.5)
	assert_eq(_decks(walled).size(), 30, "and laid out at that size: 4 full and a square in each of 6 rows")


func test_riser_is_built_from_decks_on_a_stage() -> void:
	var s := _metric_stage()
	s.set_setting("environment.riser.enabled", true)
	s.set_setting("environment.riser.width", 2.0)
	s.set_setting("environment.riser.depth", 2.0)
	s.set_setting("environment.riser.z", 1.0)
	s.set_setting("environment.riser.height", 0.4)
	var riser := _decks(s, "riser")
	assert_eq(_sizes(riser), ["1x1", "1x1", "2x1"])
	for it in riser:
		assert_eq([it["params"]["height"], it["params"]["base"], it["params"]["top"]], [1.0, 0.6, "carpet"])
	var area := 0.0
	for d in _as_grid(riser):
		var r := _rect(d, 1.0)
		area += (r[2] - r[0]) * (r[3] - r[1])
		assert_true(r[0] >= -1.0 - 1e-9 and r[2] <= 1.0 + 1e-9 and r[1] >= 0.0 - 1e-9 and r[3] <= 2.0 + 1e-9, "inside the riser: %s" % [r])
	assert_near(area, 4.0, 1e-9, "covering it")
	assert_eq(_decks(s).size(), 27, "the stage's decks stay")
	s.set_setting("environment.riser.enabled", false)
	assert_eq(_decks(s, "riser").size(), 0, "a riser turned off takes its decks")


## The highest riser on the highest stage: a riser deck's height is its top
## above the ground, so nothing clamps it and a kit on the riser never floats.
func test_the_highest_riser_on_the_highest_stage() -> void:
	var s := _metric_stage()
	s.set_setting("environment.stage.height", 2.0)
	s.set_setting("environment.riser.enabled", true)
	s.set_setting("environment.riser.height", 0.8)
	var env: Dictionary = s.doc["environment"]
	assert_eq([env["stage"]["height"], env["riser"]["height"]], [2.0, 0.8])
	var stage := _decks(s)
	assert_eq(stage.size(), 27)
	for it in stage:
		assert_eq([it["params"]["height"], it["params"]["base"]], [2.0, 0.0], "a stage deck")
	var riser := _decks(s, "riser")
	assert_eq(riser.size(), 6, "the 8 ft riser rounded up to 3 x 3 m for the metric set")
	for it in riser:
		assert_eq([it["params"]["height"], it["params"]["base"]], [2.8, 2.0], "a riser deck")
		var p: Dictionary = it["placement"]
		assert_near(KitWorld.surface_height(env, p["x"], p["z"]), 2.8, 1e-9, "pieces on the riser stand on its decks")
	var t := PartRegistry.get_type("stage_deck")
	assert_eq([t.param("height").min_value, t.param("height").max_value], [0.2, 2.8], "a deck reaches the highest riser's top")


## The stage goes up to 2 m (the riser stays 0.1-0.8 m), and its decks with it.
func test_stage_height_goes_to_2_m() -> void:
	var s := _metric_stage()
	s.set_setting("environment.stage.height", 2.0)
	assert_eq(s.doc["environment"]["stage"]["height"], 2.0)
	s.set_setting("environment.stage.height", 1.5)
	s.set_setting("environment.stage.height", 2.5)
	assert_eq(s.doc["environment"]["stage"]["height"], 2.0, "2.5 m clamps to 2 m")
	assert_true(_decks(s).all(func(it: Dictionary) -> bool: return it["params"]["height"] == 2.0), "and the decks follow")
	s.set_setting("environment.riser.height", 1.0)
	assert_eq(s.doc["environment"]["riser"]["height"], 0.8, "the riser stays at 0.8 m at most")


func test_riser_in_the_practice_room_stays_a_box() -> void:
	var s := KitStore.new()
	s.set_setting("environment.deck_set", "metric")
	s.set_setting("environment.riser.enabled", true)
	assert_eq(s.doc["items"].filter(func(it): return it["type"] == "stage_deck").size(), 0)
	s.set_setting("environment.mode", "stage")
	assert_eq(_decks(s, "riser").size(), 6, "on the stage it is decks (3 x 3 m: the 8 ft riser rounded up)")
	s.set_setting("environment.mode", "floor")
	assert_eq(s.doc["items"].filter(func(it): return it["type"] == "stage_deck").size(), 0, "and back on the floor a box again")
	var sv := StageView.new()
	sv.apply(s.doc["environment"])
	assert_near(sv.riser_top(), 0.4, 1e-6, "the box is drawn")
	sv.free()


func test_a_stage_draws_no_box_for_the_decks_or_the_riser() -> void:
	var s := _metric_stage()
	s.set_setting("environment.riser.enabled", true)
	var sv := StageView.new()
	sv.apply(s.doc["environment"])
	assert_eq(sv.riser_top(), -1.0, "no riser box on a stage")
	assert_eq(sv.get_node("Stage").get_child_count(), 0, "no box for the stage or the riser")
	# The front edge's marker, as today's: centred 2 mm over the top, 2 cm in.
	var edge := sv.get_node("StageFrontEdge") as MeshInstance3D
	var box := edge.transform * edge.get_aabb()
	assert_near(box.get_center().y, 0.6 + 0.002, 1e-6, "on the stage's front edge")
	assert_near(box.get_center().z, -3.0 + 0.02, 1e-6)
	assert_near(box.size.x, 8.0, 1e-6, "all along it")
	assert_eq(sv.spots().filter(func(l: SpotLight3D) -> bool: return l.visible).size(), 3, "the three spotlights stay")
	sv.free()


func test_deck_set_change_lays_again_and_units_never_do() -> void:
	var s := _metric_stage()
	var steps := s._undo.size()
	s.set_setting("environment.deck_set", "imperial")
	assert_eq(s._undo.size(), steps + 1, "one undo step")
	assert_near(s.doc["environment"]["stage"]["width"], 8.5344, 1e-9, "28 ft")
	assert_near(s.doc["environment"]["stage"]["depth"], 6.096, 1e-9, "20 ft")
	var sizes := _sizes(_decks(s))
	assert_eq(sizes.size(), 20, "7 x 5 steps")
	assert_eq(sizes.count("8x4") + sizes.count("4x4"), 20, "every deck imperial")
	assert_eq(sizes.count("4x4"), 5)
	var items: Array = s.doc["items"].duplicate(true)
	s.set_setting("units", "cm")
	assert_eq(s.doc["units"], "cm")
	assert_eq(s.doc["environment"]["deck_set"], "imperial", "units never change the deck set")
	assert_eq(s.doc["items"], items, "nor the decks")
	assert_true(s.undo())
	assert_true(s.undo())
	assert_eq(s.doc["environment"]["stage"]["width"], 8.0, "undo brings the metric stage back")
	assert_eq(_sizes(_decks(s)).count("2x1"), 21)


## Until the kit first has a stage, its deck set follows its units, in the
## same undo step: a new kit in cm gets the metric set, so its first stage is
## 8 × 6 m of 2 × 1 m decks, and inches bring the imperial set back. Once a
## stage has been laid, in the kit or kept for a setting it isn't in, units
## only change how sizes are shown. A riser on the Floor is no stage.
func test_deck_set_follows_the_units_until_the_kit_has_a_stage() -> void:
	var s := KitStore.new()
	assert_eq(s.doc["environment"]["deck_set"], "imperial", "setup: a new kit in inches")
	var steps := s._undo.size()
	s.set_setting("units", "cm")
	assert_eq(s.doc["environment"]["deck_set"], "metric", "cm: the metric set")
	assert_eq(s._undo.size(), steps + 1, "one undo step")
	assert_true(s.undo())
	assert_eq([s.doc["units"], s.doc["environment"]["deck_set"]], ["in", "imperial"], "undone together")
	assert_true(s.redo())
	s.set_setting("units", "in")
	assert_eq(s.doc["environment"]["deck_set"], "imperial", "inches: the imperial set again")
	s.set_setting("units", "cm")
	s.set_setting("environment.mode", "stage")
	var stage: Dictionary = s.doc["environment"]["stage"]
	assert_eq([stage["width"], stage["depth"]], [8.0, 6.0], "the metric first stage")
	var sizes := _sizes(_decks(s))
	assert_eq(sizes.size(), 27, "8 x 6 m of metric decks")
	assert_eq(sizes.count("2x1") + sizes.count("1x1"), 27, "every deck 2 x 1 m or 1 x 1 m")
	s.set_setting("units", "in")
	assert_eq(s.doc["environment"]["deck_set"], "metric", "a stage laid: units only change how sizes show")
	s.set_setting("environment.mode", "floor")
	s.set_setting("units", "cm")
	s.set_setting("units", "in")
	assert_eq(s.doc["environment"]["deck_set"], "metric", "the Stage setting's stage, kept while on the Floor, counts")
	var floor := KitStore.new()
	floor.set_setting("environment.riser.enabled", true)
	floor.set_setting("units", "cm")
	assert_eq(floor.doc["environment"]["deck_set"], "metric", "a riser on the Floor is no stage")
	assert_eq(floor.doc["environment"]["riser"]["width"], 3.0, "the 8 ft riser rounds up to the metric grid")


## The kit's stage "level" warnings (StageChecks.check) by "kind:ids".
func _level_keys(doc: Dictionary) -> Array:
	return StageChecks.check(doc, KitWorld.compute(doc)).filter(func(w: Dictionary) -> bool:
		return w["kind"] == "level").map(func(w: Dictionary) -> String: return "%s:%s" % [w["kind"], ",".join(w["ids"])])


## A deck set change rounds the riser's and the stage's width and depth up
## to the new grid, never down, so the kit stays on them: the 8 × 8 ft
## riser becomes 3 × 3 m, not 2 × 2 m, and a 24 × 20 ft stage 8 × 7 m, which
## back in imperial is 28 × 24 ft. Within their limits (a 4 m riser goes to
## 12 ft, the most whole steps inside 4 m) and, with the walls on, the
## hall's fit (in the 12 m hall with stairs a 10 m stage goes to 32 ft, not
## 36 ft). No starter kit on the riser gets
## a level warning it didn't have on the imperial one.
func test_deck_set_change_rounds_the_sizes_up() -> void:
	var s := KitStore.new()
	s.set_setting("environment.mode", "stage")
	s.set_setting("environment.riser.enabled", true)
	var env: Dictionary = s.doc["environment"]
	assert_near(env["riser"]["width"], 2.4384, 1e-9, "setup: the 8 ft riser")
	assert_near(env["stage"]["width"], 7.3152, 1e-9, "setup: the 24 x 20 ft stage")
	s.set_setting("environment.deck_set", "metric")
	env = s.doc["environment"]
	assert_eq([env["riser"]["width"], env["riser"]["depth"]], [3.0, 3.0], "the riser rounds up to 3 x 3 m")
	assert_eq([env["stage"]["width"], env["stage"]["depth"]], [8.0, 7.0], "the stage rounds up to 8 x 7 m")
	assert_eq(_decks(s, "riser").size(), 6, "the riser laid out 3 x 3 m: a full deck and a square in each of its 3 rows")
	s.set_setting("environment.riser.width", 4.0)
	s.set_setting("environment.deck_set", "imperial")
	env = s.doc["environment"]
	assert_near(env["riser"]["width"], 3.6576, 1e-9, "4 m goes to 12 ft, within the riser's limit")
	assert_near(env["riser"]["depth"], 3.6576, 1e-9, "3 m goes up to 12 ft")
	assert_near(env["stage"]["width"], 8.5344, 1e-9, "8 m goes up to 28 ft")
	assert_near(env["stage"]["depth"], 7.3152, 1e-9, "7 m goes up to 24 ft")
	var hall := _metric_stage()
	hall.set_setting("environment.room.enabled", true)
	hall.set_setting("environment.stage.width", 10.0)
	assert_eq(hall.doc["environment"]["stage"]["width"], 10.0, "setup: the widest stage with stairs in the 12 m hall")
	var room_width: float = hall.doc["environment"]["room"]["width"]
	hall.set_setting("environment.deck_set", "imperial")
	assert_near(hall.doc["environment"]["stage"]["width"], 9.7536, 1e-9, "32 ft: 36 ft would not fit the hall")
	assert_eq(hall.doc["environment"]["room"]["width"], room_width, "the hall stays as it was")
	for kit in StarterKits.names():
		var k := KitStore.new(StarterKits.build(kit))
		k.set_setting("environment.mode", "stage")
		k.set_setting("environment.riser.enabled", true)
		var imperial := _level_keys(k.doc)
		k.set_setting("environment.deck_set", "metric")
		var new := _level_keys(k.doc).filter(func(key: String) -> bool: return not imperial.has(key))
		assert_eq(new, [], "%s: on the metric riser (%s m) as on the imperial one" % [kit, k.doc["environment"]["riser"]["width"]])


func test_mirror_flips_the_riser_decks() -> void:
	var s := _metric_stage()
	s.set_setting("environment.riser.enabled", true)
	s.set_setting("environment.riser.x", 1.0)
	assert_near(_centre(_decks(s, "riser"), 1.0)[0], 1.0, 1e-9)
	s.mirror_kit()
	assert_eq(s.doc["environment"]["riser"]["x"], -1.0)
	assert_near(_centre(_decks(s, "riser"), 1.0)[0], -1.0, 1e-9, "the riser decks follow it")
	assert_eq(_decks(s).size(), 27)
	assert_near(_centre(_decks(s), 1.0)[0], 0.0, 1e-9, "the stage stays where it is")


func test_a_file_lays_its_stage_again() -> void:
	var s := _metric_stage()
	s.set_setting("environment.riser.enabled", true)
	var ids := _ids(_decks(s)) + _ids(_decks(s, "riser"))
	var parsed: Dictionary = KitFile.parse(KitFile.serialize(s.doc))["doc"]
	var back := KitStore.new(parsed)
	assert_eq(_ids(_decks(back)) + _ids(_decks(back, "riser")), ids, "the decks keep their ids")
	assert_eq(back.doc["items"], s.doc["items"])
	var raw: Dictionary = JSON.parse_string(KitFile.serialize(s.doc))
	raw["items"] = []
	raw["environment"]["stage"]["width"] = 10.0
	var bare := KitStore.new(KitFile.parse(JSON.stringify(raw))["doc"])
	assert_eq(_decks(bare).size(), 33, "a stage file without its decks gets them")
	assert_eq(_decks(bare, "riser").size(), 6, "the 3 x 3 m riser's")


## Built for you never lays its stairs through its ramp. On a 2 m wide
## metric stage at most 3 m deep with PA wings and the ramp, the left wing
## sends the stairs to the back edge, where the ramp leaves no room for
## their width; the right wing is as much in their way on the other side;
## so they go on the front edge, W / 4 left of centre, facing in. On a 3 m
## wide stage the back edge holds them clear of the ramp, where they were.
func test_the_stairs_keep_clear_of_the_ramp() -> void:
	var run := StageStairs.run(0.6)
	for size: Array in [[2.0, 2.0], [2.0, 3.0], [3.0, 3.0]]:
		var s := _metric_stage()
		s.set_setting("environment.stage.width", size[0])
		s.set_setting("environment.stage.depth", size[1])
		s.set_setting("environment.stage.wings", true)
		s.set_setting("environment.stage.ramp", true)
		var what := "%s × %s m" % size
		var stairs: Array = s.doc["items"].filter(func(it: Dictionary) -> bool: return it["type"] == "stage_stairs")
		var ramp: Array = s.doc["items"].filter(func(it: Dictionary) -> bool: return it["type"] == "loading_ramp")
		assert_eq([stairs.size(), ramp.size()], [1, 1], what + ": setup: stairs and a ramp")
		if stairs.size() != 1 or ramp.size() != 1:
			continue
		assert_false(StageRules.steps_through(stairs[0], ramp[0]), what + ": the stairs' and the ramp's shapes don't overlap")
		var r: Rect2 = (StageSurface.SOURCES["stage_stairs"]["rect"] as Callable).call(stairs[0])
		for it: Dictionary in s.doc["items"]:
			if it["id"] != stairs[0]["id"] and StageRules.STRUCTURE.has(it["type"]):
				var o: Rect2 = (StageSurface.SOURCES[it["type"]]["rect"] as Callable).call(it)
				var across := minf(r.end.x, o.end.x) - maxf(r.position.x, o.position.x)
				var deep := minf(r.end.y, o.end.y) - maxf(r.position.y, o.position.y)
				assert_false(across > 1e-6 and deep > 1e-6, "%s: the stairs clear of the %s at %s" % [what, it["type"], it["placement"]])
		var p: Dictionary = stairs[0]["placement"]
		var want := [-0.75, 1.5 + run * 0.5, 180.0] if size[0] == 3.0 else [-0.5, -float(size[1]) * 0.5 - run * 0.5, 0.0]
		for i in 3:
			assert_near(float([p["x"], p["z"], p["rot_y"]][i]), float(want[i]), 1e-6, "%s: the stairs at %s, want %s" % [what, [p["x"], p["z"], p["rot_y"]], want])


## Built for you lays its stairs where they are clear of the kit: with a
## floor tom on the ground where they would go against the left edge, they
## go to the back edge, the next of their spots. With every spot taken they
## stay against the left edge, the slider still works, and the overlap
## warning says so.
func test_built_stairs_go_where_the_kit_leaves_room() -> void:
	var s := KitStore.new()
	s.set_setting("environment.deck_set", "metric")
	# The spots of an 8 × 6 m stage's stairs (0.56 m of run to 0.6 m high).
	var spots := [Vector2(-4.28, 1.5), Vector2(-2.0, 3.28), Vector2(4.28, 1.5), Vector2(-2.0, -3.28)]
	var toms: Array = []
	for at: Vector2 in spots.slice(0, 1):
		toms.append(s.add_item("floor_tom", KitDoc.floor_placement(at.x, at.y)))
	s.set_setting("environment.mode", "stage")
	var stairs: Array = s.doc["items"].filter(func(it: Dictionary) -> bool: return it["type"] == "stage_stairs")
	assert_eq(stairs.size(), 1, "setup: the stairs")
	var p: Dictionary = stairs[0]["placement"]
	assert_vec_near(Vector3(p["x"], p["z"], p["rot_y"]), Vector3(-2.0, 3.28, 180.0), 1e-6, "on the back edge, clear of the floor tom")
	assert_eq(Overlap.check(s.doc, KitWorld.compute(s.doc)), [], "nothing through anything")
	# The floor tom gone, a slider step lays them out against the left edge again.
	s.remove(PackedStringArray(toms))
	s.set_setting("environment.stage.height", 0.6)
	s.set_setting("environment.stage.width", 9.0)
	s.set_setting("environment.stage.width", 8.0)
	p = s.doc["items"].filter(func(it: Dictionary) -> bool: return it["type"] == "stage_stairs")[0]["placement"]
	assert_vec_near(Vector3(p["x"], p["z"], p["rot_y"]), Vector3(-4.28, 1.5, 90.0), 1e-6, "back against the left edge")
	# Every spot taken.
	var f := KitStore.new()
	f.set_setting("environment.deck_set", "metric")
	for at: Vector2 in spots:
		assert_true(f.add_item("floor_tom", KitDoc.floor_placement(at.x, at.y)) != "", "setup: a floor tom at %s" % at)
	f.set_setting("environment.mode", "stage")
	f.set_setting("environment.stage.width", 9.0)
	f.set_setting("environment.stage.width", 8.0)
	assert_eq(f.doc["environment"]["stage"]["width"], 8.0, "the slider still works")
	var st: Dictionary = f.doc["items"].filter(func(it: Dictionary) -> bool: return it["type"] == "stage_stairs")[0]
	p = st["placement"]
	assert_vec_near(Vector3(p["x"], p["z"], p["rot_y"]), Vector3(-4.28, 1.5, 90.0), 1e-6, "against the left edge")
	var warned := Overlap.check(f.doc, KitWorld.compute(f.doc)).filter(func(w: Dictionary) -> bool: return (w["ids"] as PackedStringArray).has(st["id"]))
	assert_eq(warned.size(), 1, "the overlap warning says so: %s" % [warned])
