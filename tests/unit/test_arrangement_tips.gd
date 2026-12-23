extends TestCase
## Arrangement tips: too far, swap, height and angle, with their copy.


func _tips(doc: Dictionary) -> Array[Dictionary]:
	return Arrangement.tips(doc, KitWorld.compute(doc))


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
	return _root(doc, _first_of_type(doc, type_id))


func _root(doc: Dictionary, it: Dictionary) -> Dictionary:
	while not it.is_empty() and it["placement"]["kind"] == "mount":
		it = KitDoc.find_item(doc, it["placement"]["parent"])
	return it


## Rock without its right crash. That crash (sometimes) sits nearer than the
## ride (often), so a ride pushed out or played more would swap with it
## instead of getting a tip of its own.
func _rock_one_crash() -> Dictionary:
	var doc := StarterKits.build("Rock 5-piece")
	var right: Dictionary = doc["items"].filter(func(it: Dictionary) -> bool: return it["type"] == "crash_cymbal")[1]
	var stand := _root(doc, right)
	doc["items"].erase(right)
	doc["items"].erase(stand)
	return doc


## Moves floor item `stand` `metres` further from the drummer, along the line
## from the shoulders to piece `id` (negative brings it closer).
func _push(doc: Dictionary, stand: Dictionary, id: String, metres: float) -> void:
	var m := _m(doc)
	var mid: Vector3 = (m["body"]["shoulder_l"] + m["body"]["shoulder_r"]) * 0.5
	var centre: Vector3 = Arrangement.entry(m, id)["centre"]
	var away := Vector2(centre.x - mid.x, centre.z - mid.z).normalized() * metres
	stand["placement"]["x"] += away.x
	stand["placement"]["z"] += away.y


## Brings `stand` closer until piece `id` is within 2 cm of its zone.
func _pull_into_zone(doc: Dictionary, stand: Dictionary, id: String) -> void:
	for i in 100:
		if Arrangement.entry(_m(doc), id)["over"] < 0.02:
			return
		_push(doc, stand, id, -0.02)
	fail("%s never got into its zone" % id)


func _tip_for(list: Array[Dictionary], id: String) -> Dictionary:
	for tip in list:
		if (tip["ids"] as PackedStringArray).has(id):
			return tip
	return {}


func _of_kind(list: Array[Dictionary], kind: String) -> Array:
	return list.filter(func(tip: Dictionary) -> bool: return tip["kind"] == kind)


## Rock plus `type_id` (rarely) on its own stand at (x, z) cm, with the left
## crash played every bar and its stand 30 cm further out.
func _swap_doc(type_id: String, x_cm: float, z_cm: float) -> Dictionary:
	var doc := StarterKits.build("Rock 5-piece")
	var crash := _first_of_type(doc, "crash_cymbal")
	crash["importance"] = "every_bar"
	_push(doc, _root(doc, crash), crash["id"], 0.3)
	var b := KitBuilder.new()
	if type_id == "splash_cymbal":
		var stand := b.on_floor("boom_cymbal_stand", x_cm, z_cm, 0, {"height": 80.0})
		var c := Cymbal.from_kind("splash", {})
		b.on(stand, "top", c[0], c[1])
	else:
		var stand := b.on_floor("percussion_stand", x_cm, z_cm, 0, {"height": 80.0})
		b.on(stand, "post", type_id)
	doc["items"].append_array(b.doc("")["items"])
	return doc


func test_starter_kits_need_few_tips() -> void:
	for name in StarterKits.names():
		var doc := StarterKits.build(name)
		var list := _tips(doc)
		assert_true(list.size() <= 1, "%s: %d tips %s" % [name, list.size(), list.map(func(t: Dictionary) -> String: return t["text"])])
		for tip in list:
			assert_false(tip["kind"] == "too_far" and Importance.of(doc, KitDoc.find_item(doc, tip["ids"][0])) == "every_bar", name)


func test_too_far_copy() -> void:
	for units in ["in", "cm"]:
		var doc := _rock_one_crash()
		doc["units"] = units
		var id: String = _first_of_type(doc, "ride_cymbal")["id"]
		_push(doc, _stand_of(doc, "ride_cymbal"), id, 0.4)
		var m := _m(doc)
		var e := Arrangement.entry(m, id)
		var list := _tips(doc)
		var found := _of_kind(list, "too_far")
		assert_eq(found.size(), 1, units)
		var tip: Dictionary = found[0]
		assert_eq(tip.keys(), ["kind", "ids", "text", "rank", "locked", "fix"])
		assert_eq(tip["ids"], PackedStringArray([id]))
		assert_eq(tip["text"], "%s: you play it often, and it's %s past easy reach." % [e["label"], Units.format_short(e["over"], units)])
		assert_true(String(tip["text"]).contains(" %s past" % ("cm" if units == "cm" else "in")), tip["text"])
		assert_near(tip["rank"], 2.0 * e["over"] * 100.0, 1e-4)
		assert_eq(tip["locked"], false)
		assert_eq(tip["fix"], [])


func test_small_changes_get_no_tip() -> void:
	var doc := _rock_one_crash()
	var id: String = _first_of_type(doc, "ride_cymbal")["id"]
	var stand := _stand_of(doc, "ride_cymbal")
	for i in 200:
		if Arrangement.entry(_m(doc), id)["over"] >= 0.018:
			break
		_push(doc, stand, id, 0.005)
	var over: float = Arrangement.entry(_m(doc), id)["over"]
	assert_true(over > 0.01 and over < Arrangement.MIN_CHANGE_M, "setup: over %.3f" % over)
	assert_eq(_tip_for(_tips(doc), id), {})


func test_swap_copy_and_rules() -> void:
	var doc := _swap_doc("splash_cymbal", -55, -5)
	var splash: String = _first_of_type(doc, "splash_cymbal")["id"]
	var crash: String = _first_of_type(doc, "crash_cymbal")["id"]
	var m := _m(doc)
	var s := Arrangement.entry(m, splash)
	var c := Arrangement.entry(m, crash)
	assert_eq([s["side"], c["side"]], ["left", "left"], "setup")
	assert_true(c["over"] > 0.0 and s["dist"] < c["dist"], "setup: over %.3f, %.3f < %.3f" % [c["over"], s["dist"], c["dist"]])
	var found := _of_kind(_tips(doc), "swap")
	assert_eq(found.size(), 1)
	if found.is_empty():
		return
	var tip: Dictionary = found[0]
	assert_eq(tip["ids"], PackedStringArray([splash, crash]))
	assert_eq(tip["text"], "%s: you rarely play it, but it has a better spot than the %s. Swap them." % [s["label"], c["label"]])
	var before: float = 4.0 * c["over"] + 0.25 * s["over"]
	var after: float = 4.0 * maxf(0.0, s["dist"] - c["zone"]) + 0.25 * maxf(0.0, c["dist"] - s["zone"])
	assert_near(tip["rank"], (before - after) * 100.0, 1e-4)
	assert_true(tip["rank"] >= Arrangement.MIN_SWAP_GAIN)


## Checks that `doc`'s `type_id` and left crash meet every swap condition but
## the one under test: on `side` (the crash on the left), nearer than the
## crash, the crash past its zone, and enough to gain were they alike.
func _assert_would_swap(doc: Dictionary, type_id: String, side: String) -> void:
	var m := _m(doc)
	var a := Arrangement.entry(m, _first_of_type(doc, type_id)["id"])
	var c := Arrangement.entry(m, _first_of_type(doc, "crash_cymbal")["id"])
	assert_eq([a["side"], c["side"]], [side, "left"], "setup: %s sides" % type_id)
	assert_true(a["dist"] < c["dist"], "setup: %s nearer, %.3f < %.3f" % [type_id, a["dist"], c["dist"]])
	assert_true(c["over"] > 0.0, "setup: %s, crash over %.3f" % [type_id, c["over"]])
	var w_a: float = Importance.WEIGHTS[a["importance"]]
	var w_c: float = Importance.WEIGHTS[c["importance"]]
	assert_true(w_a < w_c, "setup: %s played less" % type_id)
	var gain: float = (w_c * c["over"] + w_a * a["over"]
		- w_c * maxf(0.0, a["dist"] - c["zone"]) - w_a * maxf(0.0, c["dist"] - a["zone"])) * 100.0
	assert_true(gain >= Arrangement.MIN_SWAP_GAIN, "setup: %s gain %.2f" % [type_id, gain])


func test_no_swap_across_sides_or_kinds() -> void:
	var across := _swap_doc("splash_cymbal", 40, -5)
	_assert_would_swap(across, "splash_cymbal", "right")
	assert_eq(_of_kind(_tips(across), "swap").size(), 0)
	var kinds := _swap_doc("cowbell", -55, -5)
	_assert_would_swap(kinds, "cowbell", "left")
	assert_eq(_of_kind(_tips(kinds), "swap").size(), 0)


func test_swap_groups() -> void:
	assert_eq(Arrangement.swap_group("rack_tom"), "rack_tom")
	assert_eq(Arrangement.swap_group("floor_tom"), "floor_tom")
	for id in ["crash_cymbal", "splash_cymbal", "ride_cymbal"]:
		assert_eq(Arrangement.swap_group(id), "cymbal", id)
	assert_eq(Arrangement.swap_group("cowbell"), "percussion")
	assert_eq(Arrangement.swap_group("mesh_pad"), "mesh_pad")
	assert_eq(Arrangement.swap_group("cymbal_pad"), "cymbal_pad")
	assert_eq(Arrangement.swap_group("ride_pad"), "cymbal_pad")
	for id in ["hihat_cymbals", "clash_cymbals", "hihat_pad", "kick_pedal", "hihat_stand", "remote_hihat_pedal", "multi_pad", "no_such_type"]:
		assert_eq(Arrangement.swap_group(id), "", id)


func test_height_copy() -> void:
	var doc := StarterKits.build("Rock 5-piece")
	var snare: String = _first_of_type(doc, "snare_drum")["id"]
	var stand := _stand_of(doc, "snare_drum")
	stand["params"]["height"] = PartRegistry.get_type("snare_stand").param("height").min_value
	_pull_into_zone(doc, stand, snare)
	var e := Arrangement.entry(_m(doc), snare)
	assert_true(e["height_off"] < -Arrangement.MIN_CHANGE_M, "setup: %.3f" % e["height_off"])
	var tip := _tip_for(_tips(doc), snare)
	assert_eq(tip.get("kind"), "height")
	assert_eq(tip.get("text"), "%s: %s higher would put it at elbow height." % [e["label"], Units.format_short(-e["height_off"], "in")])
	assert_near(tip.get("rank", 0.0), 4.0 * -e["height_off"] * 100.0, 1e-4)

	# A drum that is too high. No snare stand goes that high, so say the entry is.
	var world := KitWorld.compute(doc)
	var measured := Arrangement.measure(doc, world)
	e = Arrangement.entry(measured, snare)
	e["height_off"] = 0.07
	assert_eq(_tip_for(Arrangement.tips(doc, world, measured), snare).get("text"), "%s: 3 in lower would put it at elbow height." % e["label"])

	# A cymbal only has a cap.
	doc = _rock_one_crash()
	var ride: String = _first_of_type(doc, "ride_cymbal")["id"]
	_first_of_type(doc, "ride_cymbal")["importance"] = "every_bar"
	stand = _stand_of(doc, "ride_cymbal")
	stand["params"]["height"] = 145.0
	_pull_into_zone(doc, stand, ride)
	e = Arrangement.entry(_m(doc), ride)
	assert_true(e["height_off"] > Arrangement.MIN_CHANGE_M, "setup: %.3f" % e["height_off"])
	tip = _tip_for(_tips(doc), ride)
	assert_eq(tip.get("kind"), "height")
	assert_eq(tip.get("text"), "%s: %s lower would save lifting your arm." % [e["label"], Units.format_short(e["height_off"], "in")])


func test_angle_copy() -> void:
	var doc := _rock_one_crash()
	var ride: String = _first_of_type(doc, "ride_cymbal")["id"]
	_first_of_type(doc, "ride_cymbal")["importance"] = "every_bar"
	var stand := _stand_of(doc, "ride_cymbal")
	_pull_into_zone(doc, stand, ride)
	var m := _m(doc)
	var mid: Vector3 = (m["body"]["shoulder_l"] + m["body"]["shoulder_r"]) * 0.5
	var centre: Vector3 = Arrangement.entry(m, ride)["centre"]
	stand["placement"]["rot_y"] = 0.0
	stand["params"]["tilt"] = 40.0
	# A boom stand's tilt direction turns with its boom.
	stand["params"]["tilt_direction"] = wrapf(rad_to_deg(atan2(centre.x - mid.x, centre.z - mid.z)) - stand["params"]["boom_direction"], -180.0, 180.0)
	_pull_into_zone(doc, stand, ride)
	var e := Arrangement.entry(_m(doc), ride)
	assert_true(e["angle_off"] >= 10.0, "setup: %.1f" % e["angle_off"])
	assert_true(e["height_off"] < Arrangement.MIN_CHANGE_M, "setup: height %.3f" % e["height_off"])
	var tip := _tip_for(_tips(doc), ride)
	assert_eq(tip.get("kind"), "angle")
	assert_eq(tip.get("text"), "%s: tilt it %d° toward you so the stick meets it flat." % [e["label"], roundi(e["angle_off"])])
	assert_near(tip.get("rank", 0.0), 4.0 * e["angle_off"] * Arrangement.CM_PER_DEG, 1e-4)


func test_locked_tips_are_marked() -> void:
	var doc := _rock_one_crash()
	var ride: String = _first_of_type(doc, "ride_cymbal")["id"]
	var stand := _stand_of(doc, "ride_cymbal")
	_push(doc, stand, ride, 0.4)
	assert_eq(_tip_for(_tips(doc), ride).get("locked"), false)
	stand["locked"] = true
	assert_eq(_tip_for(_tips(doc), ride).get("locked"), true, "the stand up the chain")
	stand["locked"] = false
	_first_of_type(doc, "ride_cymbal")["locked"] = true
	assert_eq(_tip_for(_tips(doc), ride).get("locked"), true, "the piece itself")
	_first_of_type(doc, "ride_cymbal")["locked"] = false
	assert_eq(_tip_for(_tips(doc), ride).get("locked"), false)


func test_locked_swap_from_either_side() -> void:
	for type_id in ["splash_cymbal", "crash_cymbal"]:
		var doc := _swap_doc("splash_cymbal", -55, -5)
		_stand_of(doc, type_id)["locked"] = true
		var found := _of_kind(_tips(doc), "swap")
		assert_eq(found.size(), 1, type_id)
		if not found.is_empty():
			assert_eq(found[0]["locked"], true, type_id)


func test_one_tip_per_piece() -> void:
	var doc := _rock_one_crash()
	var ride: String = _first_of_type(doc, "ride_cymbal")["id"]
	var stand := _stand_of(doc, "ride_cymbal")
	stand["params"]["height"] = 160.0
	_push(doc, stand, ride, 0.4)
	var e := Arrangement.entry(_m(doc), ride)
	assert_true(e["over"] > 0.1 and e["height_off"] > 0.1, "setup: far and high")
	var mine := _tips(doc).filter(func(t: Dictionary) -> bool: return t["ids"].has(ride))
	assert_eq(mine.size(), 1)
	assert_eq(mine[0]["kind"], "too_far")

	doc = _swap_doc("splash_cymbal", -55, -5)
	var list := _tips(doc)
	for type_id in ["splash_cymbal", "crash_cymbal"]:
		var id: String = _first_of_type(doc, type_id)["id"]
		var about := list.filter(func(t: Dictionary) -> bool: return t["ids"].has(id))
		assert_eq(about.size(), 1, type_id)
		assert_eq(about[0]["kind"] if about.size() else "", "swap", type_id)


func test_order_and_cap() -> void:
	var b := KitBuilder.new()
	b.on_floor("throne", 0, 35)
	for i in 10:
		b.on_floor("conga", -225 + 50 * i, -150)
	var doc := b.doc("Far")
	var m := _m(doc)
	for e in m["pieces"]:
		assert_true(e["over"] >= Arrangement.MIN_CHANGE_M, "setup")
	var list := _tips(doc)
	assert_eq(list.size(), Arrangement.MAX_TIPS)
	for i in range(1, list.size()):
		assert_true(list[i - 1]["rank"] >= list[i]["rank"], "order at %d" % i)
	var ranks: Array = m["pieces"].map(func(e: Dictionary) -> float: return 2.0 * e["over"] * 100.0)
	ranks.sort()
	ranks.reverse()
	assert_near(list[0]["rank"], ranks[0], 1e-4)
	assert_near(list[-1]["rank"], ranks[Arrangement.MAX_TIPS - 1], 1e-4)


func test_no_snare_uses_the_throne_line() -> void:
	var b := KitBuilder.new()
	b.on_floor("throne", 0, 35)
	b.on_floor("conga", -40, -10)
	b.on_floor("conga", 40, -10)
	var bell := b.on_floor("cowbell", 150, -10)
	var doc := b.doc("Congas")
	var m := _m(doc)
	assert_near(m["line_x"], 0.0, 1e-9)
	assert_eq(_tip_for(_tips(doc), bell).get("kind"), "too_far")


func test_no_throne_gives_no_tips() -> void:
	var doc := StarterKits.build("Rock 5-piece")
	doc["items"] = doc["items"].filter(func(it: Dictionary) -> bool: return it["type"] != "throne")
	assert_eq(_tips(doc).size(), 0)


func test_tips_read_the_measure_they_are_given() -> void:
	var doc := StarterKits.build("Rock 5-piece")
	var world := KitWorld.compute(doc)
	var measured := Arrangement.measure(doc, world)
	var ride := Arrangement.entry(measured, _first_of_type(doc, "ride_cymbal")["id"])
	ride["over"] = 0.5
	assert_false(_tip_for(Arrangement.tips(doc, world, measured), ride["id"]).is_empty())


func test_tips_are_fast() -> void:
	var doc := StarterKits.build("Metal double-kick")
	var world := KitWorld.compute(doc)
	var work := func() -> void: Arrangement.tips(doc, world, Arrangement.measure(doc, world))
	var best := INF
	var runs := 0
	while runs < 3 or (best >= 2.0 and runs < 7):
		best = minf(best, KitStats.timed(work))
		runs += 1
	assert_true(best < 2.0, "%.2f ms at the reference speed (budget 2, best of %d)" % [best, runs])
