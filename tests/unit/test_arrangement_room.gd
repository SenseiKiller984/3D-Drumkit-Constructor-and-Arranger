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


## The tip, checked: a fix, when there is one, passes the store's checks.
func _tip(s: KitStore) -> Dictionary:
	var world := KitWorld.compute(s.doc)
	var tip := ArrangementRoom.tip(s.doc, world, Arrangement.measure(s.doc, world))
	if not tip.is_empty():
		assert_eq(s.check_changes(tip["fix"]), "", "the fix is clean")
		for change in tip["fix"]:
			assert_near(float(change["value"]) * 100.0, roundf(float(change["value"]) * 100.0), 1e-6, "whole cm")
	return tip


func _settings(tip: Dictionary) -> Array:
	return tip["fix"].map(func(c: Dictionary) -> String: return c["setting"])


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
	assert_eq(s.apply_changes(tip["fix"]), "")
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
	assert_eq(s.apply_changes(tip["fix"]), "")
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
	assert_near(tip["fix"][0]["value"], before["from_back"] - 0.4)
	assert_near(tip["fix"][1]["value"], before["from_left"] + 0.1)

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
	assert_eq(tip.get("fix", []).size(), 2)
	assert_eq(s.apply_changes(tip.get("fix", [])), "")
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
