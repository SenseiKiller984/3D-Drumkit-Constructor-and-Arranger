extends TestCase
## Getting on and off the stage, and PA wings: stairs with as many steps as
## the height needs, a 1:4 loading ramp, a loading dock at truck-bed height
## and PA wings beside the stage, all true to scale. Built for you places
## the stairs, the ramp and the wings from the Kit tab's switches, and
## StageSnap puts each against the nearest deck edge.


## A metric kit on a first visit's 8 × 6 m stage, 0.6 m high.
func _metric() -> KitStore:
	var s := KitStore.new()
	s.set_setting("environment.deck_set", "metric")
	s.set_setting("environment.mode", "stage")
	return s


func _of(s: KitStore, type_id: String) -> Array:
	return s.doc["items"].filter(func(it: Dictionary) -> bool: return it["type"] == type_id)


func _model(type_id: String, p: Dictionary = {}) -> Node3D:
	var t := PartRegistry.get_type(type_id)
	return t.build(t.defaults().merged(p, true))


func _item(type_id: String, p: Dictionary = {}) -> Dictionary:
	var t := PartRegistry.get_type(type_id)
	return {"type": type_id, "params": t.defaults().merged(p, true), "placement": KitDoc.floor_placement(0, 0), "locked": false}


func _y(doc: Dictionary, id: String) -> float:
	return (KitWorld.compute(doc)["xforms"][id] as Transform3D).origin.y


## The parts list as label -> qty.
func _rows(doc: Dictionary) -> Dictionary:
	var out := {}
	for r in PartsList.rows(doc):
		out[r["label"]] = r["qty"]
	return out


## A kit holding one `type_id` piece, in `units`.
func _doc_with(type_id: String, p: Dictionary, units: String = "cm") -> Dictionary:
	var d := KitDoc.new_doc()
	d["units"] = units
	var it := _item(type_id, p)
	it["id"] = "x"
	d["items"].append(it)
	return d


func _place(it: Dictionary) -> Array:
	var p: Dictionary = it["placement"]
	return [p["x"], p["z"], p["rot_y"]]


func _assert_place(got: Array, want: Array, what: String) -> void:
	for i in 3:
		assert_near(float(got[i]), float(want[i]), 1e-6, "%s: %s of %s, want %s" % [what, ["x", "z", "rot_y"][i], got, want])


func test_the_four_pieces_and_their_settings() -> void:
	var want := {
		"stage_stairs": ["Stage stairs", "Steps & ramps", {"width": [1.0, 2.0, 1.0], "height": [0.2, 2.0, 0.6]}],
		"loading_ramp": ["Loading ramp", "Steps & ramps", {"width": [1.0, 2.0, 1.2], "height": [0.2, 2.0, 0.6]}],
		"loading_dock": ["Loading dock", "Decks", {"width": [2.0, 4.0, 2.4], "depth": [1.0, 3.0, 2.0], "height": [0.9, 1.6, 1.2]}],
		"pa_wing": ["PA wing", "Decks", {"width": [1.0, 4.0, 2.0], "depth": [1.0, 4.0, 2.0], "height": [0.2, 2.0, 0.6]}],
	}
	var labels := {"width": "Width", "depth": "Depth", "height": "Height"}
	for id in want:
		var t := PartRegistry.get_type(id)
		assert_true(t != null, id + " is registered")
		if t == null:
			continue
		assert_eq([t.name, t.category, t.subcategory], [want[id][0], "stage", want[id][1]], id)
		assert_true(t.background and t.on_ground and not t.in_footprint and t.is_floor(), id + ": a background piece on the ground, out of the footprint")
		var numbers: Dictionary = want[id][2]
		for key in numbers:
			var d := t.param(key)
			assert_eq([d.min_value, d.max_value, d.default_value, d.unit, d.label], numbers[key] + ["m", labels[key]], "%s.%s" % [id, key])
	var stairs := PartRegistry.get_type("stage_stairs")
	assert_eq([stairs.param("handrails").kind, stairs.param("handrails").default_value, stairs.param("handrails").label], ["bool", true, "Handrails"])
	var wing := PartRegistry.get_type("pa_wing")
	assert_eq(wing.param("top").options, StageCommon.TOPS)
	assert_eq(wing.param("top").label, "Top")
	assert_eq(PartRegistry.get_type("loading_dock").params.size(), 3, "the dock is width, depth and height")
	assert_eq(PartRegistry.get_type("loading_ramp").params.size(), 2, "the ramp is width and height")
	# From the catalog, the way the stage is built: the dock at truck-bed height.
	var s := _metric()
	s.set_setting("environment.stage.height", 1.0)
	s.set_setting("environment.stage.top", "carpet")
	assert_eq(wing.defaults_in(s.doc), {"width": 2.0, "depth": 2.0, "height": 1.0, "top": "carpet"})
	assert_eq(stairs.defaults_in(s.doc), {"width": 1.0, "height": 1.0, "handrails": true})
	assert_eq(PartRegistry.get_type("loading_ramp").defaults_in(s.doc)["height"], 1.0)
	assert_eq(PartRegistry.get_type("loading_dock").defaults_in(s.doc)["height"], 1.2)


func test_stairs_rise_at_most_20_cm() -> void:
	for h in [0.2, 0.4, 0.6, 1.0, 1.5, 2.0]:
		var n := StageStairs.treads(h)
		assert_true(h / (n + 1) <= 0.2 + 1e-9, "rise at %s" % h)
		assert_near(StageStairs.run(h), n * 0.28, 1e-9, "run at %s" % h)
	assert_eq(StageStairs.treads(0.6), 2)
	assert_eq(StageStairs.treads(0.2), 1)
	assert_eq(StageStairs.treads(1.0), 4)
	assert_eq(StageStairs.treads(2.0), 9)
	# A height worked out in floats (0.2 + 0.4) is still two treads.
	assert_eq(StageStairs.treads(0.2 + 0.4), 2)


func test_ramp_is_one_in_four() -> void:
	assert_near(LoadingRamp.run(0.6), 2.4, 1e-9)
	assert_near(LoadingRamp.run(2.0), 8.0, 1e-9)


func test_built_stage_has_stairs_at_stage_left() -> void:
	var s := _metric()
	var stairs := _of(s, "stage_stairs")
	assert_eq(stairs.size(), 1, "one flight of stairs")
	if stairs.is_empty():
		return
	assert_eq(stairs[0].get("built", ""), "stage", "built for you")
	_assert_place(_place(stairs[0]), [-4.0 - 0.28, 1.5, 90.0], "against the left edge, a quarter of the way back, facing in")
	assert_near(stairs[0]["params"]["height"], 0.6, 1e-9, "up to the stage")
	assert_eq(stairs[0]["params"]["handrails"], true)
	assert_eq(_of(s, "loading_ramp").size() + _of(s, "pa_wing").size() + _of(s, "loading_dock").size(), 0, "no ramp, wings or dock to start")
	s.set_setting("environment.stage.height", 1.0)
	stairs = _of(s, "stage_stairs")
	_assert_place(_place(stairs[0]), [-4.0 - 0.56, 1.5, 90.0], "four treads up to a 1 m stage")
	assert_near(stairs[0]["params"]["height"], 1.0, 1e-9)


func test_switches_place_and_remove_in_one_step() -> void:
	var s := _metric()
	var stairs_id: String = _of(s, "stage_stairs")[0]["id"]
	var before := s.doc.duplicate(true)
	s.set_setting("environment.stage.ramp", true)
	var ramp := _of(s, "loading_ramp")
	assert_eq(ramp.size(), 1, "the ramp is on")
	_assert_place(_place(ramp[0]), [2.0, 3.0 + 1.2, 180.0], "on the back edge, right of centre")
	assert_eq(ramp[0].get("built", ""), "stage")
	assert_near(ramp[0]["params"]["height"], 0.6, 1e-9)
	assert_eq(_of(s, "stage_stairs")[0]["id"], stairs_id, "the stairs keep their id")
	assert_true(s.undo(), "one step")
	assert_eq(s.doc, before, "undone in one step")
	assert_true(s.redo())
	var with_ramp := s.doc.duplicate(true)
	s.set_setting("environment.stage.wings", true)
	var wings := _of(s, "pa_wing")
	assert_eq(wings.size(), 2, "two wings")
	var at := wings.map(func(it: Dictionary) -> Array: return [it["placement"]["x"], it["placement"]["z"]])
	assert_true(at.has([5.0, -2.0]) and at.has([-5.0, -2.0]), "beside the side edges, flush with the front: %s" % [at])
	for w in wings:
		assert_eq(w.get("built", ""), "stage")
		assert_eq([w["params"]["width"], w["params"]["depth"], w["params"]["height"], w["params"]["top"]], [2.0, 2.0, 0.6, "black"], "2 × 2 m at stage height with the stage's top")
	_assert_place(_place(_of(s, "stage_stairs")[0]), [-4.28, 1.5, 90.0], "the stairs clear the left wing on a 6 m deep stage")
	assert_eq(_of(s, "loading_ramp")[0]["id"], ramp[0]["id"], "the ramp keeps its id")
	assert_true(s.undo())
	assert_eq(s.doc, with_ramp, "the wings undone in one step")
	assert_true(s.redo())
	s.set_setting("environment.stage.top", "carpet")
	assert_true(_of(s, "pa_wing").all(func(it: Dictionary) -> bool: return it["params"]["top"] == "carpet"), "the wings take the stage's top")
	s.set_setting("environment.stage.wings", false)
	assert_eq(_of(s, "pa_wing").size(), 0, "wings off")
	s.set_setting("environment.stage.ramp", false)
	assert_eq(_of(s, "loading_ramp").size(), 0, "ramp off")
	var with_stairs := s.doc.duplicate(true)
	s.set_setting("environment.stage.stairs", false)
	assert_eq(_of(s, "stage_stairs").size(), 0, "stairs off")
	assert_eq(s.doc["items"].filter(func(it: Dictionary) -> bool: return it.get("built", "") == "stage").size(), 27, "the decks stay")
	assert_true(s.undo())
	assert_eq(s.doc, with_stairs, "the stairs back in one step")


func test_stairs_go_to_the_back_beside_wings_on_a_shallow_stage() -> void:
	var s := _metric()
	s.set_setting("environment.stage.depth", 3.0)
	_assert_place(_place(_of(s, "stage_stairs")[0]), [-4.28, 0.75, 90.0], "setup: on the left edge with no wings")
	s.set_setting("environment.stage.wings", true)
	var stairs := _of(s, "stage_stairs")
	assert_eq(stairs.size(), 1)
	_assert_place(_place(stairs[0]), [-2.0, 1.5 + StageStairs.run(0.6) * 0.5, 180.0], "on the back edge, left of centre")
	var wings := _of(s, "pa_wing").map(func(it: Dictionary) -> Array: return [it["placement"]["x"], it["placement"]["z"]])
	assert_true(wings.has([-5.0, -0.5]) and wings.has([5.0, -0.5]), "the wings flush with the 3 m stage's front: %s" % [wings])


func test_stairs_snap_to_the_nearest_deck_edge() -> void:
	var s := _metric()
	var r := StageSnap.snap(s.doc, _item("stage_stairs", {"height": 1.0}), -4.4, 0.3, 0.0)
	assert_eq(r.keys(), ["x", "z", "rot_y", "params"])
	_assert_place([r["x"], r["z"], r["rot_y"]], [-4.0 - StageStairs.run(0.6) * 0.5, 0.3, 90.0], "flush with the left edge, facing in")
	assert_near(r["params"]["height"], 0.6, 1e-9, "up to the deck's top")
	assert_eq(r["params"]["width"], 1.0, "the rest as it was")
	# From inside the edge too, and on each side, facing in.
	r = StageSnap.snap(s.doc, _item("stage_stairs"), 3.7, -1.0, 0.0)
	_assert_place([r["x"], r["z"], r["rot_y"]], [4.28, -1.0, -90.0], "the right edge")
	r = StageSnap.snap(s.doc, _item("stage_stairs"), 1.0, -3.2, 45.0)
	_assert_place([r["x"], r["z"], r["rot_y"]], [1.0, -3.28, 0.0], "the front edge")
	# A join between two decks is no edge: in the middle the stairs stay put.
	r = StageSnap.snap(s.doc, _item("stage_stairs"), 0.3, 0.1, 30.0)
	_assert_place([r["x"], r["z"], r["rot_y"]], [0.3, 0.1, 30.0], "no edge in the middle")
	# Too far from an edge, as given.
	r = StageSnap.snap(s.doc, _item("stage_stairs"), -6.0, 0.3, 30.0)
	_assert_place([r["x"], r["z"], r["rot_y"]], [-6.0, 0.3, 30.0], "out of reach")
	assert_near(r["params"]["height"], 0.6, 1e-9)
	# An imperial stage's edge: 24 ft wide is 3.6576 m each side (a deck's
	# size is single precision: within a micrometre).
	var imperial := KitStore.new()
	imperial.set_setting("environment.deck_set", "imperial")
	imperial.set_setting("environment.mode", "stage")
	r = StageSnap.snap(imperial.doc, _item("stage_stairs"), -3.9, 0.3, 0.0)
	assert_near(r["x"], -3.6576 - 0.28, 1e-6, "flush with the imperial edge")


func test_ramp_dock_and_wings_snap_to_an_edge() -> void:
	var s := _metric()
	var r := StageSnap.snap(s.doc, _item("loading_ramp", {"height": 0.3}), 1.0, 4.0, 0.0)
	_assert_place([r["x"], r["z"], r["rot_y"]], [1.0, 3.0 + 1.2, 180.0], "the ramp on the back edge, its run from the deck's height")
	assert_near(r["params"]["height"], 0.6, 1e-9)
	r = StageSnap.snap(s.doc, _item("loading_dock"), -1.0, 4.2, 0.0)
	_assert_place([r["x"], r["z"], r["rot_y"]], [-1.0, 3.0 + 1.0, 180.0], "the dock on the back edge, its plate away from the stage")
	assert_near(r["params"]["height"], 1.2, 1e-9, "the dock keeps its truck-bed height")
	r = StageSnap.snap(s.doc, _item("pa_wing", {"width": 3.0}), 5.8, -1.5, 0.0)
	_assert_place([r["x"], r["z"], r["rot_y"]], [4.0 + 1.5, -1.5, 0.0], "the wing's side flush with the right edge")
	r = StageSnap.snap(s.doc, _item("pa_wing", {"width": 3.0}), -5.0, -1.5, 80.0)
	_assert_place([r["x"], r["z"], r["rot_y"]], [-4.0 - 1.0, -1.5, 90.0], "turned, its long side along X: square to the left edge")
	# A wing already there is no edge for itself.
	s.set_setting("environment.stage.wings", true)
	var wing: Dictionary = _of(s, "pa_wing").filter(func(it: Dictionary) -> bool: return it["placement"]["x"] > 0.0)[0]
	r = StageSnap.snap(s.doc, wing, 5.3, -2.0, 0.0)
	_assert_place([r["x"], r["z"], r["rot_y"]], [5.0, -2.0, 0.0], "dragged along, it stays flush")
	# Stairs go against a wing's free edge.
	r = StageSnap.snap(s.doc, _item("stage_stairs"), 6.5, -2.0, 0.0)
	_assert_place([r["x"], r["z"], r["rot_y"]], [6.28, -2.0, -90.0], "the stairs up to the wing")
	# Anything else is as given.
	var stand := _item("snare_stand")
	r = StageSnap.snap(s.doc, stand, -4.1, 0.3, 10.0)
	_assert_place([r["x"], r["z"], r["rot_y"]], [-4.1, 0.3, 10.0], "a snare stand")
	assert_eq(r["params"], stand["params"])
	# No stage, no edges.
	var floor_doc := KitDoc.new_doc()
	StageRules.sync(floor_doc)
	r = StageSnap.snap(floor_doc, _item("stage_stairs"), -4.4, 0.3, 0.0)
	_assert_place([r["x"], r["z"], r["rot_y"]], [-4.4, 0.3, 0.0], "on the Floor")


func test_wings_and_dock_are_stood_on_but_stairs_are_not() -> void:
	var s := _metric()
	s.set_setting("environment.stage.wings", true)
	s.set_setting("environment.stage.ramp", true)
	var env: Dictionary = s.doc["environment"]
	assert_eq(env["surface"], StageSurface.tops(s.doc), "setup: in step")
	var names := {}
	for top: Dictionary in env["surface"]:
		names[[top["name"], top["stand"]]] = true
	for want in [["the stage", true], ["the PA wing", true], ["the stairs", false], ["the ramp", false]]:
		assert_true(names.has(want), "a top %s" % [want])
	assert_eq(StageSurface.top_at(env, 5.0, -2.0).get("name"), "the PA wing")
	var stairs: Dictionary = _of(s, "stage_stairs")[0]
	assert_eq(KitWorld.surface_height(env, stairs["placement"]["x"], stairs["placement"]["z"]), 0.0, "nothing stands on the stairs")
	assert_eq(KitWorld.surface_height(env, 2.0, 4.2), 0.0, "nor on the ramp")
	var outline := StageSurface.outline(env)
	assert_near(outline.end.z, 3.0 + 2.4, 1e-6, "the outline reaches the ramp's foot")
	assert_near(outline.position.x, -6.0, 1e-6, "and round the wings")
	# A wing and a dock of their own heights.
	var wing := s.add_item("pa_wing", KitDoc.floor_placement(-3.0, 6.5), {"height": 1.0})
	var dock := s.add_item("loading_dock", KitDoc.floor_placement(3.0, 7.0))
	assert_true(wing != "" and dock != "", "setup: a wing and a dock")
	var on_wing := s.add_item("snare_stand", KitDoc.floor_placement(-3.0, 6.5))
	var on_dock := s.add_item("snare_stand", KitDoc.floor_placement(3.0, 7.0))
	assert_true(on_wing != "" and on_dock != "", "setup: two snare stands")
	assert_near(_y(s.doc, on_wing), 1.0, 1e-6, "the snare stands on the wing")
	assert_near(_y(s.doc, on_dock), 1.2, 1e-6, "and on the dock")
	assert_eq(StageSurface.top_at(s.doc["environment"], 3.0, 7.0).get("name"), "the loading dock")
	# Nor does it stand in the stairs: they are solid to the kit.
	assert_eq(s.add_item("snare_stand", KitDoc.floor_placement(stairs["placement"]["x"], stairs["placement"]["z"] + 0.3)), "", "no snare stand in the stairs")


func test_access_pieces_are_true_to_scale() -> void:
	for level in [Detail.NORMAL, Detail.HIGH]:
		Detail.set_level(level)
		# Stairs up to 0.6 m: two treads, three 20 cm rises.
		var n := _model("stage_stairs", {"height": 0.6})
		var b := MeshKit.aabb_of(n)
		assert_near(b.size.z, 0.56, 0.01, level + " stairs: the run")
		assert_near(b.end.z, 0.28, 0.01, level + " stairs: the +Z end meets the deck")
		assert_near(b.position.y, 0.0, 0.002, level + " stairs: on the ground")
		assert_near(b.size.x, 1.0, 0.01, level + " stairs: 1 m wide")
		var top_tread := MeshKit.aabb_of_node(n.get_node("Tread1"))
		assert_near(top_tread.end.y, 0.4, 0.005, level + " stairs: the top tread")
		assert_near(MeshKit.aabb_of_node(n.get_node("Tread0")).end.y, 0.2, 0.005, level + " stairs: the bottom tread")
		assert_near(b.end.y, 0.4 + 0.9, 0.005, level + " stairs: the handrail 0.9 above the top nosing")
		n.free()
		n = _model("stage_stairs", {"height": 0.6, "handrails": false})
		assert_near(MeshKit.aabb_of(n).end.y, 0.4, 0.005, level + " stairs: no handrails")
		n.free()
		# A 1:4 ramp up to 0.6 m, with 10 cm side rails.
		n = _model("loading_ramp", {"height": 0.6})
		b = MeshKit.aabb_of(n)
		assert_near(b.size.z, 2.4, 0.01, level + " ramp: the run")
		assert_near(b.end.z, 1.2, 0.01, level + " ramp: the +Z end meets the deck")
		assert_near(b.end.y, 0.6 + 0.10, 0.005, level + " ramp: rails 10 cm over its top")
		assert_near(b.position.y, 0.0, 0.002, level + " ramp: on the ground")
		assert_near(b.size.x, 1.2, 0.01, level + " ramp: 1.2 m wide")
		n.free()
		# The dock: a deck top at truck-bed height, its plate 0.6 m out past its far (-Z) edge.
		n = _model("loading_dock")
		b = MeshKit.aabb_of(n)
		assert_near(b.end.z, 1.0, 0.002, level + " dock: its near edge")
		assert_near(b.position.z, -1.0 - 0.6, 0.002, level + " dock: the plate beyond its depth")
		assert_near(b.end.y, 1.2, 0.002, level + " dock: its top")
		assert_near(b.size.x, 2.4, 0.002, level + " dock: its width")
		n.free()
		# A wing: its own size and height.
		n = _model("pa_wing", {"width": 3.0, "depth": 2.0, "height": 1.0})
		b = MeshKit.aabb_of(n)
		assert_vec_near(b.size, Vector3(3.0, 1.0, 2.0), 0.002, level + " wing")
		assert_near(b.position.y, 0.0, 0.002, level + " wing: on the ground")
		n.free()
	Detail.set_level(Detail.NORMAL)


## The legs' centres (XZ) under a model: every node whose name starts "Leg".
func _legs(n: Node3D) -> Array:
	var out := []
	for c in n.find_children("Leg*", "MeshInstance3D", true, false):
		var at := MeshKit.aabb_of_node(c as Node3D).get_center()
		out.append(Vector2(at.x, at.z))
	return out


## The largest gap between neighbouring values of `vals`, sorted.
func _widest_gap(vals: Array) -> float:
	vals.sort()
	var gap := 0.0
	for i in vals.size() - 1:
		gap = maxf(gap, float(vals[i + 1]) - float(vals[i]))
	return gap


func test_wing_uprights_stand_at_least_every_2_m() -> void:
	for size in [Vector2(2.0, 2.0), Vector2(3.0, 2.0), Vector2(4.0, 4.0), Vector2(4.0, 1.0)]:
		for h in [0.6, 2.0]:
			var n := _model("pa_wing", {"width": size.x, "depth": size.y, "height": h})
			var legs := _legs(n)
			var label := "%s × %s at %s" % [size.x, size.y, h]
			assert_true(legs.size() >= 4, label + ": legs")
			# Along each side: the legs nearest that side.
			var xs := legs.filter(func(v: Vector2) -> bool: return v.y < -size.y * 0.5 + 0.2).map(func(v: Vector2) -> float: return v.x)
			var zs := legs.filter(func(v: Vector2) -> bool: return v.x < -size.x * 0.5 + 0.2).map(func(v: Vector2) -> float: return v.y)
			assert_true(_widest_gap(xs) <= 2.0 and _widest_gap(zs) <= 2.0, "%s: uprights %s apart along X, %s along Z" % [label, _widest_gap(xs), _widest_gap(zs)])
			n.free()


func test_parts_list_counts_the_access_pieces() -> void:
	var rows := _rows(_doc_with("stage_stairs", {"height": 0.6}))
	assert_eq(rows.get("Stage stairs, 2 steps, 100 cm wide"), 1)
	rows = _rows(_doc_with("stage_stairs", {"height": 0.2, "width": 1.5}))
	assert_eq(rows.get("Stage stairs, 1 step, 150 cm wide"), 1)
	rows = _rows(_doc_with("loading_ramp", {"height": 0.6}))
	assert_eq(rows.get("Loading ramp, 240 cm long, 120 cm wide"), 1)
	rows = _rows(_doc_with("loading_ramp", {"height": 0.6}, "in"))
	assert_eq(rows.get("Loading ramp, 7 ft 10 in long, 3 ft 11 in wide"), 1)
	# The dock: legs as a deck's, 1.1 m long, braced on its long sides.
	rows = _rows(_doc_with("loading_dock", {}))
	assert_eq(rows.get("Loading dock, 240 cm × 200 cm, 120 cm high"), 1)
	assert_eq(rows.get("Deck leg, 110 cm"), 4)
	assert_eq(rows.get("Cross brace, 240 cm"), 2)
	# A wing on four legs; a 4 × 2 m wing at 2 m on two bays of scaffold.
	rows = _rows(_doc_with("pa_wing", {}))
	assert_eq(rows.get("PA wing, 200 cm × 200 cm, 60 cm high"), 1)
	assert_eq(rows.get("Deck leg, 50 cm"), 4)
	rows = _rows(_doc_with("pa_wing", {"width": 4.0, "height": 2.0}))
	assert_eq(rows.get("PA wing, 400 cm × 200 cm, 200 cm high"), 1)
	assert_eq(rows.get("Scaffold upright, 190 cm"), 8)
	assert_eq(rows.get("Cross brace, 200 cm"), 8)
