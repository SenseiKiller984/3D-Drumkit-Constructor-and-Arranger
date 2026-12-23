extends TestCase
## Arrangement measuring: every playable piece against the zones of the
## drummer on the first throne.


func _m(doc: Dictionary) -> Dictionary:
	return Arrangement.measure(doc, KitWorld.compute(doc))


func _first_of_type(doc: Dictionary, type_id: String) -> Dictionary:
	for it in doc["items"]:
		if it["type"] == type_id:
			return it
	fail("no %s" % type_id)
	return {}


## The floor item that carries the first piece of `type_id`.
func _stand_of(doc: Dictionary, type_id: String) -> Dictionary:
	var it := _first_of_type(doc, type_id)
	while not it.is_empty() and it["placement"]["kind"] == "mount":
		it = KitDoc.find_item(doc, it["placement"]["parent"])
	return it


func _entry_of(measured: Dictionary, type_id: String) -> Dictionary:
	for e in measured["pieces"]:
		if e["type"] == type_id:
			return e
	fail("no entry for %s" % type_id)
	return {}


func _index_in(list: Array, id: String) -> int:
	for i in list.size():
		if list[i]["id"] == id:
			return i
	fail("%s not listed" % id)
	return -1


## Turns the snare's stand so that its head leans 30° straight away from the
## drummer.
func _tilt_snare_away(doc: Dictionary) -> void:
	var m := _m(doc)
	var snare := _entry_of(m, "snare_drum")
	var mid: Vector3 = (m["body"]["shoulder_l"] + m["body"]["shoulder_r"]) * 0.5
	var stand := _stand_of(doc, "snare_drum")
	stand["placement"]["rot_y"] = 0.0
	stand["params"]["tilt"] = 30.0
	stand["params"]["tilt_direction"] = rad_to_deg(atan2(snare["centre"].x - mid.x, snare["centre"].z - mid.z))


func test_zones_follow_importance() -> void:
	var doc := StarterKits.build("Rock 5-piece")
	var m := _m(doc)
	var reach: float = m["body"]["hand_reach"]
	var ride := _entry_of(m, "ride_cymbal")
	assert_near(ride["zone"], 0.90 * reach, 1e-6)
	assert_near(_entry_of(m, "snare_drum")["zone"], 0.75 * reach, 1e-6)
	_first_of_type(doc, "ride_cymbal")["importance"] = "rarely"
	ride = _entry_of(_m(doc), "ride_cymbal")
	assert_near(ride["zone"], 1.15 * reach, 1e-6)
	assert_eq(ride["importance"], "rarely")


func test_entries_hold_every_key() -> void:
	var doc := StarterKits.build("Rock 5-piece")
	var m := _m(doc)
	var e := _entry_of(m, "snare_drum")
	for key in ["id", "type", "label", "importance", "limb", "centre", "local", "dx", "side",
			"dist", "zone", "over", "behind", "behind_by", "low", "low_by", "past_reach", "warned",
			"height_off", "angle_away", "angle_off", "effort"]:
		assert_true(e.has(key), key)
	assert_eq(Arrangement.entry(m, e["id"]), e)
	assert_eq(Arrangement.entry(m, "nothing"), {})
	assert_true(String(e["label"]).begins_with("Snare"), e["label"])
	assert_near(e["over"], maxf(0.0, e["dist"] - e["zone"]), 1e-9)


func test_starter_kits_cost_little_effort() -> void:
	for name in StarterKits.names():
		var total := Arrangement.effort(_m(StarterKits.build(name)))
		assert_true(total < 10.0, "%s: %.2f" % [name, total])


func test_far_ride_costs_weight_times_cm() -> void:
	var doc := StarterKits.build("Rock 5-piece")
	var before := _m(doc)
	var ride := _entry_of(before, "ride_cymbal")
	assert_near(ride["effort"], 0.0, 1e-6, "setup: the ride starts in its zone")
	var body: Dictionary = before["body"]
	var mid: Vector3 = (body["shoulder_l"] + body["shoulder_r"]) * 0.5
	var away := Vector2(ride["centre"].x - mid.x, ride["centre"].z - mid.z).normalized() * 0.4
	var stand := _stand_of(doc, "ride_cymbal")
	stand["placement"]["x"] += away.x
	stand["placement"]["z"] += away.y
	var after := _m(doc)
	var far := _entry_of(after, "ride_cymbal")
	assert_true(far["over"] > 0.1, "setup: over %.3f" % far["over"])
	assert_near(far["height_off"], 0.0, 1e-6)
	assert_near(far["angle_off"], 0.0, 1e-6)
	assert_near(far["effort"], 2.0 * far["over"] * 100.0, 1e-4)
	assert_near(Arrangement.effort(after) - Arrangement.effort(before), far["effort"], 1e-4)


func test_sides_from_the_snare() -> void:
	var m := _m(StarterKits.build("Rock 5-piece"))
	assert_near(m["line_x"], _entry_of(m, "snare_drum")["local"].x, 1e-6)
	assert_eq(_entry_of(m, "hihat_cymbals")["side"], "left")
	assert_eq(_entry_of(m, "floor_tom")["side"], "right")
	assert_eq(_entry_of(m, "snare_drum")["side"], "middle")
	assert_near(_entry_of(m, "snare_drum")["dx"], 0.0, 1e-6)


func test_no_snare_uses_the_throne_line() -> void:
	var b := KitBuilder.new()
	b.on_floor("throne", 0, 35)
	b.on_floor("conga", 40, -10)
	var m := _m(b.doc("Conga"))
	assert_near(m["line_x"], 0.0, 1e-9)
	assert_eq(_entry_of(m, "conga")["side"], "right")


func test_height_band_only_for_every_bar_and_often() -> void:
	var doc := StarterKits.build("Rock 5-piece")
	_stand_of(doc, "snare_drum")["params"]["height"] = 45.0
	var m := _m(doc)
	var snare := _entry_of(m, "snare_drum")
	var elbow: float = m["body"]["shoulder_l"].y - m["body"]["upper_arm"]
	assert_true(snare["height_off"] < 0.0, "too low: %.3f" % snare["height_off"])
	assert_near(snare["height_off"], snare["centre"].y - (elbow - 0.15), 1e-6)
	_first_of_type(doc, "snare_drum")["importance"] = "sometimes"
	assert_eq(_entry_of(_m(doc), "snare_drum")["height_off"], 0.0)


func test_a_high_cymbal_is_capped_above_the_shoulder() -> void:
	var doc := StarterKits.build("Rock 5-piece")
	_stand_of(doc, "ride_cymbal")["params"]["height"] = 160.0
	var m := _m(doc)
	var ride := _entry_of(m, "ride_cymbal")
	assert_true(ride["height_off"] > 0.0, "too high: %.3f" % ride["height_off"])
	assert_near(ride["height_off"], ride["centre"].y - (m["body"]["shoulder_l"].y + 0.25), 1e-6)


func test_angle_away_sign() -> void:
	var doc := StarterKits.build("Rock 5-piece")
	var tom := _entry_of(_m(doc), "rack_tom")
	assert_true(tom["angle_away"] < 0.0, "tilts toward: %.1f" % tom["angle_away"])
	assert_eq(tom["angle_off"], 0.0)
	_tilt_snare_away(doc)
	var snare = _entry_of(_m(doc), "snare_drum")
	assert_near(snare["angle_away"], 30.0, 0.5)
	assert_near(snare["angle_off"], snare["angle_away"] - 25.0, 1e-6)
	assert_near(snare["effort"], 4.0 * (snare["over"] * 100.0 + absf(snare["height_off"]) * 100.0 + snare["angle_off"] * 0.5), 1e-4)
	_first_of_type(doc, "snare_drum")["importance"] = "rarely"
	snare = _entry_of(_m(doc), "snare_drum")
	assert_eq(snare["angle_off"], 0.0)
	assert_near(snare["angle_away"], 30.0, 0.5)


func test_feet_use_the_foot_rule() -> void:
	var doc := StarterKits.build("Rock 5-piece")
	for value in Importance.VALUES:
		_first_of_type(doc, "kick_pedal")["importance"] = value
		var m := _m(doc)
		var pedal := _entry_of(m, "kick_pedal")
		assert_eq(pedal["limb"], "foot")
		assert_near(pedal["zone"], m["body"]["foot_reach"], 1e-6, value)
		assert_near(pedal["over"], maxf(0.0, pedal["dist"] - pedal["zone"]), 1e-9)
		assert_eq(pedal["height_off"], 0.0)
		assert_eq(pedal["angle_off"], 0.0)
		assert_eq(pedal["behind"], 0.0, "in front of the hip")
		assert_true(pedal["behind_by"] < 0.0, "by %.3f" % pedal["behind_by"])
		assert_eq(pedal["warned"], false)


func test_no_throne_no_measure() -> void:
	var doc := StarterKits.build("Rock 5-piece")
	doc["items"] = doc["items"].filter(func(it: Dictionary) -> bool: return it["type"] != "throne")
	var m := _m(doc)
	assert_eq(m, {})
	assert_eq(Arrangement.effort(m), 0.0)
	assert_eq(Arrangement.entry(m, "x"), {})
	assert_eq(Arrangement.pieces_in_order(m).size(), 0)


func test_pieces_in_order() -> void:
	var doc := StarterKits.build("Rock 5-piece")
	var m := _m(doc)
	var list := Arrangement.pieces_in_order(m)
	assert_eq(list.size(), m["pieces"].size())
	for i in range(1, list.size()):
		var a := Arrangement.entry(m, list[i - 1]["id"])
		var b := Arrangement.entry(m, list[i]["id"])
		if a["side"] == b["side"]:
			assert_true(a["dist"] <= b["dist"], "%s before %s" % [a["label"], b["label"]])
	assert_eq(list[0].keys(), ["id", "label", "importance"])
	var hihat := _index_in(list, _first_of_type(doc, "hihat_cymbals")["id"])
	var snare := _index_in(list, _first_of_type(doc, "snare_drum")["id"])
	var floor_tom := _index_in(list, _first_of_type(doc, "floor_tom")["id"])
	var ride := _index_in(list, _first_of_type(doc, "ride_cymbal")["id"])
	assert_true(hihat < snare, "left before middle")
	assert_true(snare < ride, "middle before right")
	# The near edge of the 20" ride is closer than the floor tom's head.
	assert_true(ride < floor_tom, "nearer first on the right")


func test_turning_the_whole_kit_changes_nothing() -> void:
	var doc := StarterKits.build("Rock 5-piece")
	_stand_of(doc, "snare_drum")["params"]["height"] = 45.0
	_stand_of(doc, "ride_cymbal")["placement"]["x"] += 0.3
	_tilt_snare_away(doc)
	var before := _m(doc)
	assert_true(_entry_of(before, "snare_drum")["angle_off"] > 0.0, "setup: an angle to compare")
	var throne: Dictionary = _first_of_type(doc, "throne")["placement"]
	var pivot := Vector3(throne["x"], 0.0, throne["z"])
	var turn := Basis(Vector3.UP, PI * 0.5)
	for it in doc["items"]:
		var p: Dictionary = it["placement"]
		if p["kind"] != "floor":
			continue
		var to := pivot + turn * (Vector3(p["x"], 0.0, p["z"]) - pivot) + Vector3(2.0, 0.0, 0.0)
		p["x"] = to.x
		p["z"] = to.z
		p["rot_y"] = float(p["rot_y"]) + 90.0
	var after := _m(doc)
	assert_eq(after["pieces"].size(), before["pieces"].size())
	for e in before["pieces"]:
		var now := Arrangement.entry(after, e["id"])
		for key in ["dist", "over", "height_off", "angle_away", "angle_off"]:
			assert_near(now[key], e[key], 1e-4, "%s %s" % [e["label"], key])
		assert_eq(now["side"], e["side"], e["label"])


func test_worst_strike_point_counts() -> void:
	var doc := StarterKits.build("Metal double-kick")
	var world := KitWorld.compute(doc)
	var m := Arrangement.measure(doc, world)
	var it := _first_of_type(doc, "tube_toms")
	var xf: Transform3D = world["xforms"][it["id"]]
	var points := PartRegistry.get_type("tube_toms").strike_points(it["params"])
	assert_true(points.size() > 1, "setup: several tubes")
	var far := 0.0
	var sum := Vector3.ZERO
	for sp in points:
		var pos: Vector3 = xf * (sp["pos"] as Vector3)
		var normal: Vector3 = (xf.basis * (sp["normal"] as Vector3)).normalized()
		sum += pos
		var near := INF
		for key in ["shoulder_l", "shoulder_r"]:
			var shoulder: Vector3 = m["body"][key]
			near = minf(near, Reach.nearest_on_disc(pos, normal, float(sp["ring"]), shoulder).distance_to(shoulder))
		far = maxf(far, near)
	var e := Arrangement.entry(m, it["id"])
	assert_near(e["dist"], far, 1e-6)
	assert_vec_near(e["centre"], sum / points.size(), 1e-6)


func test_orphans_and_room_pieces_are_skipped() -> void:
	var doc := StarterKits.build("Rock 5-piece")
	var count: int = _m(doc)["pieces"].size()
	doc["environment"]["room"]["enabled"] = true
	var tom := PartRegistry.get_type("rack_tom")
	doc["items"].append({"id": "orphan", "type": "rack_tom", "params": tom.defaults(),
		"placement": KitDoc.mount_placement("missing", "top"), "locked": false})
	doc["items"].append({"id": "unknown", "type": "no_such_type", "params": {},
		"placement": KitDoc.floor_placement(0.0, 0.0, 0.0), "locked": false})
	doc["items"].append({"id": "panel", "type": "wall_panel", "params": PartRegistry.get_type("wall_panel").defaults(),
		"placement": KitDoc.surface_placement("left", 1.0, 1.5), "locked": false})
	var m := _m(doc)
	assert_eq(m["pieces"].size(), count)
	for id in ["orphan", "unknown", "panel"]:
		assert_eq(Arrangement.entry(m, id), {}, id)
