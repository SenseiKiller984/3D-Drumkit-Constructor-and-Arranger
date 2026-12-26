extends TestCase
## Box truss, corners, towers and chain hoists, true to scale: 29 cm truss
## whose bottom is at the trim height you set, ends that snap together,
## towers standing on the ground with a sleeve block a truss rests in, and
## hoists whose chains reach the hall's ceiling. Truss can't go through the
## ceiling or the stage, and is checked against the kit like any piece.

const CEILING := "The truss would go through the ceiling."
const THROUGH_STAGE := "The truss would go through the stage."
const ON_GROUND := "A truss tower stands on the ground, not on the stage."
const CANOPY := "Outdoors a chain hoist hangs from the roof canopy's grid or a tower's sleeve block."


## A metric kit on `mode` (a first visit's 8 × 6 m stage, 0.6 m high, in the
## Stage setting's 6 m high hall with its walls off).
func _metric(mode := "stage") -> KitStore:
	var s := KitStore.new()
	s.set_setting("environment.deck_set", "metric")
	s.set_setting("environment.mode", mode)
	return s


func _item(type_id: String, p: Dictionary = {}) -> Dictionary:
	var t := PartRegistry.get_type(type_id)
	return {"type": type_id, "params": t.defaults().merged(p, true), "placement": KitDoc.floor_placement(0, 0), "locked": false}


func _model(type_id: String, p: Dictionary = {}) -> Node3D:
	var t := PartRegistry.get_type(type_id)
	return t.build(t.defaults().merged(p, true))


func _params(s: KitStore, id: String) -> Dictionary:
	return KitDoc.find_item(s.doc, id)["params"]


func _assert_place(got: Dictionary, want: Array, what: String) -> void:
	var at := [got["x"], got["z"], got["rot_y"]]
	for i in 3:
		assert_near(float(at[i]), float(want[i]), 1e-6, "%s: %s of %s, want %s" % [what, ["x", "z", "rot_y"][i], at, want])


## The parts list as label -> qty.
func _rows(doc: Dictionary) -> Dictionary:
	var out := {}
	for r in PartsList.rows(doc):
		out[r["label"]] = r["qty"]
	return out


func _add(s: KitStore, type_id: String, x: float, z: float, p: Dictionary = {}, rot := 0.0) -> String:
	var id := s.add_item(type_id, KitDoc.floor_placement(x, z, rot), p)
	assert_true(id != "", "setup: a %s at (%s, %s)" % [type_id, x, z])
	return id


func test_the_four_pieces_and_their_settings() -> void:
	var want := {
		"box_truss": ["Box truss", true, {"trim": [1.0, 15.0, 5.0]}, {"length": [["0.5", "0.5 m"], ["1", "1 m"], ["2", "2 m"], ["3", "3 m"], "2"]}],
		"truss_corner": ["Truss corner", true, {"trim": [1.0, 15.0, 5.0]}, {"ways": [["2", "2-way"], ["3", "3-way"], ["4", "4-way"], "2"]}],
		"truss_tower": ["Truss tower", true, {"height": [2.0, 10.0, 6.0], "sleeve": [0.0, 10.0, 0.0]}, {}],
		"chain_hoist": ["Chain hoist", false, {"chain": [0.0, 30.0, 0.0]}, {"rating": [["500", "500 kg"], ["1000", "1 t"], "500"]}],
	}
	var labels := {"length": "Length", "trim": "Trim height", "ways": "Ways", "height": "Height", "rating": "Rating"}
	for id in want:
		var t := PartRegistry.get_type(id)
		assert_true(t != null, id + " is registered")
		if t == null:
			continue
		assert_eq([t.name, t.category, t.subcategory], [want[id][0], "stage", "Truss & rigging"], id)
		assert_false(t.background, id + ": a real piece, checked for overlaps")
		assert_false(t.in_footprint, id + ": out of the kit's footprint")
		var floor: bool = want[id][1]
		assert_eq(t.on_ground, floor, id + ": stands on the ground")
		assert_eq(t.is_floor(), floor, id + ": on the floor")
		assert_near(t.overlap_inset, 0.01, 1e-9, id + ": taken in 1 cm for overlaps")
		for key in want[id][2]:
			var d := t.param(key)
			var r: Array = want[id][2][key]
			assert_true(d != null and d.unit == "m", "%s.%s in metres" % [id, key])
			if d != null:
				assert_eq([d.min_value, d.max_value, d.default_value], r, "%s.%s range" % [id, key])
				if labels.has(key):
					assert_eq(d.label, labels[key], "%s.%s label" % [id, key])
		for key in want[id][3]:
			var d := t.param(key)
			var opts: Array = want[id][3][key]
			assert_true(d != null, "%s.%s" % [id, key])
			if d != null:
				assert_eq(d.options, opts.slice(0, -1), "%s.%s options" % [id, key])
				assert_eq(d.default_value, opts[-1], "%s.%s default" % [id, key])
				assert_eq(d.label, labels[key], "%s.%s label" % [id, key])
	var tower := PartRegistry.get_type("truss_tower")
	assert_eq([tower.param("ballast").label, tower.param("ballast").default_value], ["Ballast", false], "ballast, off indoors")
	assert_eq([tower.param("sleeve_block").label, tower.param("sleeve_block").default_value], ["Sleeve block", true], "a sleeve block")
	assert_true(tower.param("sleeve").hidden, "the sleeve's height is the app's")
	var hoist := PartRegistry.get_type("chain_hoist")
	assert_true(hoist.param("chain").hidden, "the chain's length is the app's")
	assert_eq(hoist.mounts_on, PackedStringArray([Socket.TRUSS_PICK]), "a hoist goes on a truss's pick line")
	assert_eq(hoist.default_holder, "box_truss", "with a truss to hang")
	assert_true(Socket.KINDS.has(Socket.TRUSS_PICK) and Socket.KINDS.has(Socket.SCRIM), "the truss's socket kinds")


func test_truss_is_a_29_cm_box_at_its_trim() -> void:
	var n := _model("box_truss", {"length": "2", "trim": 5.0})
	var b := MeshKit.aabb_of(n)
	assert_near(b.size.x, 2.0, 0.003, "2 m long, along X")
	assert_near(b.position.x, -1.0, 0.003, "centred on its spot")
	assert_near(b.position.y, 5.0, 0.003, "its bottom at the trim")
	assert_near(b.end.y, 5.29, 0.003, "29 cm deep")
	assert_near(b.size.z, 0.29, 0.003, "29 cm wide")
	n.free()
	for length in ["0.5", "1", "3"]:
		var m := _model("box_truss", {"length": length})
		assert_near(MeshKit.aabb_of(m).size.x, float(length), 0.003, length + " m long")
		m.free()


func test_truss_sockets() -> void:
	var t := PartRegistry.get_type("box_truss")
	var p := t.defaults().merged({"length": "2", "trim": 5.0}, true)
	for sid in ["bottom_front", "bottom_back"]:
		var s := t.socket(p, sid)
		assert_true(s != null and s.kind == Socket.TUBE, sid + ": a tube")
		if s == null:
			continue
		assert_near(s.radius, 0.024, 1e-9, sid + ": a 48 mm chord")
		var z := -0.121 if sid == "bottom_front" else 0.121
		assert_vec_near(s.pose(0.0).origin, Vector3(-1.0, 5.024, z), 1e-6, sid + " runs along its bottom chord")
		assert_vec_near(s.pose(1.0).origin, Vector3(1.0, 5.024, z), 1e-6, sid + " to the far end")
	var pick := t.socket(p, "top_pick")
	assert_true(pick != null and pick.kind == Socket.TRUSS_PICK and pick.capacity == -1, "a pick line along the top, for any number of hoists")
	if pick != null:
		assert_vec_near(pick.pose(0.25).origin, Vector3(-0.5, 5.29, 0.0), 1e-6, "along the top's centre")
		assert_vec_near(pick.pose(0.25).basis.y, Vector3.UP, 1e-6, "a hoist on it stands upright")
		assert_true(pick.is_tube(), "a hoist can go anywhere along it")
	var hang := t.socket(p, "hang")
	assert_true(hang != null and hang.kind == Socket.SCRIM and hang.capacity == 1, "one scrim hangs on it")
	if hang != null:
		assert_vec_near(hang.pose(0.5).origin, Vector3(0.0, 5.0, 0.0), 1e-6, "along the bottom's centre")
	assert_eq(PartRegistry.get_type("truss_corner").sockets(PartRegistry.get_type("truss_corner").defaults()).size(), 0, "a corner has no sockets")


func test_corner_tower_and_hoist_models() -> void:
	var c := _model("truss_corner", {"trim": 5.0})
	var b := MeshKit.aabb_of(c)
	assert_vec_near(b.size, Vector3(0.29, 0.29, 0.29), 0.003, "a corner is a 29 cm cube")
	assert_near(b.position.y, 5.0, 0.003, "at its trim")
	c.free()
	var tower := _model("truss_tower", {"height": 6.0})
	b = MeshKit.aabb_of(tower)
	assert_near(b.position.y, 0.0, 1e-4, "a tower stands on the ground")
	assert_near(b.end.y, 6.0, 1e-4, "6 m high")
	var plate := MeshKit.aabb_of_node(tower.get_node("BasePlate"))
	assert_near(plate.size.x, 0.8, 1e-4, "on a 0.8 m base plate")
	assert_near(plate.size.z, 0.8, 1e-4)
	var upright := MeshKit.aabb_of_node(tower.get_node("Upright"))
	assert_near(upright.size.x, 0.29, 0.003, "a 29 cm upright")
	assert_eq(tower.find_children("Outrigger*", "", false, false).size(), 4, "four outriggers")
	assert_eq(tower.find_children("Ballast*", "", false, false).size(), 0, "no ballast indoors")
	var o := MeshKit.aabb_of_node(tower.get_node("Outrigger0"))
	assert_near(o.size.x, (1.2 + 0.06) / sqrt(2.0), 1e-3, "each 1.2 m long at 45°")
	assert_near(o.size.z, o.size.x, 1e-6)
	var block := MeshKit.aabb_of_node(tower.get_node("SleeveBlock"))
	assert_vec_near(block.size, Vector3(0.45, 0.6, 0.45), 1e-4, "a 0.45 × 0.45 × 0.6 m sleeve block")
	assert_near(block.position.y, 1.0, 1e-4, "parked at 1 m")
	tower.free()
	tower = _model("truss_tower", {"height": 6.0, "sleeve": 4.0, "ballast": true})
	assert_near(MeshKit.aabb_of_node(tower.get_node("SleeveBlock")).position.y, 4.0, 1e-4, "at the truss it carries")
	var ballast := tower.find_children("Ballast*", "", false, false)
	assert_eq(ballast.size(), 4, "a ballast plate on each outrigger")
	var plate_b := MeshKit.aabb_of_node(ballast[0])
	assert_near(plate_b.size.y, 0.05, 1e-4, "5 cm thick")
	tower.free()
	tower = _model("truss_tower", {"sleeve_block": false})
	assert_true(tower.get_node_or_null("SleeveBlock") == null, "the sleeve block left off")
	tower.free()
	var hoist := _model("chain_hoist", {"chain": 2.0})
	var body := MeshKit.aabb_of_node(hoist.get_node("Body"))
	assert_vec_near(body.size, Vector3(0.25, 0.40, 0.35), 1e-4, "a 25 × 40 × 35 cm body")
	assert_near(body.position.y, 0.0, 1e-4, "sitting on the truss")
	var chain := MeshKit.aabb_of_node(hoist.get_node("Chain"))
	assert_near(chain.position.y, 0.40, 1e-4, "its chain rises from the body's top")
	assert_near(chain.end.y, 2.40, 1e-4, "as far as its chain")
	hoist.free()


func test_truss_ends_snap_together() -> void:
	var s := _metric()
	_add(s, "box_truss", 0.0, 0.0, {"length": "2", "trim": 5.0})
	var r := StageSnap.snap(s.doc, _item("box_truss", {"length": "2", "trim": 4.0}), 2.1, 0.05, 0.0)
	_assert_place(r, [2.0, 0.0, 0.0], "end to end")
	assert_near(float(r["params"]["trim"]), 5.0, 1e-9, "at the other's trim")
	r = StageSnap.snap(s.doc, _item("box_truss", {"length": "1"}), -1.7, 0.1, 8.0)
	_assert_place(r, [-1.5, 0.0, 0.0], "turned to line up with the other's end")
	r = StageSnap.snap(s.doc, _item("box_truss", {"length": "2", "trim": 4.0}), 2.4, 0.0, 0.0)
	_assert_place(r, [2.4, 0.0, 0.0], "out of reach: where it was put")
	assert_near(float(r["params"]["trim"]), 4.0, 1e-9, "at its own trim")
	# An end that meets another isn't free.
	_add(s, "box_truss", 2.0, 0.0, {"length": "2", "trim": 5.0})
	r = StageSnap.snap(s.doc, _item("box_truss", {"length": "2"}), 0.9, 1.05, 90.0)
	_assert_place(r, [0.9, 1.05, 90.0], "no free end near: where it was put")
	# A truss is the same either way round: of the two turns that put it
	# there, the nearer the one it was put at.
	r = StageSnap.snap(s.doc, _item("box_truss", {"length": "2"}), 3.1, 1.05, 100.0)
	_assert_place(r, [4.0, 0.0, 180.0], "the free end of the run, the nearer way round")
	r = StageSnap.snap(s.doc, _item("box_truss", {"length": "2"}), 3.1, 1.05, 80.0)
	_assert_place(r, [4.0, 0.0, 0.0], "the other way round")
	assert_true(StageSnap.snaps("box_truss") and StageSnap.snaps("truss_corner"), "drags, drops and clicks snap truss")
	assert_false(StageSnap.snaps("truss_tower"), "a tower goes where it's put")


func test_corner_snaps_to_an_end() -> void:
	var s := _metric()
	_add(s, "box_truss", 0.0, 0.0, {"length": "2", "trim": 5.0})
	var r := StageSnap.snap(s.doc, _item("truss_corner", {"trim": 3.0}), 1.2, 0.0, 0.0)
	_assert_place(r, [1.145, 0.0, 0.0], "its face flush with the end")
	assert_near(float(r["params"]["trim"]), 5.0, 1e-9, "at the truss's trim")
	var corner := _add(s, "truss_corner", r["x"], r["z"], r["params"], r["rot_y"])
	# A 2-way corner's other face is +Z: a truss there runs along Z.
	r = StageSnap.snap(s.doc, _item("box_truss", {"length": "1"}), 1.2, 0.8, 80.0)
	_assert_place(r, [1.145, 0.645, 90.0], "from the corner's other face")
	assert_eq(Overlap.check(s.doc, KitWorld.compute(s.doc), {corner: true}), [], "a corner meeting a truss end doesn't overlap it")


func test_hoist_chain_reaches_the_hall_ceiling_even_with_walls_off() -> void:
	var s := _metric()
	var env: Dictionary = s.doc["environment"]
	assert_near(float(env["room"]["height"]), 6.0, 1e-9, "setup: the Stage's 6 m hall")
	assert_false(env["room"]["enabled"], "setup: walls off")
	var truss := _add(s, "box_truss", 0.0, 0.0, {"trim": 5.0})
	var hoist := s.add_item("chain_hoist", KitDoc.mount_placement(truss, "top_pick", 0.5))
	assert_true(hoist != "", "a hoist on the truss")
	assert_near(float(_params(s, hoist)["chain"]), 6.0 - (5.0 + 0.29 + 0.40), 0.001, "its chain reaches the hall's ceiling")
	var xf: Transform3D = KitWorld.compute(s.doc)["xforms"][hoist]
	assert_near(xf.origin.y, 5.29, 1e-6, "sitting on the truss's top")
	assert_vec_near(xf.basis.y, Vector3.UP, 1e-6, "upright")
	s.set_setting("environment.room.enabled", true)
	assert_near(float(_params(s, hoist)["chain"]), 0.31, 0.001, "the walls on: the same chain")
	s.set_setting("environment.room.enabled", false)
	s.set_setting("environment.room.height", 8.0)
	assert_near(float(_params(s, hoist)["chain"]), 2.31, 0.001, "a higher hall: a longer chain")
	s.update_params(truss, {"trim": 4.0})
	assert_near(float(_params(s, hoist)["chain"]), 3.31, 0.001, "a lower truss: longer still")
	# A kit edited only in its hall's height is worked out again, not taken
	# from the kit it was made from.
	var before := s.doc
	var after: Dictionary = before.duplicate(true)
	after["environment"]["room"]["height"] = 10.0
	StageRules.sync(after, before)
	assert_near(float(KitDoc.find_item(after, hoist)["params"]["chain"]), 5.31, 0.001, "the chain follows the hall's height")


## A hoist stands on the truss's top with its 0.40 m body, so a truss
## carrying one needs trim + 0.29 + 0.40 under the hall's ceiling: its chain
## is never less than nothing.
func test_a_hoist_cant_go_through_the_ceiling() -> void:
	var s := _metric()
	assert_near(float(s.doc["environment"]["room"]["height"]), 6.0, 1e-9, "setup: the Stage's 6 m hall")
	var notices := []
	s.notice.connect(func(t: String) -> void: notices.append(t))
	var hoist_on := func(truss: String) -> Dictionary:
		return s.try_add([{"type": "chain_hoist", "params": {}, "placement": KitDoc.mount_placement(truss, "top_pick", 0.5)}])
	var high := _add(s, "box_truss", 0.0, -5.0, {"trim": 5.7})
	assert_eq(hoist_on.call(high)["reason"], CEILING, "a hoist on a truss at 5.7 m: 5.7 + 0.29 + 0.40 is over the 6 m hall")
	var mid := _add(s, "box_truss", 3.0, -5.0, {"trim": 5.4})
	assert_eq(hoist_on.call(mid)["reason"], CEILING, "nor at 5.4 m: 6 - (5.4 + 0.29 + 0.40) = -0.09")
	var low := _add(s, "box_truss", -3.0, -5.0, {"trim": 5.3})
	var got: Dictionary = hoist_on.call(low)
	assert_eq(got["reason"], "", "at 5.3 m it fits")
	var hoist := s.add_item("chain_hoist", KitDoc.mount_placement(low, "top_pick", 0.5))
	assert_true(hoist != "", "a hoist on the 5.3 m truss")
	assert_near(float(_params(s, hoist)["chain"]), 0.01, 1e-6, "with 1 cm of chain to the ceiling")
	# Raising a truss that carries a hoist stops where the hoist meets the
	# ceiling, and says why.
	s.update_params(low, {"trim": 5.4})
	assert_eq(notices, [CEILING], "raising it to 5.4 m is refused")
	assert_true(float(_params(s, low)["trim"]) <= 6.0 - 0.29 - 0.40 + 1e-6, "the truss stops with the hoist under the ceiling: %s" % _params(s, low)["trim"])
	assert_true(float(_params(s, hoist)["chain"]) >= 0.0, "and its chain is never less than nothing")
	# With the walls on, the same.
	s.set_setting("environment.room.enabled", true)
	assert_eq(hoist_on.call(mid)["reason"], CEILING, "walls on or off")
	# A truss without a hoist still goes up to the ceiling itself.
	s.update_params(mid, {"trim": 5.7})
	assert_near(float(_params(s, mid)["trim"]), 5.7, 1e-9, "a bare truss at 5.7 m")


func test_truss_cant_go_through_the_ceiling_or_the_stage() -> void:
	var s := _metric()
	var add := func(p: Dictionary, x: float, z: float, rot := 0.0) -> String:
		return s.try_add([{"type": "box_truss", "params": p, "placement": KitDoc.floor_placement(x, z, rot)}])["reason"]
	assert_eq(add.call({"trim": 5.8}, 0.0, -5.0), CEILING, "5.8 + 0.29 m is over the 6 m hall")
	assert_eq(add.call({"trim": 5.7}, 0.0, -5.0), "", "5.7 + 0.29 m is under it")
	s.set_setting("environment.room.enabled", true)
	assert_eq(add.call({"trim": 5.8}, 0.0, -5.0), CEILING, "walls on or off")
	s.set_setting("environment.room.enabled", false)
	# Trim starts at 1 m, over the 0.6 m stage: on a stage 1.2 m high a truss
	# at 1 m would go through it.
	assert_near(float(ParamDef.sanitize(PartRegistry.get_type("box_truss").params, {"trim": 0.4}, false)["trim"]), 1.0, 1e-9, "trim starts at 1 m")
	assert_eq(add.call({"trim": 1.0}, 0.0, 0.0), "", "1 m over the 0.6 m stage")
	s.set_setting("environment.stage.height", 1.2)
	assert_eq(add.call({"trim": 1.0}, 0.0, 0.0), THROUGH_STAGE, "1 m over a 1.2 m stage")
	assert_eq(add.call({"trim": 1.2}, 0.0, 0.0), "", "its bottom on the stage's top")
	assert_eq(add.call({"trim": 1.0}, 0.0, -3.5), "", "in front of the stage")
	assert_eq(add.call({"trim": 1.0}, 0.0, -3.1), THROUGH_STAGE, "one edge over the stage's front")
	assert_eq(add.call({"trim": 1.0, "length": "3"}, -5.0, -2.0, 45.0), THROUGH_STAGE, "turned, one corner over the stage")
	assert_eq(add.call({"trim": 1.0, "length": "3"}, -5.5, -3.5, 45.0), "", "turned, clear of it")
	# A deck raised under a truss is refused as the truss would be.
	var d := _metric()
	d.set_setting("environment.stage.build", "decks")
	var truss := _add(d, "box_truss", 0.0, -3.5, {"trim": 1.0, "length": "1"})
	var deck := _add(d, "stage_deck", 0.0, -4.0, {"size": "2x1", "height": 0.6})
	var raised: Dictionary = d.doc.duplicate(true)
	KitDoc.find_item(raised, deck)["params"]["height"] = 1.2
	StageRules.sync(raised, d.doc)
	assert_eq(StageRules.refusal(d.doc, raised), THROUGH_STAGE, "a deck raised into the truss")
	assert_near(float(_params(d, truss)["trim"]), 1.0, 1e-9, "setup: the truss at 1 m")


func test_towers_stand_on_the_ground() -> void:
	var s := _metric()
	var on_stage := s.try_add([{"type": "truss_tower", "placement": KitDoc.floor_placement(0.0, 0.0)}])
	assert_eq(on_stage["reason"], ON_GROUND, "on the stage")
	var edge := s.try_add([{"type": "truss_tower", "placement": KitDoc.floor_placement(4.3, 0.0)}])
	assert_eq(edge["reason"], ON_GROUND, "its base plate over the stage's edge")
	var tower := s.add_item("truss_tower", KitDoc.floor_placement(6.0, -5.0))
	assert_true(tower != "", "on the ground beside it")
	assert_near(float(_params(s, tower)["sleeve"]), 0.0, 1e-9, "no truss in its sleeve")
	var xf: Transform3D = KitWorld.compute(s.doc)["xforms"][tower]
	assert_near(xf.origin.y, 0.0, 1e-9, "standing on the ground")
	var tops := StageSurface.tops(s.doc).filter(func(top: Dictionary) -> bool: return top["id"] == tower)
	assert_eq(tops.size(), 1, "the tower is part of the stage's outline")
	assert_eq([tops[0]["name"], tops[0]["stand"], tops[0]["y"]], ["the truss", false, 6.0], "as the truss, nothing standing on it")
	var ring := RotateRing.height_for(s.doc, PackedStringArray([tower]), Vector2(6.0, -5.0))
	assert_near(ring, RotateRing.LIFT, 1e-9, "its turn ring on the ground, not up at its top")
	var deck: Dictionary = s.doc["items"].filter(func(it: Dictionary) -> bool: return it["type"] == "stage_deck")[0]
	var at := Vector2(deck["placement"]["x"], deck["placement"]["z"])
	assert_near(RotateRing.height_for(s.doc, PackedStringArray([deck["id"]]), at), 0.6 + RotateRing.LIFT, 1e-9, "a deck's on its top")


func test_a_truss_end_in_a_sleeve_lifts_the_sleeve() -> void:
	var s := _metric("outdoor")
	var plan := PlanAdd.plan(s.doc, "truss_tower", "", Vector2(6.0, -5.0))
	var ids := s.add_items(DropPlan.click_specs(s, plan["specs"], {}), {}, true)
	assert_eq(ids.size(), 1, "setup: a tower from the catalog")
	var tower := ids[0]
	assert_true(_params(s, tower)["ballast"], "outdoors with ballast")
	assert_near(float(_params(s, tower)["sleeve"]), 0.0, 1e-9, "its sleeve parked")
	_assert_place(KitDoc.find_item(s.doc, tower)["placement"], [6.0, -5.0, 0.0], "where it was put")
	var r := StageSnap.snap(s.doc, _item("box_truss", {"length": "2", "trim": 4.0}), 4.7, -5.05, 3.0)
	_assert_place(r, [4.775, -5.0, 0.0], "its end flush with the sleeve")
	assert_near(float(r["params"]["trim"]), 4.0, 1e-9, "at its own trim")
	var truss := _add(s, "box_truss", r["x"], r["z"], r["params"], r["rot_y"])
	assert_near(float(_params(s, tower)["sleeve"]), 4.0, 1e-9, "the sleeve lifts to the truss")
	s.update_params(truss, {"trim": 4.5})
	assert_near(float(_params(s, tower)["sleeve"]), 4.5, 1e-9, "and follows it")
	# A sleeve carries one truss beam at one height: one against it there too.
	r = StageSnap.snap(s.doc, _item("box_truss", {"length": "1", "trim": 3.0}), 6.6, -5.0, 0.0)
	_assert_place(r, [6.725, -5.0, 0.0], "a free face of the sleeve on the far side")
	assert_near(float(r["params"]["trim"]), 4.5, 1e-9, "at the height of the sleeve in use")
	assert_eq(s.set_placement(truss, KitDoc.floor_placement(4.0, -5.0)), "", "the truss moved off")
	assert_near(float(_params(s, tower)["sleeve"]), 0.0, 1e-9, "the sleeve parks again")


func test_outdoors_a_hoist_needs_the_canopy() -> void:
	var s := _metric("outdoor")
	var truss := _add(s, "box_truss", 0.0, -8.0, {"trim": 5.0})
	var r := s.try_add([{"type": "chain_hoist", "placement": KitDoc.mount_placement(truss, "top_pick", 0.5)}])
	assert_eq(r["reason"], CANOPY, "nothing to hang from outdoors")
	var indoors := _metric()
	truss = _add(indoors, "box_truss", 0.0, -8.0, {"trim": 5.0})
	r = indoors.try_add([{"type": "chain_hoist", "placement": KitDoc.mount_placement(truss, "top_pick", 0.5)}])
	assert_eq(r["reason"], "", "indoors the hall's ceiling")


## Outdoors a chain hoist on a truss whose end sits in a tower's sleeve
## block hangs from that block, with no roof canopy over it: its chain runs
## from the body's top to the block's top, at its side to the hoist, and its
## load is on that tower (StageRig.hoist_tower), the nearer when both ends
## sit in sleeves. A truss over the sleeve's reach (above the tower's height
## less the block's) isn't in it: nothing to hang from.
func test_outdoors_a_hoist_hangs_from_a_towers_sleeve_block() -> void:
	var s := _metric("outdoor")
	var left := _add(s, "truss_tower", -5.5, -4.5, {"height": 6.0})
	var r := StageSnap.snap(s.doc, _item("box_truss", {"length": "3", "trim": 5.0}), -3.8, -4.5, 0.0)
	_assert_place(r, [-3.775, -4.5, 0.0], "setup: its end flush with the sleeve")
	var truss := _add(s, "box_truss", r["x"], r["z"], r["params"], r["rot_y"])
	assert_near(float(_params(s, left)["sleeve"]), 5.0, 1e-9, "setup: the sleeve at the truss")
	var hoist := s.add_item("chain_hoist", KitDoc.mount_placement(truss, "top_pick", 0.5))
	assert_true(hoist != "", "a hoist on it hangs from the sleeve block")
	assert_eq(StageRig.hoist_tower(s.doc, KitDoc.find_item(s.doc, hoist)).get("id"), left, "its load is on that tower")
	var p := _params(s, hoist)
	var xf: Transform3D = KitWorld.compute(s.doc)["xforms"][hoist]
	var to := Vector3(p["chain_x"], p["chain_y"], p["chain_z"])
	var block_top := Vector3(-5.5 + TrussTower.SLEEVE.x * 0.5, 5.0 + TrussTower.SLEEVE.y, -4.5)
	assert_vec_near(xf * (Vector3(0.0, ChainHoist.BODY.y, 0.0) + to), block_top, 1e-5, "the chain's end on the block's top, at its side to the hoist")
	assert_near(float(p["chain"]), Vector3(-3.775, 5.0 + 0.29 + ChainHoist.BODY.y, -4.5).distance_to(block_top), 1e-5, "the chain is as long as that")
	var model := _model("chain_hoist", p)
	var chain := MeshKit.aabb_of_node(model.get_node("Chain"))
	model.free()
	assert_vec_near(chain.get_center(), Vector3(0.0, ChainHoist.BODY.y, 0.0) + to * 0.5, 1e-3, "and drawn there")
	# A tower at the truss's other end too: the nearer one carries it.
	var right := _add(s, "truss_tower", -2.05, -4.5, {"height": 6.0})
	assert_near(float(_params(s, right)["sleeve"]), 5.0, 1e-9, "setup: the truss in its sleeve too")
	var near_right := s.add_item("chain_hoist", KitDoc.mount_placement(truss, "top_pick", 0.8))
	assert_true(near_right != "", "setup: a hoist near the other end")
	assert_eq(StageRig.hoist_tower(s.doc, KitDoc.find_item(s.doc, near_right)).get("id"), right, "the nearer tower carries it")
	assert_eq(StageRig.hoist_tower(s.doc, KitDoc.find_item(s.doc, hoist)).get("id"), left, "and the first still the first")
	# Over the sleeve's reach: the block stops 0.6 m under the tower's top.
	var high := _add(s, "truss_tower", 5.5, -4.5, {"height": 6.0})
	r = StageSnap.snap(s.doc, _item("box_truss", {"length": "2", "trim": 5.5}), 4.3, -4.5, 0.0)
	_assert_place(r, [4.275, -4.5, 0.0], "setup: flush with its sleeve")
	var over := _add(s, "box_truss", r["x"], r["z"], r["params"], r["rot_y"])
	assert_near(TrussTower.block_bottom(_params(s, high)), 5.4, 1e-6, "setup: the block as high as it goes")
	var t := s.try_add([{"type": "chain_hoist", "placement": KitDoc.mount_placement(over, "top_pick", 0.5)}])
	assert_eq(t["reason"], CANOPY, "a truss over its reach isn't in the sleeve")
	# Indoors the hall's ceiling, as ever: a straight chain.
	var indoors := _metric()
	var in_tower := _add(indoors, "truss_tower", -5.5, -8.0, {"height": 6.0})
	r = StageSnap.snap(indoors.doc, _item("box_truss", {"length": "3", "trim": 4.0}), -3.8, -8.0, 0.0)
	var in_truss := _add(indoors, "box_truss", r["x"], r["z"], r["params"], r["rot_y"])
	var in_hoist := indoors.add_item("chain_hoist", KitDoc.mount_placement(in_truss, "top_pick", 0.5))
	assert_true(in_tower != "" and in_hoist != "", "setup: indoors")
	var q := _params(indoors, in_hoist)
	assert_eq([q["chain_x"], q["chain_y"], q["chain_z"]], [0.0, 0.0, 0.0], "indoors the chain goes straight up")
	assert_true(StageRig.hoist_tower(indoors.doc, KitDoc.find_item(indoors.doc, in_hoist)).is_empty(), "to the ceiling, not the tower")


func test_truss_and_kit_are_checked_for_overlaps() -> void:
	var d := KitDoc.new_doc()
	var stand := PartRegistry.get_type("straight_cymbal_stand")
	d["items"].append({"id": "stand", "type": "straight_cymbal_stand", "params": stand.defaults().merged({"height": 150.0}, true),
		"placement": KitDoc.floor_placement(0.0, 0.0), "locked": false})
	var truss := _item("box_truss", {"trim": 1.0})
	truss["id"] = "truss"
	d["items"].append(truss)
	var w := Overlap.check(d, KitWorld.compute(d))
	assert_eq(w.size(), 1, "the truss through the stand")
	if w.size() == 1:
		assert_eq(Array(w[0]["ids"]), ["stand", "truss"], "names both")
		assert_true((w[0]["message"] as String).contains("Box truss, 2 m"), "the truss by name: " + w[0]["message"])
	var t := PartRegistry.get_type("box_truss")
	var shapes := Overlap.shapes_of(truss, t, Transform3D.IDENTITY)
	assert_eq(shapes.size(), 1, "a truss is one box")
	if shapes.size() == 1:
		assert_eq(shapes[0]["type"], "box")
		assert_vec_near(shapes[0]["half"], Vector3(0.99, 0.135, 0.135), 1e-4, "taken in 1 cm all round")
		assert_vec_near(shapes[0]["center"], Vector3(0.0, 1.145, 0.0), 1e-4)
	for type_id in ["truss_tower", "chain_hoist", "truss_corner"]:
		var it := _item(type_id, {"chain": 1.0} if type_id == "chain_hoist" else {})
		it["id"] = type_id
		var got := Overlap.shapes_of(it, PartRegistry.get_type(type_id), Transform3D.IDENTITY)
		assert_true(got.size() > 0 and got.all(func(sh: Dictionary) -> bool: return sh["type"] in ["box", "cylinder"]), type_id + " has shapes")
	# Two truss ends that touch, and a corner, don't overlap.
	var e := KitDoc.new_doc()
	for spec in [["a", "box_truss", 0.0], ["b", "box_truss", 2.0], ["c", "truss_corner", 3.145]]:
		var it := _item(spec[1])
		it["id"] = spec[0]
		it["placement"] = KitDoc.floor_placement(spec[2], 0.0)
		e["items"].append(it)
	assert_eq(Overlap.check(e, KitWorld.compute(e)), [], "touching ends")
	# The store refuses a truss through the kit.
	var s := _metric()
	assert_true(s.add_item("straight_cymbal_stand", KitDoc.floor_placement(0.0, -5.0), {"height": 150.0}) != "", "setup: a stand in front of the stage")
	var why: String = s.try_add([{"type": "box_truss", "params": {"trim": 1.0}, "placement": KitDoc.floor_placement(0.0, -5.0)}])["reason"]
	assert_true(why.begins_with("Box truss, 2 m would go through"), "refused: " + why)


func test_truss_parts_rows() -> void:
	var s := _metric()
	s.set_setting("units", "cm")
	var truss := _add(s, "box_truss", 0.0, -5.0, {"length": "2", "trim": 5.0})
	_add(s, "truss_corner", 1.145, -5.0, {"trim": 5.0})
	_add(s, "truss_tower", 6.0, -8.0, {"height": 6.0})
	assert_true(s.add_item("chain_hoist", KitDoc.mount_placement(truss, "top_pick", 0.5)) != "", "setup: a hoist")
	var rows := _rows(s.doc)
	assert_eq(rows.get("Box truss, 2 m"), 1, str(rows))
	assert_eq(rows.get("Truss corner, 2-way"), 1)
	assert_eq(rows.get("Truss tower, " + Units.format_short(6.0, "cm")), 1)
	assert_eq(rows.get("Outrigger"), 4)
	assert_false(rows.has("Ballast plate"), "no ballast indoors")
	assert_eq(rows.get("Chain hoist, 500 kg"), 1)
	assert_eq(rows.get("Hoist chain, " + Units.format_short(1.0, "cm")), 1, "0.31 m of chain: a 1 m chain")
	var hoist := PartRegistry.get_type("chain_hoist")
	var p := hoist.defaults().merged({"rating": "1000", "chain": 2.31}, true)
	assert_eq(hoist.parts_label(p, "in"), "Chain hoist, 1 t")
	assert_eq(Array(hoist.parts_extras(p, "in")), ["Hoist chain, " + Units.format_short(3.0, "in")], "rounded up to the next whole metre")
	assert_eq(Array(hoist.parts_extras(hoist.defaults().merged({"chain": 2.0}, true), "in")), ["Hoist chain, " + Units.format_short(2.0, "in")], "a whole metre stays")
	assert_eq(Array(hoist.parts_extras(hoist.defaults(), "in")), [], "no chain, none to buy")
	var tower := PartRegistry.get_type("truss_tower")
	var extras := Array(tower.parts_extras(tower.defaults().merged({"ballast": true}, true), "in"))
	assert_eq(extras.count("Outrigger"), 4, "four outriggers")
	assert_eq(extras.count("Ballast plate"), 4, "and ballast plates on them")
	for ways in ["3", "4"]:
		assert_eq(PartRegistry.get_type("truss_corner").parts_label({"ways": ways, "trim": 5.0}, "in"), "Truss corner, %s-way" % ways)
	assert_eq(PartRegistry.get_type("box_truss").parts_label({"length": "0.5", "trim": 5.0}, "in"), "Box truss, 0.5 m")


## A tower is as tall as its height: indoors it can't go through the
## ceiling either (the hall's height, walls on or off).
func test_a_tower_cant_go_through_the_ceiling() -> void:
	var s := _metric()
	assert_near(float(s.doc["environment"]["room"]["height"]), 6.0, 1e-9, "setup: the Stage's 6 m hall")
	var notices := []
	s.notice.connect(func(t: String) -> void: notices.append(t))
	var add := func(h: float) -> String:
		return s.try_add([{"type": "truss_tower", "params": {"height": h}, "placement": KitDoc.floor_placement(6.0, -5.0)}])["reason"]
	assert_eq(add.call(6.0), "", "a 6 m tower in the 6 m hall")
	assert_eq(add.call(6.5), CEILING, "a 6.5 m one would go through its ceiling")
	s.set_setting("environment.room.enabled", true)
	assert_eq(add.call(6.5), CEILING, "walls on or off")
	s.set_setting("environment.room.enabled", false)
	var tower := s.add_item("truss_tower", KitDoc.floor_placement(6.0, -5.0), {"height": 5.0})
	assert_true(tower != "", "setup: a 5 m tower")
	s.update_params(tower, {"height": 6.5})
	assert_eq(notices, [CEILING], "raising it over the ceiling is refused")
	assert_true(float(_params(s, tower)["height"]) <= 6.0 + 1e-6, "it stops at the ceiling: %s" % _params(s, tower)["height"])
	var out := _metric("outdoor")
	assert_eq(out.try_add([{"type": "truss_tower", "params": {"height": 10.0}, "placement": KitDoc.floor_placement(6.0, -8.0)}])["reason"], "", "outdoors there's no ceiling")


## Every fault of a truss piece or tower counts (StageRig): one already
## through a lowered ceiling still can't take a new fault. A tower through
## it can't be dragged onto the stage, and a move by keys stops with its base
## plate off it; truss through it can't be moved into a deck. On the ground,
## with only the fault they had, they still move.
func test_a_rig_piece_through_the_ceiling_refuses_a_new_fault() -> void:
	var s := _metric()
	var tower := _add(s, "truss_tower", 6.0, 0.0, {"height": 6.0})
	s.set_setting("environment.room.height", 5.0)
	assert_near(float(s.doc["environment"]["room"]["height"]), 5.0, 1e-9, "setup: the hall lowered under the tower")
	assert_eq(s.set_placement(tower, KitDoc.floor_placement(0.0, 0.0)), ON_GROUND, "dragged onto the stage")
	_assert_place(KitDoc.find_item(s.doc, tower)["placement"], [6.0, 0.0, 0.0], "it stays")
	s.move_floor(PackedStringArray([tower]), -6.0, 0.0)
	assert_eq(s.blocked_by, ON_GROUND, "moved toward the stage")
	var x := float(KitDoc.find_item(s.doc, tower)["placement"]["x"])
	assert_true(x >= 4.4 - 1e-6 and x < 4.42, "it stops with its base plate at the stage's edge: %s" % x)
	assert_eq(s.set_placement(tower, KitDoc.floor_placement(6.5, -1.0)), "", "on the ground it still moves")
	var d := _metric()
	d.set_setting("environment.stage.build", "decks")
	var truss := _add(d, "box_truss", 0.0, -5.0, {"trim": 1.8, "length": "1"})
	_add(d, "stage_deck", 0.0, -6.5, {"size": "2x1", "height": 2.0})
	d.set_setting("environment.room.height", 2.0)
	assert_near(float(d.doc["environment"]["room"]["height"]), 2.0, 1e-9, "setup: a 2 m hall over the truss's 2.09 m top")
	assert_eq(d.set_placement(truss, KitDoc.floor_placement(0.0, -6.5)), THROUGH_STAGE, "moved into a 2 m deck")
	assert_eq(d.set_placement(truss, KitDoc.floor_placement(0.5, -5.0)), "", "moved on the ground")
