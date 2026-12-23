extends TestCase
## The tip about where the kit stands in a practice room, and its fix
## (ArrangementRoom). The Rock 5-piece, walls on, in a cm kit. Spots are
## named by the drummer's head: metres from the front wall (length) and from
## the left wall (width).


func _store(length: float, width: float) -> KitStore:
	var s := KitStore.new(StarterKits.build("Rock 5-piece"))
	s.set_setting("units", "cm")
	s.set_setting("environment.room.enabled", true)
	s.set_setting("environment.room.length", length)
	s.set_setting("environment.room.width", width)
	return s


func _measured(s: KitStore) -> Dictionary:
	return Arrangement.measure(s.doc, KitWorld.compute(s.doc))


func _eye(s: KitStore) -> Vector3:
	return _measured(s)["body"]["eye"]


## Stands the head `front` metres from the front wall and `left` from the left
## wall (to the whole cm, as the settings are).
func _stand(s: KitStore, front: float, left: float) -> void:
	var eye := _eye(s)
	var length: float = s.doc["environment"]["room"]["length"]
	s.set_setting("environment.room.from_back", snappedf(eye.z - front + length - RoomGeometry.DRUMMER_SPOT.y, 0.01))
	s.set_setting("environment.room.from_left", snappedf(left - eye.x + RoomGeometry.DRUMMER_SPOT.x, 0.01))
	assert_near(_head(s).x, left, 0.006, "head from the left wall")
	assert_near(_head(s).y, front, 0.006, "head from the front wall")


## (from the left wall, from the front wall), in metres.
func _head(s: KitStore) -> Vector2:
	var lo := RoomGeometry.bounds(s.doc["environment"]).position
	var eye := _eye(s)
	return Vector2(eye.x - lo.x, eye.z - lo.z)


## {"left", "right", "front", "back"}: how far kit_extent is from each wall.
func _gaps(s: KitStore) -> Dictionary:
	var room := RoomGeometry.bounds(s.doc["environment"])
	var kit := ArrangementRoom.kit_extent(s.doc, KitWorld.compute(s.doc))
	return {
		"left": kit.position.x - room.position.x, "right": room.end.x - kit.end.x,
		"front": kit.position.y - room.position.z, "back": room.end.z - kit.end.y,
	}


## The tip, checked: it comes without its Fix (the fix round checks its
## changes), and its changes, whole centimetres, pass the store's checks and
## so become its fix.
func _tip(s: KitStore) -> Dictionary:
	var world := KitWorld.compute(s.doc)
	var measured := Arrangement.measure(s.doc, world)
	var tip := ArrangementRoom.tip(s.doc, world, measured)
	if not tip.is_empty():
		assert_eq(tip["fix"], [], "no Fix until the fix round")
		assert_eq(s.check_changes(tip["changes"]), "", "the changes are clean")
		assert_eq(ArrangementFix.find(s, world, measured, tip), tip["changes"], "the fix round makes them the fix")
		for change in tip["changes"]:
			assert_near(float(change["value"]) * 100.0, roundf(float(change["value"]) * 100.0), 1e-6, "whole cm")
	return tip


func _settings(tip: Dictionary) -> Array:
	return tip["changes"].map(func(c: Dictionary) -> String: return c["setting"])


func test_kit_in_the_middle_gets_the_low_notes_tip() -> void:
	var s := _store(6.0, 4.0)
	_stand(s, 3.0, 2.0)
	var tip := _tip(s)
	if tip.is_empty():
		fail("no tip")
		return
	assert_eq(tip["kind"], "room")
	assert_eq(tip["ids"], PackedStringArray())
	assert_eq(tip["rank"], 0.0)
	assert_true(tip["text"].begins_with("Move the kit "), tip["text"])
	assert_true(tip["text"].ends_with(": in the middle of the room the low notes build up."), tip["text"])
	assert_eq(s.apply_changes(tip["changes"]), "")
	var head := _head(s)
	assert_true(absf(head.y - 0.38 * 6.0) <= 0.01 or absf(head.y - 0.62 * 6.0) <= 0.01, "length %s" % head.y)
	assert_true(head.x / 4.0 < 0.45 or head.x / 4.0 > 0.55, "width %s" % head.x)
	assert_eq(_tip(s), {}, "no tip chases the fix")


func test_kit_against_a_wall_gets_the_boom_tip() -> void:
	var s := _store(6.0, 5.0)
	_stand(s, 3.0, 2.0)
	var kit := ArrangementRoom.kit_extent(s.doc, KitWorld.compute(s.doc))
	s.set_setting("environment.room.from_back", kit.end.y + 0.2 - RoomGeometry.DRUMMER_SPOT.y)
	assert_near(_gaps(s)["back"], 0.2)
	var at := _head(s)
	assert_true(at.y / 6.0 > 0.55 and at.x / 5.0 < 0.45, "no middle rule broken: %s" % at)
	var tip := _tip(s)
	if tip.is_empty():
		fail("no tip")
		return
	assert_true(tip["text"].ends_with(": right against a wall the low notes boom."), tip["text"])
	assert_true(tip["text"].contains("toward the front wall"), tip["text"])
	assert_eq(s.apply_changes(tip["changes"]), "")
	var gaps := _gaps(s)
	for wall in gaps:
		assert_true(gaps[wall] >= 0.5, "%s wall %s" % [wall, gaps[wall]])
	assert_eq(_tip(s), {}, "no tip chases the fix")


func test_the_middle_wins_the_reason() -> void:
	var s := _store(6.0, 5.0)
	_stand(s, 3.0, 0.9)
	assert_true(_gaps(s)["left"] < 0.5, "also against the left wall")
	var tip := _tip(s)
	assert_true(String(tip.get("text", "")).ends_with("in the middle of the room the low notes build up."), str(tip))


func test_direction_words() -> void:
	# Length 4 m: 52 % goes to 62 %, 40 cm toward the back wall (from_back
	# falls). Width 5 m: 54 % goes to 56 %, 10 cm to the right (from_left rises).
	var s := _store(4.0, 5.0)
	_stand(s, 2.08, 2.7)
	var before: Dictionary = s.doc["environment"]["room"].duplicate()
	var tip := _tip(s)
	if tip.is_empty():
		fail("no tip")
		return
	assert_eq(tip["text"], "Move the kit 40 cm toward the back wall and 10 cm to the right: in the middle of the room the low notes build up.")
	assert_eq(_settings(tip), ["environment.room.from_back", "environment.room.from_left"])
	assert_near(tip["changes"][0]["value"], before["from_back"] - 0.4)
	assert_near(tip["changes"][1]["value"], before["from_left"] + 0.1)

	# The other way on both, in a 6 m room (the kit reaches too far ahead of
	# the head for 38 % of 4 m): 48 % goes to 38 %, 46 % to 44 %.
	s = _store(6.0, 5.0)
	_stand(s, 2.88, 2.3)
	tip = _tip(s)
	assert_eq(tip.get("text", ""), "Move the kit 60 cm toward the front wall and 10 cm to the left: in the middle of the room the low notes build up.")


func test_distances_follow_an_inch_kit() -> void:
	var s := _store(4.0, 5.0)
	_stand(s, 2.08, 2.7)
	s.set_setting("units", "in")
	assert_true(String(_tip(s).get("text", "")).begins_with("Move the kit 1 ft 4 in toward the back wall and 4 in to the right: "), str(_tip(s)))


func test_a_move_under_3_cm_is_left_out() -> void:
	# The length is in the middle; across, only the kit's 49 cm from the left
	# wall is wrong, by too little to be worth a move.
	var s := _store(4.0, 5.0)
	_stand(s, 2.08, 2.0)
	var kit := ArrangementRoom.kit_extent(s.doc, KitWorld.compute(s.doc))
	s.set_setting("environment.room.from_left", snappedf(0.49 - kit.position.x, 0.01))
	assert_near(_gaps(s)["left"], 0.49, 0.006)
	assert_true(_head(s).x / 5.0 < 0.45, "width not in the middle: %s" % _head(s))
	var tip := _tip(s)
	if tip.is_empty():
		fail("no tip")
		return
	assert_false(String(tip["text"]).contains(" and "), tip["text"])
	assert_eq(_settings(tip), ["environment.room.from_back"])

	# Too close to the back wall by 1 cm and nothing else: no tip.
	s = _store(6.0, 5.0)
	_stand(s, 3.0, 2.0)
	s.set_setting("environment.room.from_back", snappedf(kit.end.y + 0.49 - RoomGeometry.DRUMMER_SPOT.y, 0.01))
	assert_near(_gaps(s)["back"], 0.49, 0.006)
	assert_eq(_tip(s), {})


func test_no_tip_with_walls_off_or_on_a_stage() -> void:
	var s := _store(6.0, 4.0)
	_stand(s, 3.0, 2.0)
	assert_false(_tip(s).is_empty(), "the same spot has a tip with walls on")
	s.set_setting("environment.room.enabled", false)
	assert_eq(_tip(s), {}, "walls off")

	s.set_setting("environment.room.enabled", true)
	s.set_setting("environment.mode", "stage")
	# The head in the middle of the hall too.
	s.set_setting("environment.room.from_back", _eye(s).z + float(s.doc["environment"]["room"]["length"]) * 0.5)
	assert_true(RoomGeometry.enabled(s.doc["environment"]))
	assert_eq(_tip(s), {}, "stage")


func test_no_tip_without_a_throne() -> void:
	var s := _store(6.0, 4.0)
	_stand(s, 3.0, 2.0)
	var world := KitWorld.compute(s.doc)
	assert_eq(ArrangementRoom.tip(s.doc, world, {}), {})


func test_no_tip_when_the_room_is_too_small() -> void:
	var s := _store(2.0, 2.0)
	_stand(s, 1.0, 1.0)
	var kit := ArrangementRoom.kit_extent(s.doc, KitWorld.compute(s.doc))
	assert_true(kit.size.x > 1.0 or kit.size.y > 1.0, "the kit leaves no 50 cm gaps: %s" % kit)
	assert_eq(_tip(s), {})


func test_good_spot_gets_no_tip() -> void:
	var s := _store(6.0, 5.0)
	_stand(s, 0.38 * 6.0, 0.44 * 5.0)
	var gaps := _gaps(s)
	for wall in gaps:
		assert_true(gaps[wall] >= 0.5, "%s wall %s" % [wall, gaps[wall]])
	assert_eq(_tip(s), {})


func test_room_fix_is_one_undo_step() -> void:
	var s := _store(4.0, 5.0)
	_stand(s, 2.08, 2.7)
	var room: Dictionary = s.doc["environment"]["room"].duplicate()
	var tip := _tip(s)
	assert_eq(tip.get("changes", []).size(), 2)
	assert_eq(s.apply_changes(tip.get("changes", [])), "")
	assert_true(s.doc["environment"]["room"]["from_back"] != room["from_back"])
	assert_true(s.doc["environment"]["room"]["from_left"] != room["from_left"])
	assert_true(s.undo())
	assert_eq(s.doc["environment"]["room"]["from_back"], room["from_back"])
	assert_eq(s.doc["environment"]["room"]["from_left"], room["from_left"])


func test_kit_extent_is_the_kit_alone() -> void:
	var s := _store(6.0, 5.0)
	var kit := ArrangementRoom.kit_extent(s.doc, KitWorld.compute(s.doc))
	assert_true(kit.size.x > 1.0 and kit.size.y > 0.8, "a whole kit: %s" % kit)
	assert_true(kit.has_point(Vector2(_eye(s).x, _eye(s).z)), "round the drummer")
	var count: int = s.doc["items"].size()
	assert_true(s.add_item("drum_rug", KitDoc.floor_placement(1.5, 0.0, 0.0)) != "")
	assert_true(s.add_item("wall_panel", {"kind": "surface", "surface": "front", "u": 1.0, "v": 1.0}) != "")
	assert_eq(s.doc["items"].size(), count + 2)
	assert_eq(ArrangementRoom.kit_extent(s.doc, KitWorld.compute(s.doc)), kit)


## A move the store refuses (here it would put the rug, which the kit's
## outline leaves out, through the back wall) still shows, as advice: the
## fix round finds no fix for it.
func test_a_refused_move_is_advice() -> void:
	var s := _store(4.0, 5.0)
	_stand(s, 2.08, 2.7)
	var room := RoomGeometry.bounds(s.doc["environment"])
	var eye := _eye(s)
	var rug := s.add_item("drum_rug", KitDoc.floor_placement(eye.x, room.end.z - 0.1 - 0.5, 0.0), {"width": 100.0, "depth": 100.0})
	assert_true(rug != "", "setup: a rug")
	var world := KitWorld.compute(s.doc)
	assert_eq(RoomFit.outside_ids(s.doc, world), PackedStringArray(), "setup: the rug is inside")
	var measured := Arrangement.measure(s.doc, world)
	var tip := ArrangementRoom.tip(s.doc, world, measured)
	if tip.is_empty():
		fail("no tip")
		return
	assert_eq(tip["text"], "Move the kit 40 cm toward the back wall and 10 cm to the right: in the middle of the room the low notes build up.")
	assert_eq(tip["fix"], [])
	assert_true(s.check_changes(tip["changes"]).contains("the back wall"), s.check_changes(tip["changes"]))
	assert_eq(ArrangementFix.find(s, world, measured, tip), [], "advice, no Fix")


## Measuring, the piece tips and the room tip on an edit frame, for the big
## Metal kit and the Rock kit with the walls on and a room tip showing: 2 ms
## at the reference speed, best of up to 7. Each frame has a new copy of the
## kit, as an edit makes.
func test_the_tips_with_the_room_are_fast() -> void:
	for name in ["Metal double-kick", "Rock 5-piece"]:
		var s := KitStore.new(StarterKits.build(name))
		s.set_setting("environment.room.enabled", true)
		s.set_setting("environment.room.length", 7.0)
		s.set_setting("environment.room.width", 6.0)
		_stand(s, 3.5, 3.0)
		var frames := []
		for i in 7:
			var doc: Dictionary = s.doc.duplicate(true)
			frames.append([doc, KitWorld.compute(doc)])
		assert_false(ArrangementRoom.tip(frames[0][0], frames[0][1], Arrangement.measure(frames[0][0], frames[0][1])).is_empty(), "setup: %s has a room tip" % name)
		var at := [0]
		var work := func() -> void:
			var f: Array = frames[at[0] % frames.size()]
			at[0] += 1
			var m := Arrangement.measure(f[0], f[1])
			Arrangement.tips(f[0], f[1], m)
			ArrangementRoom.tip(f[0], f[1], m)
		var best := INF
		var runs := 0
		while runs < 3 or (best >= 2.0 and runs < 7):
			best = minf(best, KitStats.timed(work))
			runs += 1
		assert_true(best < 2.0, "%s: %.2f ms at the reference speed (budget 2, best of %d)" % [name, best, runs])
