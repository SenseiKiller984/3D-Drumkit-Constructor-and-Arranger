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


# --- the tips agree with the reach warning -----------------------------------

## A splash of `importance` on its own stand, moved sideways until the nearest
## point of it is `stretch` × hand_reach from the right shoulder.
func _splash_at(stretch: float, importance: String) -> Dictionary:
	var b := KitBuilder.new()
	b.on_floor("throne", 0, 0)
	var stand := b.on_floor("straight_cymbal_stand", 90, -10, 0, {"height": 100.0, "tilt": 0.0})
	b.on(stand, "top", "splash_cymbal")
	var d := b.doc("Splash")
	d["items"][2]["importance"] = importance
	var body := BodyDims.compute(175, 0.56)
	var target: float = stretch * float(body["hand_reach"])
	var dist := 0.0
	for i in 20:
		var world := KitWorld.compute(d)
		var it: Dictionary = d["items"][2]
		var xf: Transform3D = world["xforms"][it["id"]]
		var sp: Dictionary = PartRegistry.get_type("splash_cymbal").strike_points(it["params"])[0]
		var p := Reach.nearest_on_disc(xf * (sp["pos"] as Vector3), (xf.basis * (sp["normal"] as Vector3)).normalized(), sp["ring"], body["shoulder_r"])
		dist = p.distance_to(body["shoulder_r"])
		d["items"][1]["placement"]["x"] += target - dist
	assert_near(dist, target, 0.0005, "setup")
	return d


## A kick pedal on its own at (x, z) cm, the throne at the origin.
func _pedal_at(x_cm: float, z_cm: float) -> Dictionary:
	var b := KitBuilder.new()
	b.on_floor("throne", 0, 0)
	b.on_floor("kick_pedal", x_cm, z_cm)
	return b.doc("Pedal")


## The playable ids Reach.check warns about.
func _warned(doc: Dictionary) -> Dictionary:
	var out := {}
	for w in Reach.check(doc, KitWorld.compute(doc)):
		for id in w["ids"]:
			if Importance.playable(KitDoc.find_item(doc, id)["type"]):
				out[id] = true
	return out


## The reviewer's setups: a splash just past comfortable reach played
## sometimes, one just past the stretch played rarely, and a kick pedal under
## the throne. Each has a reach warning, so each has a tip.
func test_a_reach_warning_always_has_a_tip() -> void:
	var cases := []
	for s in [1.005, 1.02]:
		cases.append(["sometimes splash at %.3f" % s, _splash_at(s, "sometimes")])
	for s in [1.155, 1.17]:
		cases.append(["rarely splash at %.3f" % s, _splash_at(s, "rarely")])
	cases.append(["kick pedal under the throne", _pedal_at(10, -5)])
	for case in cases:
		var doc: Dictionary = case[1]
		var warned := _warned(doc)
		assert_eq(warned.size(), 1, "setup: %s warns" % case[0])
		var list := _tips(doc)
		assert_false(list.is_empty(), "%s: not '%s'" % [case[0], Arrangement.NO_TIPS])
		for id in warned:
			assert_false(_tip_for(list, id).is_empty(), "%s: a tip names it" % case[0])


func test_a_warned_piece_is_at_least_one_unit_out() -> void:
	for units in ["in", "cm"]:
		var doc := _splash_at(1.005, "sometimes")
		doc["units"] = units
		var splash: String = doc["items"][2]["id"]
		var e := Arrangement.entry(_m(doc), splash)
		assert_true(e["over"] > 0.0 and e["over"] < 0.01, "setup: %.4f" % e["over"])
		var tip := _tip_for(_tips(doc), splash)
		assert_eq(tip.get("kind"), "too_far", units)
		assert_eq(tip.get("text"), "%s: you play it sometimes, and it's 1 %s past easy reach." % [e["label"], units])
		assert_near(tip.get("rank", 0.0), 1.0 * e["over"] * 100.0, 1e-4)


func test_in_front_copy_and_effort() -> void:
	for units in ["in", "cm"]:
		var doc := _pedal_at(25, -10)
		doc["units"] = units
		var pedal: String = doc["items"][1]["id"]
		var m := _m(doc)
		var e := Arrangement.entry(m, pedal)
		var min_flat := Reach.FOOT_AHEAD * 1.75
		assert_true(e["behind"] > 0.05 and e["behind"] < min_flat, "setup: behind %.3f" % e["behind"])
		assert_eq(e["over"], 0.0, "setup: within the foot zone")
		assert_near(e["effort"], 4.0 * e["behind"] * 100.0, 1e-4)
		assert_near(Arrangement.effort(m), e["effort"], 1e-4)
		var list := _tips(doc)
		assert_eq(list.size(), 1)
		var tip := _tip_for(list, pedal)
		assert_eq(tip.get("kind"), "in_front", units)
		assert_eq(tip.get("text"), "%s: %s further forward would put it in front of your hip." % [e["label"], Units.format_short(e["behind"], units)])
		assert_near(tip.get("rank", 0.0), 4.0 * e["behind"] * 100.0, 1e-4)


## A foot piece both past the foot zone and not in front of the hip gets the
## one tip, about the hip.
func test_in_front_wins_over_too_far() -> void:
	var doc := _pedal_at(25, -10)
	var world := KitWorld.compute(doc)
	var measured := Arrangement.measure(doc, world)
	var pedal: String = doc["items"][1]["id"]
	var e := Arrangement.entry(measured, pedal)
	e["over"] = 0.2
	e["past_reach"] = true
	var mine := Arrangement.tips(doc, world, measured).filter(func(t: Dictionary) -> bool: return t["ids"].has(pedal))
	assert_eq(mine.size(), 1)
	assert_eq(mine[0]["kind"] if mine.size() else "", "in_front")


## Reach and the tips use one rule: an entry is "warned" exactly when
## Reach.check names its piece, whoever plays and however the pieces stand.
func test_reach_and_the_tips_share_one_rule() -> void:
	for doc in _reach_kits():
		var warned := _warned(doc)
		var m := _m(doc)
		for e in m["pieces"]:
			assert_eq(e["warned"], warned.has(e["id"]), "%s: %s" % [doc["name"], e["label"]])


## Every playable piece a reach warning names has a tip, as long as the cap
## leaves room; and the page never says the kit suits you while one warns.
func test_every_reach_warning_has_a_tip() -> void:
	var with_warnings := 0
	for doc in _reach_kits():
		var warned := _warned(doc)
		var list := _tips(doc)
		if warned.is_empty():
			continue
		with_warnings += 1
		assert_false(list.is_empty(), "%s: not '%s'" % [doc["name"], Arrangement.NO_TIPS])
		# Only when more pieces are warned than tips may show does one go
		# without, and then every tip shown is about a warned piece.
		var about_warned := list.filter(func(t: Dictionary) -> bool:
			return Array(t["ids"]).any(func(id: String) -> bool: return warned.has(id)))
		if about_warned.size() == Arrangement.MAX_TIPS:
			continue
		for id in warned:
			assert_false(_tip_for(list, id).is_empty(), "%s: %s" % [doc["name"], Arrangement.entry(_m(doc), id).get("label", id)])
	assert_true(with_warnings >= 10, "setup: %d kits with warnings" % with_warnings)


## Metal for a 210 cm drummer, every piece played every bar: of more than
## eight tips, only the double pedal is warned about, and its tip is kept.
func test_a_warned_piece_keeps_its_tip_past_eight() -> void:
	var doc := StarterKits.build("Metal double-kick")
	doc["drummer"]["height_cm"] = 210.0
	for it in doc["items"]:
		if Importance.playable(it["type"]):
			it["importance"] = "every_bar"
	var warned := _warned(doc)
	var pedal: String = _first_of_type(doc, "kick_pedal")["id"]
	assert_eq(warned.keys(), [pedal], "setup")
	var m := _m(doc)
	var open := 0
	for e in m["pieces"]:
		if not Arrangement._piece_tip(doc, e, doc.get("units", "in")).is_empty():
			open += 1
	assert_true(open > Arrangement.MAX_TIPS, "setup: %d pieces with something worth a tip" % open)
	var list := _tips(doc)
	assert_eq(list.size(), Arrangement.MAX_TIPS)
	assert_false(_tip_for(list, pedal).is_empty(), str(list.map(func(t: Dictionary) -> String: return t["text"])))
	for i in range(1, list.size()):
		assert_true(float(list[i - 1]["rank"]) >= float(list[i]["rank"]), "still biggest first")


## The starter kits for drummers short and tall, each at its starting values
## and with every piece played rarely, then the reviewer's probe kits.
func _reach_kits() -> Array:
	var out := []
	for name in StarterKits.names():
		for height_cm in [110.0, 140.0, 175.0, 210.0]:
			for value in ["", "rarely", "every_bar"]:
				var doc := StarterKits.build(name)
				doc["drummer"]["height_cm"] = height_cm
				for it in doc["items"]:
					if value != "" and Importance.playable(it["type"]):
						it["importance"] = value
				doc["name"] = "%s, %d cm%s" % [name, height_cm, (", " + value) if value != "" else ""]
				out.append(doc)
	for s in [1.005, 1.02, 1.04]:
		var d := _splash_at(s, "sometimes")
		d["name"] = "sometimes splash at %.3f" % s
		out.append(d)
	for s in [1.155, 1.17, 1.19]:
		var d := _splash_at(s, "rarely")
		d["name"] = "rarely splash at %.3f" % s
		out.append(d)
	for spot in [[10, -5], [25, -10], [0, 20]]:
		var d := _pedal_at(spot[0], spot[1])
		d["name"] = "kick pedal at %s" % str(spot)
		out.append(d)
	var b := KitBuilder.new()
	b.on_floor("throne", 0, 35)
	b.on_floor("conga", -40, -10)
	b.on_floor("conga", 55, -40)
	var ps := b.on_floor("percussion_stand", 95, -30, 0, {"height": 100.0})
	b.on(ps, "post", "cowbell")
	var congas := b.doc("Congas and a cowbell")
	_first_of_type(congas, "cowbell")["importance"] = "often"
	out.append(congas)
	return out


## Below the lowest a hand goes is out of easy reach too, as the warning
## says, even for a piece with no height band to say so.
func test_a_playing_area_too_low_to_reach_is_too_far() -> void:
	var doc := StarterKits.build("Rock 5-piece")
	doc["units"] = "cm"
	var world := KitWorld.compute(doc)
	var measured := Arrangement.measure(doc, world)
	var crash: String = _first_of_type(doc, "crash_cymbal")["id"]
	var e := Arrangement.entry(measured, crash)
	assert_eq(_tip_for(Arrangement.tips(doc, world, measured), crash), {}, "setup")
	e["low"] = 0.02
	var tip := _tip_for(Arrangement.tips(doc, world, measured), crash)
	assert_eq(tip.get("kind"), "too_far")
	assert_eq(tip.get("text"), "%s: you play it sometimes, and it's 2 cm past easy reach." % e["label"])
	assert_near(tip.get("rank", 0.0), 1.0 * 0.02 * 100.0, 1e-6)
