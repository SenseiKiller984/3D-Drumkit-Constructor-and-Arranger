extends TestCase
## The systems that once took the stage for one rectangle W x D at the origin
## read the real deck tops now, whatever their layout: the mic cables and the
## snake, front of house and the stage box, the hall and its panels, the
## hall's sound and the room-fit check.


## Metres the snake keeps (at the least) off the footprint of stairs or a
## ramp, below their top: a few cm more than its radius.
const STAIRS_CLEAR := 0.03


func before_each() -> void:
	Detail.set_level("normal")


## A metric kit on `mode` (a first visit's 8 x 6 m stage, 0.6 m high).
func _metric(mode := "stage") -> KitStore:
	var s := KitStore.new()
	s.set_setting("environment.deck_set", "metric")
	s.set_setting("environment.mode", mode)
	return s


## Two full decks laid by hand in front of the stage's front-left corner: a
## 2 x 2 m thrust, x -4..-2, z -5..-3. The stage is built Deck by deck.
func _add_thrust(s: KitStore) -> void:
	s.set_setting("environment.stage.build", "decks")
	for z in [-4.5, -3.5]:
		var id := s.add_item("stage_deck", KitDoc.floor_placement(-3.0, z), {"size": "2x1", "height": 0.6})
		assert_true(id != "", "setup: a thrust deck at z %s" % z)
	var front := StageSurface.outline(s.doc["environment"], ["the stage"]).position.z
	assert_near(front, -5.0, 1e-6, "setup: the thrust is the stage's front")


## The deck (not the riser's) whose footprint has (x, z) inside it.
func _deck_at(s: KitStore, x: float, z: float) -> Dictionary:
	for it: Dictionary in s.doc["items"]:
		if it["type"] == "stage_deck" and it.get("built", "") != "riser":
			var p: Dictionary = it["placement"]
			var r := StageDecks.footprint(p["x"], p["z"], p["rot_y"], StageDecks.size_of(it["params"]["size"]))
			if r.has_point(Vector2(x, z)):
				return it
	return {}


func _assert_place(got: Dictionary, want: Array, what: String) -> void:
	assert_near(float(got["x"]), want[0], 1e-6, "%s: x" % what)
	assert_near(float(got["z"]), want[1], 1e-6, "%s: z" % what)
	assert_near(float(got["rot_y"]), want[2], 1e-6, "%s: rot_y" % what)


## The points of the kit's snake, or none.
func _snake(s: KitStore) -> PackedVector3Array:
	for r: Dictionary in MicCables.runs(s.doc, KitWorld.compute(s.doc)):
		if r["kind"] == "snake":
			return r["points"]
	return PackedVector3Array()


## Where the snake `pts` comes down to the ground, having lain on the decks
## (0.6 m) from the stage box to there and come straight down: that point,
## or Vector3.INF.
func _snake_ground(pts: PackedVector3Array, what: String) -> Vector3:
	var at := -1
	for i in pts.size():
		if pts[i].y < 0.02:
			at = i
			break
	assert_true(at > 0, "%s: the snake reaches the ground" % what)
	if at <= 0:
		return Vector3.INF
	for i in at:
		assert_true(pts[i].y >= 0.61 - 1e-5, "%s: on the decks to the edge: %s" % [what, pts[i]])
	assert_near(pts[at - 1].y, 0.61, 1e-5, "%s: from the deck's top" % what)
	assert_near(pts[at - 1].x, pts[at].x, 1e-5, "%s: straight down" % what)
	assert_near(pts[at - 1].z, pts[at].z, 1e-5, "%s: straight down" % what)
	return pts[at]


## Each place in `pts` where the cable comes straight down from a top `from`
## high to one `to` high (a cable's axis is 1 cm up): the point at the top.
func _drops(pts: PackedVector3Array, from: float, to: float) -> Array:
	var out := []
	for i in pts.size() - 1:
		var a := pts[i]
		var b := pts[i + 1]
		if absf(a.x - b.x) < 1e-5 and absf(a.z - b.z) < 1e-5 and absf(a.y - from - 0.01) < 1e-5 and absf(b.y - to - 0.01) < 1e-5:
			out.append(a)
	return out


## Whether (x, z) of `p` is on an edge of `box`'s rectangle.
func _on_edge(p: Vector3, box: AABB) -> bool:
	var inside := p.x >= box.position.x - 1e-5 and p.x <= box.end.x + 1e-5 and p.z >= box.position.z - 1e-5 and p.z <= box.end.z + 1e-5
	return inside and (absf(p.x - box.position.x) < 1e-5 or absf(p.x - box.end.x) < 1e-5
		or absf(p.z - box.position.z) < 1e-5 or absf(p.z - box.end.z) < 1e-5)


## The id of the first hoop socket of drum `id` in `s`.
func _hoop(s: KitStore, id: String) -> String:
	var drum := KitDoc.find_item(s.doc, id)
	for sock: Socket in PartRegistry.get_type(drum["type"]).sockets(drum["params"]):
		if sock.kind == Socket.HOOP:
			return sock.id
	return ""


func _first_of(s: KitStore, type_id: String) -> String:
	for it: Dictionary in s.doc["items"]:
		if it["type"] == type_id:
			return it["id"]
	return ""


func test_snake_leaves_at_the_deck_edge_nearest_the_console() -> void:
	var s := _metric()
	_add_thrust(s)
	# The kit on the main block's right half: its stage box goes by the
	# right edge, where the straight way to the thrust's corner is off the decks.
	assert_true(s.add_item("snare_stand", KitDoc.floor_placement(2.0, 0.5)) != "", "setup: the kit")
	var foh: Dictionary = MicUpGear.console_spot(s.doc, KitWorld.compute(s.doc))[0]
	_assert_place(foh, [0.0, -5.0 - 15.0, 180.0], "setup: front of house, 15 m out from the thrust")
	var desk := s.add_item("mixing_console", foh)
	var spot: Dictionary = MicUpGear.box_spot(s.doc, KitWorld.compute(s.doc))[0]
	assert_near(float(spot["x"]), 4.0 - 0.4, 1e-6, "setup: the box 0.4 m in from the right edge")
	var box := s.add_item("stage_box", spot, {"console": desk})
	assert_true(desk != "" and box != "", "setup: the console and the stage box")
	var ground := _snake_ground(_snake(s), "to front of house")
	assert_near(ground.z, -5.0, 1e-5, "down the thrust's front edge")
	assert_true(ground.x >= -4.0 - 1e-5 and ground.x <= -2.0 + 1e-5, "on the thrust: %s" % ground)
	# A console nearer the main block's front: the snake comes down that edge.
	assert_eq(s.set_placement(desk, KitDoc.floor_placement(4.0, -6.0, 180.0)), "", "setup: the console moves")
	ground = _snake_ground(_snake(s), "to the console by the right")
	assert_near(ground.z, -3.0, 1e-5, "down the main block's front edge")
	assert_true(ground.x >= -2.0 - 1e-5 and ground.x <= 4.0 + 1e-5, "on the main block: %s" % ground)


## Fix round 0: a riser across the straight way from the stage box to the
## front edge nearest the console. The snake goes round it on the stage,
## never under it, nor over it (a floor leg climbs onto what it crosses).
func test_the_snake_keeps_out_from_under_a_riser() -> void:
	var s := _metric()
	s.set_setting("environment.riser.enabled", true)
	s.set_setting("environment.riser.width", 3.0)
	s.set_setting("environment.riser.depth", 2.0)
	s.set_setting("environment.riser.x", -1.5)
	s.set_setting("environment.riser.z", 0.0)
	var foh: Dictionary = MicUpGear.console_spot(s.doc, KitWorld.compute(s.doc))[0]
	var desk := s.add_item("mixing_console", foh)
	var box := s.add_item("stage_box", KitDoc.floor_placement(-3.6, 2.0, 90.0), {"console": desk})
	assert_true(desk != "" and box != "", "setup: the console and the stage box")
	var env: Dictionary = s.doc["environment"]
	assert_eq(StageSurface.top_at(env, -3.6, 2.0).get("name", ""), "the stage", "setup: the box on the stage, off the riser")
	var riser := StageSurface.outline(env, ["the riser"])
	var inner := Rect2(riser.position.x + 0.02, riser.position.z + 0.02, riser.size.x - 0.04, riser.size.z - 0.04)
	assert_true(_crosses(Vector2(-3.6, 2.0), Vector2(0.0, -3.0), inner), "setup: the riser %s is in the straight way to the front edge" % inner)
	var pts := _snake(s)
	var ground := _snake_ground(pts, "round the riser")
	assert_near(ground.z, -3.0, 1e-5, "down the stage's front edge")
	for p in pts:
		assert_false(inner.has_point(Vector2(p.x, p.z)), "no point in the riser's footprint: %s" % p)
	for i in pts.size() - 1:
		assert_false(_crosses(Vector2(pts[i].x, pts[i].z), Vector2(pts[i + 1].x, pts[i + 1].z), inner),
			"no stretch across the riser's footprint: %s to %s" % [pts[i], pts[i + 1]])


## Fix rounds 0 and 1: stairs on the front edge just where the snake came
## down, and then by hand 1 mm in front of it. The snake comes down the front
## edge beside them and keeps clear of them all the way to front of house.
func test_the_snake_comes_down_clear_of_the_stairs() -> void:
	var s := _metric()
	s.set_setting("environment.stage.build", "decks")
	var foh: Dictionary = MicUpGear.console_spot(s.doc, KitWorld.compute(s.doc))[0]
	assert_near(float(foh["x"]), 0.0, 1e-6, "setup: front of house at x 0")
	var desk := s.add_item("mixing_console", foh)
	var box := s.add_item("stage_box", MicUpGear.box_spot(s.doc, KitWorld.compute(s.doc))[0], {"console": desk})
	assert_true(desk != "" and box != "", "setup: the console and the stage box")
	var was := _snake_ground(_snake(s), "setup: with the stairs at the side")
	assert_near(was.z, -3.0, 1e-5, "setup: down the front edge")
	assert_near(was.x, 0.0, 1e-5, "setup: at its centre")
	var stairs := _first_of(s, "stage_stairs")
	assert_true(stairs != "", "setup: the stage's stairs")
	var run := StageStairs.run(0.6)
	for gap in [0.0, 0.001]:
		var what := "the stairs %s mm off the edge" % (gap * 1000.0)
		assert_eq(s.set_placement(stairs, KitDoc.floor_placement(was.x, -3.0 - gap - run * 0.5, 0.0)), "", "setup: %s" % what)
		var foot := Rect2()
		var top := 0.0
		for t: Dictionary in s.doc["environment"]["surface"]:
			if t["id"] == stairs:
				foot = Rect2(t["x0"], t["z0"], float(t["x1"]) - float(t["x0"]), float(t["z1"]) - float(t["z0"]))
				top = float(t["y"])
		assert_near(foot.end.y, -3.0 - gap, 1e-5, "setup: %s %s" % [what, foot])
		assert_true(foot.position.x < was.x and foot.end.x > was.x, "setup: %s where the snake came down" % what)
		var pts := _snake(s)
		var ground := _snake_ground(pts, what)
		assert_near(ground.z, -3.0, 1e-5, "%s: still down the stage's front edge" % what)
		assert_true(ground.x >= -4.0 - 1e-5 and ground.x <= 4.0 + 1e-5, "%s: on the stage's front edge: %s" % [what, ground])
		# Every point and stretch below their top, the drop and the whole
		# floor run, CLEAR off their footprint.
		var clear := foot.grow(STAIRS_CLEAR)
		var below := 0
		for i in pts.size() - 1:
			if minf(pts[i].y, pts[i + 1].y) >= top:
				continue
			below += 1
			assert_false(_crosses(Vector2(pts[i].x, pts[i].z), Vector2(pts[i + 1].x, pts[i + 1].z), clear),
				"%s: %s to %s within %s m of %s" % [what, pts[i], pts[i + 1], STAIRS_CLEAR, foot])
		assert_true(below >= 2, "%s: the drop and the floor run checked (%d)" % [what, below])


## Whether the way from `a` to `b` passes through the inside of `r`.
func _crosses(a: Vector2, b: Vector2, r: Rect2) -> bool:
	var d := b - a
	var t0 := 0.0
	var t1 := 1.0
	for axis in 2:
		var lo: float = r.position[axis]
		var hi: float = r.end[axis]
		if absf(d[axis]) < 1e-12:
			if a[axis] <= lo or a[axis] >= hi:
				return false
			continue
		var u := (lo - a[axis]) / d[axis]
		var v := (hi - a[axis]) / d[axis]
		t0 = maxf(t0, minf(u, v))
		t1 = minf(t1, maxf(u, v))
	return t1 - t0 > 1e-9


func test_cables_drop_at_riser_deck_edges() -> void:
	var s := KitStore.new(StarterKits.build("Rock 5-piece"))
	s.set_setting("environment.deck_set", "metric")
	s.set_setting("environment.mode", "stage")
	s.set_setting("environment.riser.enabled", true)
	var env: Dictionary = s.doc["environment"]
	var riser := StageSurface.outline(env, ["the riser"])
	assert_near(riser.size.y, 1.0, 1e-6, "setup: the riser's decks, 0.4 m up on the stage")
	var snare := _first_of(s, "snare_drum")
	var box := s.add_item("stage_box", KitDoc.floor_placement(3.0, 1.5, -90.0))
	var mic := s.add_item("clip_on_drum_mic", KitDoc.mount_placement(snare, _hoop(s, snare)), {"plug": box, "input": 1})
	assert_true(box != "" and mic != "", "setup: a snare mic plugged into a box off the riser")
	var runs := MicCables.runs(s.doc, KitWorld.compute(s.doc))
	assert_eq(runs.size(), 1, "setup: one cable")
	if runs.size() != 1:
		return
	var drops := _drops(runs[0]["points"], 1.0, 0.6)
	assert_eq(drops.size(), 1, "one step down, off the riser onto the stage")
	if drops.size() == 1:
		assert_true(_on_edge(drops[0], riser), "at the riser's edge: %s" % drops[0])
	# A deck raised by hand, Deck by deck: the cable steps down its edge too.
	var t := _metric()
	t.set_setting("environment.stage.build", "decks")
	var raised := t.add_item("stage_deck", KitDoc.floor_placement(0.0, 1.5), {"size": "2x1", "height": 1.0})
	var stand := t.add_item("boom_mic_stand", KitDoc.floor_placement(0.0, 1.5))
	var into := t.add_item("stage_box", KitDoc.floor_placement(3.0, 1.5, -90.0))
	var on_stand := t.add_item("instrument_mic", KitDoc.mount_placement(stand, "clip"), {"plug": into, "input": 1})
	assert_true(raised != "" and stand != "" and into != "" and on_stand != "", "setup: a mic on the raised deck")
	runs = MicCables.runs(t.doc, KitWorld.compute(t.doc))
	assert_eq(runs.size(), 1, "setup: one cable on the decks")
	if runs.size() != 1:
		return
	var top := AABB(Vector3(-1.0, 0.6, 1.0), Vector3(2.0, 0.4, 1.0))
	drops = _drops(runs[0]["points"], 1.0, 0.6)
	assert_eq(drops.size(), 1, "one step down off the raised deck")
	if drops.size() == 1:
		assert_true(_on_edge(drops[0], top), "at its edge: %s" % drops[0])


func test_front_of_house_outdoors_is_mid_crowd() -> void:
	var s := _metric("outdoor")
	var foh := func() -> Dictionary:
		var spots := MicUpGear.console_spot(s.doc, KitWorld.compute(s.doc))
		assert_eq(spots.size(), 1, "one spot for the console")
		return spots[0] if not spots.is_empty() else {"x": INF, "z": INF, "rot_y": INF}
	_assert_place(foh.call(), [0.0, -3.0 - 15.0, 180.0], "crowd 30 m")
	s.set_setting("environment.outdoor.crowd", 60.0)
	_assert_place(foh.call(), [0.0, -3.0 - 30.0, 180.0], "crowd 60 m")
	s.set_setting("environment.outdoor.crowd", 30.0)
	_add_thrust(s)
	_assert_place(foh.call(), [0.0, -5.0 - 15.0, 180.0], "from the thrust's front")
	assert_eq(MicUpGear.box_spot(s.doc, KitWorld.compute(s.doc)).size(), 2, "the stage box has its two spots outdoors too")
	# Indoors with the walls on, two-thirds of the way from the thrust's front
	# to the front wall (the hall's back wall is at the stage's back, z 3).
	var t := _metric()
	t.set_setting("environment.room.enabled", true)
	_add_thrust(t)
	var front_wall := 3.0 - float(t.doc["environment"]["room"]["length"])
	var indoors: Dictionary = MicUpGear.console_spot(t.doc, KitWorld.compute(t.doc))[0]
	_assert_place(indoors, [0.0, -5.0 + (front_wall + 5.0) * 2.0 / 3.0, 180.0], "indoors")


func test_hall_grows_when_a_deck_goes_past_its_wall() -> void:
	# Review Focus 5.
	var s := _metric()
	s.set_setting("environment.stage.build", "decks")
	s.set_setting("environment.room.enabled", true)
	s.set_setting("environment.room.length", 8.0)
	var room: Dictionary = s.doc["environment"]["room"]
	assert_eq([room["width"], room["length"]], [12.0, 8.0], "setup: a 12 m hall, 6 m of stage and its 2 m of floor")
	var panel := s.add_item("wall_panel", KitDoc.surface_placement("left", 3.0, 1.5), {"size": "60x60"})
	var far := s.add_item("wall_panel", KitDoc.surface_placement("right", 7.7, 1.5), {"size": "60x60"})
	assert_true(panel != "" and far != "", "setup: panels on the side walls")
	var deck: Dictionary = _deck_at(s, 3.0, -2.5)
	assert_false(deck.is_empty(), "setup: the front-right deck")
	assert_eq(s.move_floor(PackedStringArray([deck["id"]]), 4.5, 0.0), Vector2(4.5, 0.0), "the deck goes past the right wall")
	room = s.doc["environment"]["room"]
	assert_true(float(room["width"]) >= 17.0 - 1e-9, "the hall widens round it: %s" % room["width"])
	var bounds := RoomGeometry.bounds(s.doc["environment"])
	assert_near(bounds.get_center().x, 0.0, 1e-9, "still centred")
	var back: Dictionary = _deck_at(s, 0.0, 2.5)
	assert_eq(s.move_floor(PackedStringArray([back["id"]]), 0.0, 2.0), Vector2(0.0, 2.0), "a back deck goes past the back wall")
	var env: Dictionary = s.doc["environment"]
	room = env["room"]
	var outline := StageSurface.outline(env)
	assert_near(outline.end.z, 5.0, 1e-9, "setup: the decks reach z 5")
	assert_true(float(room["length"]) >= outline.size.z + RoomRules.AUDIENCE_FLOOR - 1e-9, "the hall lengthens: %s" % room["length"])
	bounds = RoomGeometry.bounds(env)
	assert_near(bounds.end.z, 5.0, 1e-9, "its back wall at the decks' back")
	assert_true(bounds.position.z <= -3.0 - RoomRules.AUDIENCE_FLOOR + 1e-9, "keeping the audience floor")
	for id in [panel, far]:
		assert_eq(KitDoc.find_item(s.doc, id)["placement"]["surface"], "left" if id == panel else "right", "on its wall")
	assert_eq(KitDoc.find_item(s.doc, panel)["placement"]["u"], 3.0, "where it was along it")
	assert_eq(KitDoc.find_item(s.doc, far)["placement"]["u"], 7.7, "where it was along it")
	assert_eq(RoomFit.outside_ids(s.doc, KitWorld.compute(s.doc)), PackedStringArray(), "everything fits in the hall")
	assert_true(s.undo() and s.undo(), "two steps")
	assert_eq([s.doc["environment"]["room"]["width"], s.doc["environment"]["room"]["length"]], [12.0, 8.0], "undone")
	# A copy grows the hall round where it lands, not round a side it was
	# refused at: past a deck against the right wall, the next one's in the way.
	s = _metric()
	s.set_setting("environment.stage.build", "decks")
	s.set_setting("environment.room.enabled", true)
	var a := s.add_item("stage_deck", KitDoc.floor_placement(5.0, -7.0), {"size": "2x1", "height": 0.4})
	var b := s.add_item("stage_deck", KitDoc.floor_placement(6.5, -7.0), {"size": "1x1", "height": 0.4})
	assert_true(a != "" and b != "", "setup: two decks at the right wall")
	assert_near(s.doc["environment"]["room"]["width"], 14.0, 1e-9, "setup: the hall grew round the second")
	var copies := s.duplicate_items(PackedStringArray([a]))
	assert_eq(copies.size(), 1, "setup: copied")
	if copies.size() == 1:
		_assert_place(KitDoc.find_item(s.doc, copies[0])["placement"], [3.0, -7.0, 0.0], "the copy at the deck's left")
	assert_near(s.doc["environment"]["room"]["width"], 14.0, 1e-9, "the hall as it was")


## Fix round 1: a copy of the stairs goes 0.25 m on from them, which at the
## widest a hall goes (100 m) is through its right wall: the copy moves to
## the nearest room (KitStore._find_room), and the hall grows round where it
## lands, not round the spot it was refused at.
func test_a_copy_moved_off_a_wall_grows_the_hall_round_where_it_lands() -> void:
	var s := _metric()
	s.set_setting("environment.stage.build", "decks")
	s.set_setting("environment.room.enabled", true)
	s.set_setting("environment.room.width", 99.9)
	var most: float = KitStore._SETTINGS["environment.room.width"]["max"]
	assert_near(most, 100.0, 1e-9, "setup: a hall is at most 100 m wide")
	var stairs := _first_of(s, "stage_stairs")
	var run := StageStairs.run(0.6)
	assert_eq(s.set_placement(stairs, KitDoc.floor_placement(49.95 - run * 0.5, 0.0, -90.0)), "", "setup: the stairs by the right wall")
	var room: Dictionary = s.doc["environment"]["room"]
	assert_near(float(room["width"]), 99.9, 1e-5, "setup: the hall as it was")
	var copies := s.duplicate_items(PackedStringArray([stairs]))
	assert_eq(copies.size(), 1, "copied")
	if copies.size() != 1:
		return
	var p: Dictionary = KitDoc.find_item(s.doc, copies[0])["placement"]
	var first := 49.95 - run * 0.5 + 0.25
	assert_true(absf(float(p["x"]) - first) > 1e-3 or absf(float(p["z"])) > 1e-3, "setup: moved off its first spot: %s" % p)
	var side := 0.0
	for t: Dictionary in s.doc["environment"]["surface"]:
		side = maxf(side, maxf(-float(t["x0"]), float(t["x1"])))
	assert_true(2.0 * side < most - 1e-3, "setup: where it went needs less than all 100 m: %s" % (2.0 * side))
	room = s.doc["environment"]["room"]
	assert_near(float(room["width"]), maxf(99.9, 2.0 * side), 1e-5, "the hall as wide as where the copy is needs")
	assert_eq(RoomFit.outside_ids(s.doc, KitWorld.compute(s.doc)), PackedStringArray(), "everything in the hall")


func test_room_model_reads_deck_tops() -> void:
	var s := _metric()
	s.set_setting("environment.room.enabled", true)
	s.set_setting("environment.stage.top", "carpet")
	var patch := func(material: String, area: float, what: String) -> void:
		var room: Dictionary = s.doc["environment"]["room"]
		var whole := float(room["width"]) * float(room["length"])
		var floor_alpha := AcousticMaterials.alpha(room["materials"]["floor"])
		var alpha := AcousticMaterials.alpha(material)
		var got: PackedFloat64Array = RoomModel.build(s.doc, KitWorld.compute(s.doc))["surfaces"]["floor"]["absorption"]
		for band in got.size():
			assert_near(got[band], floor_alpha[band] * (whole - area) + alpha[band] * area, 1e-6, "%s: band %d" % [what, band])
	patch.call("carpet", 48.0, "a carpet top")
	s.set_setting("environment.stage.top", "black")
	patch.call(RoomModel.STAGE_TOP, 48.0, "a black top")
	_add_thrust(s)
	patch.call(RoomModel.STAGE_TOP, 52.0, "with the thrust")
	var model := RoomModel.build(s.doc, KitWorld.compute(s.doc))
	assert_near((model["listeners"][0]["pos"] as Vector3).z, -5.0 - RoomModel.FRONT_ROW, 1e-9, "the front row before the thrust")


func test_room_fit_names_the_pa_wing() -> void:
	var s := _metric()
	s.set_setting("environment.room.enabled", true)
	s.set_setting("environment.stage.wings", true)
	var wings := StageSurface.outline(s.doc["environment"], ["the PA wing"])
	assert_near(wings.position.x, -6.0, 1e-6, "setup: the left wing reaches x -6")
	var doc: Dictionary = s.doc.duplicate(true)
	var snare := PartRegistry.get_type("snare_drum")
	doc["items"].append({"id": "snare", "type": "snare_drum", "params": snare.defaults(),
		"placement": KitDoc.floor_placement(-5.0, -2.0), "locked": false})
	var world := KitWorld.compute(doc)
	assert_near((world["xforms"]["snare"] as Transform3D).origin.y, 0.6, 1e-6, "setup: on the wing's top")
	assert_eq(RoomFit.blocked_by(doc, world, "snare"), "", "standing on the wing")
	world["xforms"]["snare"] = Transform3D(Basis.IDENTITY, Vector3(-5.0, 0.1, -2.0))
	assert_eq(RoomFit.blocked_by(doc, world, "snare"), "the PA wing", "inside its box")
	# A panel low on the left wall, beside the wing against it.
	var panel := s.add_item("wall_panel", KitDoc.surface_placement("left", 5.0, 1.5), {"size": "60x60"})
	assert_true(panel != "", "setup: a panel above the wing")
	assert_true(s.set_placement(panel, KitDoc.surface_placement("left", 5.0, 0.4)).contains("would go through the PA wing."),
		"a panel can't go into the wing")


func test_back_wall_panels_stay_above_the_highest_deck() -> void:
	var s := _metric()
	s.set_setting("environment.room.enabled", true)
	s.set_setting("environment.riser.enabled", true)
	s.set_setting("environment.riser.depth", 2.0)
	s.set_setting("environment.riser.height", 0.8)
	s.set_setting("environment.riser.z", 2.0)
	var env: Dictionary = s.doc["environment"]
	var riser := StageSurface.outline(env, ["the riser"])
	assert_near(riser.end.z, 3.0, 1e-6, "setup: the riser against the stage's back edge")
	assert_near(riser.size.y, 1.4, 1e-6, "setup: its top 1.4 m up")
	var size := Vector2(0.6, 0.6)
	var v := RoomRules.clamp_panel(env, "back", size, Vector2(6.0, 0.0)).y
	assert_true(v - size.y * 0.5 >= 0.6 + 0.8 - 1e-9, "the panel's bottom above the riser: %s" % v)
	assert_near(v, 1.7, 1e-6)
	var panel := s.add_item("wall_panel", KitDoc.surface_placement("back", 6.0, 0.5), {"size": "60x60"})
	assert_true(panel != "", "setup: a panel")
	assert_near(float(KitDoc.find_item(s.doc, panel)["placement"]["v"]), 1.7, 1e-6, "a panel added low goes above it")
	# The riser raised: the panel goes up with it.
	s.set_setting("environment.riser.height", 0.5)
	s.set_setting("environment.stage.height", 1.2)
	assert_near(float(KitDoc.find_item(s.doc, panel)["placement"]["v"]), 1.2 + 0.5 + 0.3, 1e-6, "above the riser on the higher stage")


## When the hall's walls stop a stage width or depth slider, a notice says
## why and what to do, once a drag (a slider held past the walls sends a
## value on every move), and once for a value typed in. The slider still
## stops there: the hall stays as it was. A size inside the hall, or with
## the walls off, has no notice.
func test_a_stage_slider_stopped_by_the_walls_says_so() -> void:
	const STOPS := "The stage stops at the hall's walls. Widen the hall on the Room tab."
	var s := _metric()
	s.set_setting("environment.room.enabled", true)
	var notices := []
	s.notice.connect(func(t: String) -> void: notices.append(t))
	s.set_setting("environment.stage.width", 16.0)
	assert_eq(s.doc["environment"]["stage"]["width"], 10.0, "setup: the widest stage with stairs in the 12 m hall")
	assert_eq(notices, [STOPS], "a value typed in: told once")
	s.begin_gesture()
	for w in [11.0, 12.0, 13.0, 14.0]:
		s.set_setting("environment.stage.width", w)
	s.end_gesture()
	assert_eq(notices, [STOPS, STOPS], "a drag held past the walls: told once")
	s.set_setting("environment.room.length", 10.0)
	assert_eq(notices.size(), 2, "setup: a 10 m long hall, nothing to say")
	s.begin_gesture()
	s.set_setting("environment.stage.depth", 12.0)
	s.set_setting("environment.stage.depth", 14.0)
	s.end_gesture()
	assert_eq(notices.size(), 3, "the depth slider too: %s" % [notices])
	assert_eq(s.doc["environment"]["stage"]["depth"], 8.0, "stopped short of the audience floor")
	assert_eq([s.doc["environment"]["room"]["width"], s.doc["environment"]["room"]["length"]], [12.0, 10.0], "the hall stays as it was")
	notices.clear()
	s.set_setting("environment.stage.width", 6.0)
	assert_eq(notices, [], "a stage inside the hall: nothing to say")
	s.set_setting("environment.room.enabled", false)
	s.set_setting("environment.stage.width", 16.0)
	assert_eq([s.doc["environment"]["stage"]["width"], notices], [16.0, []], "no walls, no stop")


## Beyond the brief: with the walls on, the stage slider leaves the hall room
## for the stairs beside the stage, so a slider dragged on never pushes the
## hall wider step by step.
func test_a_stage_slider_leaves_room_for_the_stairs() -> void:
	var s := _metric()
	s.set_setting("environment.room.enabled", true)
	var room: Dictionary = s.doc["environment"]["room"]
	assert_eq(room["width"], 12.0, "setup: a 12 m hall")
	for i in 3:
		s.set_setting("environment.stage.width", 20.0)
	var env: Dictionary = s.doc["environment"]
	assert_eq(env["stage"]["width"], 10.0, "10 m of decks with 0.56 m of stairs at one side fit in a 12 m hall centred on them")
	assert_eq(env["room"]["width"], 12.0, "the hall stays as it was")
	var outline := StageSurface.outline(env)
	assert_true(-outline.position.x <= 6.0 + 1e-9 and outline.end.x <= 6.0 + 1e-9, "the stairs inside the hall")
	s.set_setting("environment.stage.stairs", false)
	s.set_setting("environment.stage.width", 20.0)
	assert_eq(s.doc["environment"]["stage"]["width"], 12.0, "with no stairs the decks reach the walls")
