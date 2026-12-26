extends TestCase
## One-press fixes: ArrangementFix works each tip's fix out as a list of
## changes, and KitStore checks and makes them (check_changes, apply_changes).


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
## ride (often), so a ride pushed out would swap with it instead of getting a
## tip of its own.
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


## Rock plus a splash (rarely) on its own stand at (x, z) cm, with the left
## crash played every bar and its stand 30 cm further out (Task 3's swap kit).
## The added stand's height and cymbal `kind` can be changed.
func _swap_doc(x_cm: float, z_cm: float, height_cm: float = 80.0, kind: String = "splash") -> Dictionary:
	var doc := StarterKits.build("Rock 5-piece")
	var crash := _first_of_type(doc, "crash_cymbal")
	crash["importance"] = "every_bar"
	_push(doc, _root(doc, crash), crash["id"], 0.3)
	var b := KitBuilder.new()
	var stand := b.on_floor("boom_cymbal_stand", x_cm, z_cm, 0, {"height": height_cm})
	var c := Cymbal.from_kind(kind, {})
	b.on(stand, "top", c[0], c[1])
	doc["items"].append_array(b.doc("")["items"])
	return doc


## Rock without its right crash, the ride's stand 40 cm further out: the
## ride's too_far tip comes first.
func _rock_with_far_ride() -> Dictionary:
	var doc := _rock_one_crash()
	_push(doc, _stand_of(doc, "ride_cymbal"), _first_of_type(doc, "ride_cymbal")["id"], 0.4)
	return doc


## Jazz with its rack tom (on the bass drum, by a tom arm) played every bar,
## the arm raised and pushed out to 25 cm.
func _tom_on_kick_pushed_out() -> Dictionary:
	var doc := StarterKits.build("Jazz 4-piece")
	var tom := _first_of_type(doc, "rack_tom")
	tom["importance"] = "every_bar"
	var arm := KitDoc.find_item(doc, tom["placement"]["parent"])
	arm["params"]["height"] = 25.0
	arm["params"]["reach"] = 25.0
	return doc


## Rock on a riser `width` m wide, the left crash played every bar and its
## stand pushed out until it stands just off the riser's edge, then raised
## `lift_cm` to make up some of the drop. A slide back toward the drummer
## puts it on the riser again, higher by the riser's height.
func _riser_doc(width: float, lift_cm: float) -> Dictionary:
	var doc := StarterKits.build("Rock 5-piece")
	var riser: Dictionary = doc["environment"]["riser"]
	riser["enabled"] = true
	riser["width"] = width
	var crash := _first_of_type(doc, "crash_cymbal")
	crash["importance"] = "every_bar"
	var stand := _root(doc, crash)
	for i in 200:
		if absf(stand["placement"]["x"]) > width * 0.5 + 0.02:
			break
		_push(doc, stand, crash["id"], 0.01)
	stand["params"]["height"] = float(stand["params"]["height"]) + lift_cm
	return doc


## A throne, the snare (so the side line too) on its stand out at (sx, sz)
## cm, and a floor tom `gap_cm` right of the line (left when negative).
## Sliding the snare back moves the line by several cm.
func _line_doc(sx: float, sz: float, gap_cm: float) -> Dictionary:
	var b := KitBuilder.new()
	b.on_floor("throne", 0, 35)
	var stand := b.on_floor("snare_stand", sx, sz, 0, {"height": 60.0})
	b.on(stand, "basket", "snare_drum")
	b.on_floor("floor_tom", 0, -40)
	var doc := b.doc("line")
	var tom: Dictionary = doc["items"][-1]
	for i in 3:
		var e := Arrangement.entry(_m(doc), tom["id"])
		tom["placement"]["x"] = float(tom["placement"]["x"]) + gap_cm / 100.0 - float(e["dx"])
	return doc


## Every piece of `before` (a measure) no worse in `after`: no more effort,
## but for the ids in `exempt`, and no new problem big enough for a tip. The
## problems found, as text.
func _worse(before: Dictionary, after: Dictionary, exempt: Array) -> Array:
	var out := []
	for b in before["pieces"]:
		var a := Arrangement.entry(after, b["id"])
		if not exempt.has(b["id"]) and float(a["effort"]) > float(b["effort"]) + 1e-6:
			out.append("%s: effort %.2f -> %.2f" % [b["label"], b["effort"], a["effort"]])
		if a["warned"] and not b["warned"]:
			out.append("%s: a new reach warning" % b["label"])
		for part in [["over", Arrangement.MIN_CHANGE_M], ["height_off", Arrangement.MIN_CHANGE_M], ["angle_off", Arrangement.MIN_CHANGE_DEG],
				["behind", Reach.EPS], ["low", Reach.EPS]]:
			var was := absf(float(b[part[0]]))
			var now := absf(float(a[part[0]]))
			if now > was + 1e-6 and now >= float(part[1]):
				out.append("%s: %s %.3f -> %.3f" % [b["label"], part[0], was, now])
	return out


## {"tip", "fix"} for the first tip about piece `id` in the store's kit, {}
## when there is none.
func _fix_for(store: KitStore, id: String) -> Dictionary:
	var world := KitWorld.compute(store.doc)
	var m := Arrangement.measure(store.doc, world)
	for tip in Arrangement.tips(store.doc, world, m):
		if (tip["ids"] as PackedStringArray).has(id):
			return {"tip": tip, "fix": ArrangementFix.find(store, world, m, tip)}
	return {}


func _changed_ids(fix: Array) -> Array:
	var out := []
	for ch in fix:
		if ch.has("id") and not out.has(ch["id"]):
			out.append(ch["id"])
	return out


func test_far_ride_fix_brings_it_into_its_zone() -> void:
	var store := KitStore.new(_rock_with_far_ride())
	var world := KitWorld.compute(store.doc)
	var m := Arrangement.measure(store.doc, world)
	var tip := Arrangement.tips(store.doc, world, m)[0]
	var ride: String = _first_of_type(store.doc, "ride_cymbal")["id"]
	assert_eq([tip["kind"], tip["ids"]], ["too_far", PackedStringArray([ride])], "setup")
	var fix := ArrangementFix.find(store, world, m, tip)
	assert_false(fix.is_empty())
	assert_eq(store.apply_changes(fix), "")
	var after := Arrangement.measure(store.doc, KitWorld.compute(store.doc))
	assert_near(Arrangement.entry(after, tip["ids"][0])["over"], 0.0, 1e-6)
	assert_true(Overlap.check(store.doc, KitWorld.compute(store.doc)).is_empty())


func test_fix_is_one_undo_step() -> void:
	var store := KitStore.new(_rock_with_far_ride())
	var before: Dictionary = store.doc.duplicate(true)
	var fix: Array = _fix_for(store, _first_of_type(store.doc, "ride_cymbal")["id"]).get("fix", [])
	assert_false(fix.is_empty(), "setup")
	var reasons: Array[String] = []
	store.changed.connect(func(r: String) -> void: reasons.append(r))
	assert_eq(store.apply_changes(fix), "")
	assert_true(store.doc != before)
	assert_eq(reasons, ["items"])
	assert_true(store.undo())
	assert_eq(store.doc, before)
	assert_eq(KitFile.serialize(store.doc), KitFile.serialize(before))
	assert_false(store.can_undo())


func test_fix_keeps_sides() -> void:
	for doc in [_rock_with_far_ride(), _tom_on_kick_pushed_out(), _swap_doc(-55, -5)]:
		var store := KitStore.new(doc)
		var world := KitWorld.compute(store.doc)
		var m := Arrangement.measure(store.doc, world)
		var tip := Arrangement.tips(store.doc, world, m)[0]
		var fix := ArrangementFix.find(store, world, m, tip)
		assert_false(fix.is_empty(), "setup: %s" % tip["text"])
		var after := _m(KitStore.with_changes(store.doc, fix))
		var moved := 0
		for e in m["pieces"]:
			var a := Arrangement.entry(after, e["id"])
			if (a["centre"] as Vector3).distance_to(e["centre"]) < 0.001:
				continue
			moved += 1
			assert_eq(a["side"], e["side"], "%s: %s" % [tip["text"], e["label"]])
			if e["side"] == "middle":
				assert_true(absf(a["dx"]) <= Arrangement.MIDDLE_M, "%s: %s at %.3f" % [tip["text"], e["label"], a["dx"]])
		assert_true(moved > 0, "setup: %s moves something" % tip["text"])


## Kits where the cheapest change would take a piece across the line: the
## splash's boom swung round, or the snare slid so the line itself moves
## past the floor tom. No fix may do that. With the floor tom on the far
## side of the line the snare's slide is fine, and is the fix.
func test_no_fix_takes_a_piece_across_the_line() -> void:
	var kits := {"splash at 0, -90": _swap_doc(0, -90), "splash at 20, -75": _swap_doc(20, -75),
		"splash at -20, -90": _swap_doc(-20, -90), "line past the tom": _line_doc(-70, -20, 15),
		"line away from the tom": _line_doc(-70, -20, -15)}
	for name in kits:
		var store := KitStore.new(kits[name])
		var world := KitWorld.compute(store.doc)
		var m := Arrangement.measure(store.doc, world)
		for tip in Arrangement.tips(store.doc, world, m):
			var fix := ArrangementFix.find(store, world, m, tip)
			if fix.is_empty():
				continue
			var after := _m(KitStore.with_changes(store.doc, fix))
			for e in m["pieces"]:
				assert_eq(Arrangement.entry(after, e["id"])["side"], e["side"], "%s: %s: %s" % [name, tip["text"], e["label"]])
	var store := KitStore.new(kits["line away from the tom"])
	var got := _fix_for(store, _first_of_type(store.doc, "snare_drum")["id"])
	assert_false(got.get("fix", []).is_empty(), "setup: the snare slides back")
	if not got.get("fix", []).is_empty():
		var after := _m(KitStore.with_changes(store.doc, got["fix"]))
		assert_true(absf(float(after["line_x"]) - float(_m(store.doc)["line_x"])) > 0.05, "setup: the line moves")


## Kits where the cheapest change would leave a piece worse: Rock's 10" tom
## played every bar (lowering its holder brings it in but far below the
## band), Rock's right crash played every bar (the ride swapped out past its
## own zone), and a crash on a riser (a slide puts it back up on the riser,
## above its height cap). Unraised, that slide is fine and is the fix.
func test_fix_leaves_no_piece_worse() -> void:
	var kits := {}
	var rock := StarterKits.build("Rock 5-piece")
	_first_of_type(rock, "rack_tom")["importance"] = "every_bar"
	kits["10 in tom every bar"] = rock
	var crashes := StarterKits.build("Rock 5-piece")
	crashes["items"].filter(func(it: Dictionary) -> bool: return it["type"] == "crash_cymbal")[1]["importance"] = "every_bar"
	kits["right crash every bar"] = crashes
	for lift in [0.0, 20.0, 40.0]:
		kits["riser, raised %d" % lift] = _riser_doc(1.8, lift)
	var fixes := 0
	for name in kits:
		var store := KitStore.new(kits[name])
		var world := KitWorld.compute(store.doc)
		var m := Arrangement.measure(store.doc, world)
		for tip in Arrangement.tips(store.doc, world, m):
			var fix := ArrangementFix.find(store, world, m, tip)
			if fix.is_empty():
				continue
			fixes += 1
			var exempt: Array = Array(tip["ids"]) if tip["kind"] == "swap" else []
			assert_eq(_worse(m, _m(KitStore.with_changes(store.doc, fix)), exempt), [], "%s: %s" % [name, tip["text"]])
	assert_true(fixes > 0, "setup: some fix is found")


## The plan measured a slide by moving the piece sideways, but a floor item
## stands on what is under it: slid back onto a riser it is the riser's
## height higher. A slide fix must get there as the kit really is, or not be
## offered.
func test_slide_onto_a_riser_is_measured_there() -> void:
	var fixes := 0
	for width in [1.6, 1.8, 2.0]:
		for lift in [0.0, 20.0, 40.0]:
			var store := KitStore.new(_riser_doc(width, lift))
			var crash := _first_of_type(store.doc, "crash_cymbal")
			var got := _fix_for(store, crash["id"])
			var label := "%.1f m riser, raised %d cm" % [width, lift]
			assert_eq(got.get("tip", {}).get("kind"), "too_far", "setup: %s" % label)
			var fix: Array = got.get("fix", [])
			if fix.is_empty():
				continue
			fixes += 1
			assert_eq(store.apply_changes(fix), "", label)
			var m := _m(store.doc)
			var e := Arrangement.entry(m, crash["id"])
			assert_true(float(e["over"]) < 1e-6, "%s: %.3f past its zone" % [label, e["over"]])
			assert_true(absf(float(e["height_off"])) < Arrangement.MIN_CHANGE_M, "%s: %.3f off its height" % [label, e["height_off"]])
			for tip in Arrangement.tips(store.doc, KitWorld.compute(store.doc), m):
				assert_false((tip["ids"] as PackedStringArray).has(crash["id"]), "%s: %s" % [label, tip["text"]])
	assert_true(fixes > 0, "setup: unraised, the slide onto the riser is a fix")


func test_fix_never_slides_the_kick_or_the_throne() -> void:
	var store := KitStore.new(_tom_on_kick_pushed_out())
	var tom := _first_of_type(store.doc, "rack_tom")
	var arm: String = tom["placement"]["parent"]
	var got := _fix_for(store, tom["id"])
	assert_eq(got.get("tip", {}).get("kind"), "too_far", "setup")
	var fix: Array = got.get("fix", [])
	assert_false(fix.is_empty())
	for ch in fix:
		assert_eq(ch.get("id"), arm, str(ch))
		assert_true(ch.has("params") and not ch.has("placement"), str(ch))
	var after := KitStore.with_changes(store.doc, fix)
	for type_id in ["kick_drum", "throne"]:
		assert_eq(_first_of_type(after, type_id)["placement"], _first_of_type(store.doc, type_id)["placement"], type_id)

	# Rock's 10" tom sits on the kick's double tom holder: played every bar,
	# no fix may slide the kick to bring it closer.
	var rock := StarterKits.build("Rock 5-piece")
	var small := _first_of_type(rock, "rack_tom")
	small["importance"] = "every_bar"
	store = KitStore.new(rock)
	got = _fix_for(store, small["id"])
	assert_eq(got.get("tip", {}).get("kind"), "too_far", "setup")
	var kick: String = _first_of_type(rock, "kick_drum")["id"]
	var throne: String = _first_of_type(rock, "throne")["id"]
	for ch in got.get("fix", []):
		assert_false(ch.get("id") in [kick, throne], str(ch))


func test_locked_gives_no_fix() -> void:
	var doc := _rock_with_far_ride()
	var ride: String = _first_of_type(doc, "ride_cymbal")["id"]
	_stand_of(doc, "ride_cymbal")["locked"] = true
	var store := KitStore.new(doc)
	var got := _fix_for(store, ride)
	assert_eq(got.get("tip", {}).get("locked"), true, "setup")
	assert_eq(got.get("fix"), [])

	# Locked after the tip was worked out: find() still says no, and a fix
	# worked out before the lock is refused.
	store = KitStore.new(_rock_with_far_ride())
	var world := KitWorld.compute(store.doc)
	var m := Arrangement.measure(store.doc, world)
	var tip := Arrangement.tips(store.doc, world, m)[0]
	var fix := ArrangementFix.find(store, world, m, tip)
	assert_false(fix.is_empty(), "setup")
	store.set_locked(PackedStringArray([_stand_of(store.doc, "ride_cymbal")["id"]]), true)
	assert_eq(ArrangementFix.find(store, KitWorld.compute(store.doc), m, tip), [])
	var before := KitFile.serialize(store.doc)
	assert_true(store.apply_changes(fix) != "")
	assert_eq(KitFile.serialize(store.doc), before)


func test_swap_fix_exchanges_places() -> void:
	var store := KitStore.new(_swap_doc(-55, -5))
	var splash := _first_of_type(store.doc, "splash_cymbal")
	var crash := _first_of_type(store.doc, "crash_cymbal")
	var was_splash: Dictionary = splash["placement"].duplicate()
	var was_crash: Dictionary = crash["placement"].duplicate()
	var got := _fix_for(store, splash["id"])
	assert_eq(got.get("tip", {}).get("kind"), "swap", "setup")
	var fix: Array = got.get("fix", [])
	assert_false(fix.is_empty())
	var gain_before := Arrangement.effort(_m(store.doc))
	assert_eq(store.apply_changes(fix), "")
	var now_splash: Dictionary = KitDoc.find_item(store.doc, splash["id"])["placement"]
	var now_crash: Dictionary = KitDoc.find_item(store.doc, crash["id"])["placement"]
	assert_eq([now_splash["parent"], now_splash["socket"]], [was_crash["parent"], was_crash["socket"]])
	assert_eq([now_crash["parent"], now_crash["socket"]], [was_splash["parent"], was_splash["socket"]])
	assert_true(Arrangement.effort(_m(store.doc)) <= gain_before - Arrangement.MIN_SWAP_GAIN)


## A swap that passes as it is gets no extra height change.
func test_clean_swap_is_just_the_swap() -> void:
	var store := KitStore.new(_swap_doc(-60, 0))
	var got := _fix_for(store, _first_of_type(store.doc, "splash_cymbal")["id"])
	assert_eq(got.get("tip", {}).get("kind"), "swap", "setup")
	var fix: Array = got.get("fix", [])
	assert_eq(fix.size(), 2, str(fix))
	for ch in fix:
		assert_true(ch.has("placement") and not ch.has("params"), str(ch))


## With the splash on a tall stand the plain swap leaves the crash too high,
## so one holder's height is set too, to a step of that setting.
func test_swap_refit_is_on_a_step() -> void:
	var store := KitStore.new(_swap_doc(-50, 0, 140.0))
	var got := _fix_for(store, _first_of_type(store.doc, "splash_cymbal")["id"])
	assert_eq(got.get("tip", {}).get("kind"), "swap", "setup")
	var fix: Array = got.get("fix", [])
	assert_eq(fix.size(), 3, str(fix))
	if fix.size() != 3:
		return
	var ch: Dictionary = fix[2]
	var d := PartRegistry.get_type(KitDoc.find_item(store.doc, ch["id"])["type"]).param("height")
	var v: float = ch["params"]["height"]
	assert_near(v / d.step, roundf(v / d.step), 1e-6, "height %f" % v)
	assert_eq(store.apply_changes(fix), "")


## A swap tip's gain is reckoned as if the two traded centres; the real swap
## can gain less. The 18" crash on a 120 cm stand would leave the pair worse
## off, so it gets no swap fix, while Task 3's swap kit still does.
func test_swap_fix_gains_enough() -> void:
	var fixes := 0
	for doc in [_swap_doc(-55, -5), _swap_doc(-60, -15, 120.0, "crash")]:
		var store := KitStore.new(doc)
		var world := KitWorld.compute(store.doc)
		var m := Arrangement.measure(store.doc, world)
		for tip in Arrangement.tips(store.doc, world, m):
			if tip["kind"] != "swap":
				continue
			var fix := ArrangementFix.find(store, world, m, tip)
			if fix.is_empty():
				continue
			fixes += 1
			var after := _m(KitStore.with_changes(store.doc, fix))
			var gain := 0.0
			for id in tip["ids"]:
				gain += float(Arrangement.entry(m, id)["effort"]) - float(Arrangement.entry(after, id)["effort"])
			assert_true(gain >= Arrangement.MIN_SWAP_GAIN, "%s: gains %.2f" % [tip["text"], gain])
	assert_true(fixes > 0, "setup: some swap is fixed")


func test_height_and_angle_fixes_use_the_holder() -> void:
	# A snare stand at its lowest: the fix raises the stand, nothing else.
	var doc := StarterKits.build("Rock 5-piece")
	var snare: String = _first_of_type(doc, "snare_drum")["id"]
	var stand := _stand_of(doc, "snare_drum")
	stand["params"]["height"] = PartRegistry.get_type("snare_stand").param("height").min_value
	_pull_into_zone(doc, stand, snare)
	var store := KitStore.new(doc)
	var got := _fix_for(store, snare)
	assert_eq(got.get("tip", {}).get("kind"), "height", "setup")
	var fix: Array = got.get("fix", [])
	assert_eq(fix.size(), 1)
	if fix.size() == 1:
		assert_eq(fix[0].get("id"), stand["id"])
		assert_eq((fix[0].get("params", {}) as Dictionary).keys(), ["height"])
	assert_eq(store.apply_changes(fix), "")
	assert_near(Arrangement.entry(_m(store.doc), snare)["height_off"], 0.0, 1e-9)

	# A ride turned away: the fix turns its tilter, nothing else.
	doc = _rock_one_crash()
	var ride: String = _first_of_type(doc, "ride_cymbal")["id"]
	_first_of_type(doc, "ride_cymbal")["importance"] = "every_bar"
	stand = _stand_of(doc, "ride_cymbal")
	_pull_into_zone(doc, stand, ride)
	var m := _m(doc)
	var mid: Vector3 = (m["body"]["shoulder_l"] + m["body"]["shoulder_r"]) * 0.5
	var centre: Vector3 = Arrangement.entry(m, ride)["centre"]
	stand["placement"]["rot_y"] = 0.0
	stand["params"]["tilt"] = 40.0
	stand["params"]["tilt_direction"] = wrapf(rad_to_deg(atan2(centre.x - mid.x, centre.z - mid.z)) - stand["params"]["boom_direction"], -180.0, 180.0)
	_pull_into_zone(doc, stand, ride)
	store = KitStore.new(doc)
	got = _fix_for(store, ride)
	assert_eq(got.get("tip", {}).get("kind"), "angle", "setup")
	fix = got.get("fix", [])
	assert_eq(fix.size(), 1)
	if fix.size() == 1:
		assert_eq(fix[0].get("id"), stand["id"])
		var keys: Array = (fix[0].get("params", {}) as Dictionary).keys()
		assert_true(keys == ["tilt"] or keys == ["tilt_direction"], str(keys))
	assert_eq(store.apply_changes(fix), "")
	assert_near(Arrangement.entry(_m(store.doc), ride)["angle_off"], 0.0, 1e-9)


func test_fix_stays_inside_the_walls() -> void:
	var doc := _rock_with_far_ride()
	var room: Dictionary = doc["environment"]["room"]
	room["enabled"] = true
	# Narrow the room from the right until the ride's stand meets the wall.
	var width := 4.0
	while width > 2.0:
		room["width"] = width - 0.01
		if not RoomFit.outside_ids(doc, KitWorld.compute(doc)).is_empty():
			break
		width -= 0.01
	room["width"] = width
	var world := KitWorld.compute(doc)
	assert_true(RoomFit.outside_ids(doc, world).is_empty(), "setup: inside")
	room["width"] = width - 0.01
	var stand := _stand_of(doc, "ride_cymbal")
	var touching := RoomFit.outside_ids(doc, KitWorld.compute(doc))
	assert_true(touching.has(stand["id"]) or touching.has(_first_of_type(doc, "ride_cymbal")["id"]), "setup: the ride's stand is against the wall %s" % touching)
	room["width"] = width
	var store := KitStore.new(doc)
	var fix: Array = _fix_for(store, _first_of_type(doc, "ride_cymbal")["id"]).get("fix", [])
	assert_false(fix.is_empty())
	assert_eq(store.apply_changes(fix), "")
	assert_eq(RoomFit.outside_ids(store.doc, KitWorld.compute(store.doc)), PackedStringArray())


func test_stale_fix_is_refused() -> void:
	var store := KitStore.new(_rock_with_far_ride())
	var ride: String = _first_of_type(store.doc, "ride_cymbal")["id"]
	var fix: Array = _fix_for(store, ride).get("fix", [])
	assert_false(fix.is_empty(), "setup")
	# Where a floor tom clears the kit as it is but not the kit as fixed.
	var after := KitStore.with_changes(store.doc, fix)
	var after_world := KitWorld.compute(after)
	var spot := Vector2.INF
	var seen: Array = [_root(after, KitDoc.find_item(after, ride))["id"]]
	for id in _changed_ids(fix):
		seen.append(id)
	for id in seen:
		var o: Vector3 = (after_world["xforms"][id] as Transform3D).origin
		for r in [0.0, 0.1, 0.2, 0.3]:
			for k in 8:
				var p: Vector2 = Vector2(o.x, o.z) + Vector2.from_angle(TAU * k / 8.0) * r
				if spot == Vector2.INF and _tom_meets(after, p) and not _tom_meets(store.doc, p):
					spot = p
	assert_true(spot != Vector2.INF, "setup: a spot for the floor tom")
	if spot == Vector2.INF:
		return
	assert_true(store.add_item("floor_tom", KitDoc.floor_placement(spot.x, spot.y)) != "", "setup: the floor tom goes in")
	var before := KitFile.serialize(store.doc)
	assert_true(store.apply_changes(fix) != "")
	assert_eq(KitFile.serialize(store.doc), before)


## Whether a floor tom at `p` would go through anything in `doc`.
func _tom_meets(doc: Dictionary, p: Vector2) -> bool:
	var d: Dictionary = doc.duplicate(true)
	d["items"].append({"id": "probe_tom", "type": "floor_tom", "params": PartRegistry.get_type("floor_tom").defaults(), "placement": KitDoc.floor_placement(p.x, p.y), "locked": false})
	return not Overlap.pairs(d, KitWorld.compute(d), {"probe_tom": true}).is_empty()


func test_no_chasing() -> void:
	var kits := {}
	for name in StarterKits.names():
		kits[name] = StarterKits.build(name)
	kits["far ride"] = _rock_with_far_ride()
	kits["tom on the kick"] = _tom_on_kick_pushed_out()
	kits["swap"] = _swap_doc(-55, -5)
	# Many tips at once: the ride and both crashes every bar.
	var many := StarterKits.build("Rock 5-piece")
	for it in many["items"]:
		if it["type"] in ["ride_cymbal", "crash_cymbal"]:
			it["importance"] = "every_bar"
	kits["many tips"] = many
	for name in kits:
		var store := KitStore.new(kits[name])
		var seen := {KitFile.serialize(store.doc): true}
		var settled := false
		for step in 11:
			var world := KitWorld.compute(store.doc)
			var m := Arrangement.measure(store.doc, world)
			var fix := []
			for tip in Arrangement.tips(store.doc, world, m):
				fix = ArrangementFix.find(store, world, m, tip)
				if not fix.is_empty():
					break
			if fix.is_empty():
				settled = true
				break
			assert_true(step < 10, "%s: still a fix after 10" % name)
			assert_eq(store.apply_changes(fix), "", name)
			var state := KitFile.serialize(store.doc)
			assert_false(seen.has(state), "%s: step %d comes back to an earlier kit" % [name, step])
			seen[state] = true
		assert_true(settled, name)


func test_effort_after_is_lower() -> void:
	var doc := StarterKits.build("Rock 5-piece")
	for type_id in ["ride_cymbal", "crash_cymbal"]:
		for it in doc["items"]:
			if it["type"] == type_id:
				it["importance"] = "every_bar"
	var store := KitStore.new(doc)
	var world := KitWorld.compute(store.doc)
	var m := Arrangement.measure(store.doc, world)
	var list := Arrangement.tips(store.doc, world, m)
	var fixes := 0
	for tip in list:
		tip["fix"] = ArrangementFix.find(store, world, m, tip)
		if not tip["fix"].is_empty():
			fixes += 1
	assert_true(fixes > 0, "setup: %s" % str(list.map(func(t: Dictionary) -> String: return t["text"])))
	var before := KitFile.serialize(store.doc)
	var after := ArrangementFix.effort_after(store, list)
	assert_true(after < Arrangement.effort(m), "%.1f < %.1f" % [after, Arrangement.effort(m)])
	assert_eq(KitFile.serialize(store.doc), before, "the kit is left alone")


func test_effort_after_skips_what_no_longer_fits() -> void:
	var store := KitStore.new(_rock_with_far_ride())
	var world := KitWorld.compute(store.doc)
	var m := Arrangement.measure(store.doc, world)
	var fix := ArrangementFix.find(store, world, m, Arrangement.tips(store.doc, world, m)[0])
	assert_false(fix.is_empty(), "setup")
	# The ride's stand onto the floor tom's spot: in reach, but through it.
	var floor_tom := _first_of_type(store.doc, "floor_tom")
	var bad := [{"id": _stand_of(store.doc, "ride_cymbal")["id"], "placement": floor_tom["placement"].duplicate()}]
	assert_true(store.check_changes(bad) != "", "setup: refused")
	var e0 := Arrangement.effort(m)
	assert_true(Arrangement.effort(_m(KitStore.with_changes(store.doc, bad))) < e0 - 0.01, "setup: it would count")
	assert_near(ArrangementFix.effort_after(store, [{"fix": bad}]), e0, 1e-6)
	var once := Arrangement.effort(_m(KitStore.with_changes(store.doc, fix)))
	assert_near(ArrangementFix.effort_after(store, [{"fix": bad}, {"fix": []}, {"fix": fix}]), once, 1e-6)


## Metal, the ride played every bar with its arm turned away from the
## drummer on its clamp. As built the 19" crash is nearer and played less, so
## the tip is a swap; with that crash played every bar too, it is too_far,
## the search through every holder's settings. Times are at the reference
## speed, best of up to 7, as in test_room_analysis.gd.
func test_one_fix_is_fast() -> void:
	for case in [["swap", 150.0, false], ["too_far", 135.0, true]]:
		var doc := StarterKits.build("Metal double-kick")
		var ride := _first_of_type(doc, "ride_cymbal")
		ride["importance"] = "every_bar"
		if case[2]:
			for it in doc["items"]:
				if it["type"] == "crash_cymbal" and it["params"]["size"] == 19.0:
					it["importance"] = "every_bar"
		var arm := KitDoc.find_item(doc, ride["placement"]["parent"])
		arm["placement"]["spin"] = float(arm["placement"]["spin"]) + case[1]
		var store := KitStore.new(doc)
		var world := KitWorld.compute(store.doc)
		Overlap.check(store.doc, world)
		var m := Arrangement.measure(store.doc, world)
		var tip := {}
		for t in Arrangement.tips(store.doc, world, m):
			if t["ids"].has(ride["id"]):
				tip = t
		assert_eq(tip.get("kind"), case[0], "setup")
		if tip.is_empty():
			continue
		var found := []
		var work := func() -> void: found.append(ArrangementFix.find(store, world, m, tip))
		var best := INF
		var runs := 0
		while runs < 3 or (best >= 20.0 and runs < 7):
			best = minf(best, KitStats.timed(work))
			runs += 1
		assert_false(found[0].is_empty(), "setup: %s: the fix is found" % case[0])
		assert_true(best < 20.0, "%s: %.2f ms at the reference speed (budget 20, best of %d)" % [case[0], best, runs])


## Rock as the plan has it, and Jazz too: Rock's fixes for these drummers
## all move or swap pieces, while Jazz's snare is too low for the tall one,
## so a setting is fixed at least once.
func test_extreme_drummers_stay_in_range() -> void:
	var patches := 0
	for name in ["Rock 5-piece", "Jazz 4-piece"]:
		for height_cm in [100.0, 220.0]:
			var doc := StarterKits.build(name)
			doc["drummer"]["height_cm"] = height_cm
			for it in doc["items"]:
				if it["type"] == "crash_cymbal":
					it["importance"] = "every_bar"
			var store := KitStore.new(doc)
			var world := KitWorld.compute(store.doc)
			var m := Arrangement.measure(store.doc, world)
			var list := Arrangement.tips(store.doc, world, m)
			assert_false(list.is_empty(), "setup: %s, %d cm has tips" % [name, height_cm])
			for tip in list:
				for ch in ArrangementFix.find(store, world, m, tip):
					if not ch.has("params"):
						continue
					var t := PartRegistry.get_type(KitDoc.find_item(store.doc, ch["id"])["type"])
					for key in ch["params"]:
						var d := t.param(key)
						var v: float = ch["params"][key]
						patches += 1
						assert_true(v >= d.min_value - 1e-9 and v <= d.max_value + 1e-9, "%s, %d cm: %s %s = %.2f" % [name, height_cm, t.id, key, v])
	assert_true(patches > 0, "setup: some fix changes a setting")


# --- the store's changes ------------------------------------------------------

func test_with_changes_makes_a_changed_copy() -> void:
	var doc := StarterKits.build("Rock 5-piece")
	var stand := _stand_of(doc, "ride_cymbal")
	var floor_tom := _first_of_type(doc, "floor_tom")
	var before := KitFile.serialize(doc)
	var out := KitStore.with_changes(doc, [
		{"id": stand["id"], "params": {"height": 999.0, "boom_length": 50.0}},
		{"id": floor_tom["id"], "placement": {"kind": "floor", "x": 0.6, "z": 0.1, "rot_y": 10.0}},
		{"setting": "drummer.height_cm", "value": 180},
		{"setting": "environment.room.enabled", "value": true},
		{"id": "gone", "params": {"height": 1.0}},
	])
	assert_eq(KitFile.serialize(doc), before, "the base is left alone")
	var s := KitDoc.find_item(out, stand["id"])
	assert_eq(s["params"]["height"], PartRegistry.get_type("boom_cymbal_stand").param("height").max_value, "sanitized")
	assert_eq(s["params"]["boom_length"], 50.0)
	assert_eq(s["params"]["tilt"], stand["params"]["tilt"], "the rest kept")
	assert_eq(KitDoc.find_item(out, floor_tom["id"])["placement"], KitDoc.floor_placement(0.6, 0.1, 10.0))
	assert_eq(out["drummer"]["height_cm"], 180.0)
	assert_eq(out["environment"]["room"]["enabled"], true)
	assert_eq(out["items"].size(), doc["items"].size())


func test_check_changes_refusals() -> void:
	var store := KitStore.new(StarterKits.build("Rock 5-piece"))
	var floor_tom := _first_of_type(store.doc, "floor_tom")
	var snare_stand := _stand_of(store.doc, "snare_drum")
	var ride := _first_of_type(store.doc, "ride_cymbal")
	var crash := _first_of_type(store.doc, "crash_cymbal")
	var onto_snare := {"id": floor_tom["id"], "placement": snare_stand["placement"].duplicate()}
	assert_true(store.check_changes([onto_snare]).ends_with("."), "through the snare")
	assert_true(store.check_changes([onto_snare]).contains("would go through"))
	assert_eq(store.check_changes([{"id": "gone", "params": {"height": 1.0}}]), "That piece is no longer in the kit.")
	assert_true(store.check_changes([{"setting": "no.such", "value": 1}]) != "")
	# The crash onto the ride's tilter, which the ride holds.
	var taken := {"id": crash["id"], "placement": ride["placement"].duplicate()}
	assert_eq(store.check_changes([taken]), "That mount is already in use.")
	# Both ways round, they fit.
	var swap := [taken, {"id": ride["id"], "placement": crash["placement"].duplicate()}]
	assert_eq(MountRules.can_mount(KitStore.with_changes(store.doc, swap), "crash_cymbal", crash["id"], ride["placement"]["parent"], "top"), "")
	# Against another base: the floor tom already over the snare stand there
	# is not new.
	var base := KitStore.with_changes(store.doc, [onto_snare])
	assert_eq(store.check_changes([{"id": floor_tom["id"], "params": {"diameter": 14.0}}], base), "")
	# Nothing was changed by checking.
	assert_eq(store.can_undo(), false)


func test_settings_change_through_apply() -> void:
	var store := KitStore.new(StarterKits.build("Rock 5-piece"))
	var before: Dictionary = store.doc.duplicate(true)
	var reasons: Array[String] = []
	store.changed.connect(func(r: String) -> void: reasons.append(r))
	assert_eq(store.apply_changes([{"setting": "drummer.height_cm", "value": 180.0}]), "")
	assert_eq(reasons, ["settings"])
	assert_eq(store.doc["drummer"]["height_cm"], 180.0)
	store.undo()
	assert_eq(store.doc, before)


func test_a_setting_may_not_put_pieces_outside() -> void:
	var doc := StarterKits.build("Rock 5-piece")
	doc["environment"]["room"]["enabled"] = true
	var store := KitStore.new(doc)
	assert_true(RoomFit.outside_ids(store.doc, KitWorld.compute(store.doc)).is_empty(), "setup")
	var squeeze := [{"setting": "environment.room.from_left", "value": 0.2}]
	assert_true(store.check_changes(squeeze).contains("would go through the left wall"), store.check_changes(squeeze))
	var before := KitFile.serialize(store.doc)
	assert_true(store.apply_changes(squeeze) != "")
	assert_eq(KitFile.serialize(store.doc), before)


# --- in front of the hip -----------------------------------------------------

## A 20" bass drum at (x, z) cm with its pedal, the throne at the origin.
func _kick_at(x_cm: float, z_cm: float) -> Dictionary:
	var b := KitBuilder.new()
	b.on_floor("throne", 0, 0)
	var kick := b.on_floor("kick_drum", x_cm, z_cm, 0, {"diameter": 20.0, "depth": 16.0})
	b.on(kick, "pedal", "kick_pedal")
	return b.doc("Kick")


## A pedal beside the right hip: the fix slides its bass drum, and nothing
## else, away from the hip until the pedal is in front of it, on its side of
## the line, and the reach warning is gone.
func test_in_front_fix_slides_the_pedal_away_from_the_hip() -> void:
	var store := KitStore.new(_kick_at(35, -50))
	var kick: String = store.doc["items"][1]["id"]
	var pedal: String = store.doc["items"][2]["id"]
	var m := _m(store.doc)
	var e := Arrangement.entry(m, pedal)
	assert_true(Overlap.check(store.doc, KitWorld.compute(store.doc)).is_empty(), "setup: nothing overlaps")
	var got := _fix_for(store, pedal)
	assert_eq(got.get("tip", {}).get("kind"), "in_front", "setup")
	assert_false(Reach.check(store.doc, KitWorld.compute(store.doc)).is_empty(), "setup: the warning")
	var fix: Array = got.get("fix", [])
	assert_eq(fix.size(), 1, str(fix))
	if fix.size() != 1:
		return
	assert_eq(fix[0].get("id"), kick)
	assert_true(fix[0].has("placement") and not fix[0].has("params"), str(fix[0]))
	assert_eq(store.apply_changes(fix), "")
	var after := _m(store.doc)
	var a := Arrangement.entry(after, pedal)
	assert_eq(a["behind"], 0.0, "in front of the hip")
	assert_eq(a["side"], e["side"])
	var hip: Vector3 = m["body"]["hip_r"]
	var flat := func(c: Vector3) -> float: return Vector2(c.x - hip.x, c.z - hip.z).length()
	assert_true(flat.call(a["centre"]) > flat.call(e["centre"]), "away from the hip")
	assert_eq(Reach.check(store.doc, KitWorld.compute(store.doc)), [])
	assert_eq(_worse(m, after, []), [])
	assert_true(store.undo())
	assert_false(store.can_undo(), "one undo step")


## The hi-hat stand carries the hi-hat cymbals, played every bar, so it is
## never slid: its pedal behind the hip is advice with no Fix.
func test_in_front_on_the_hihat_stand_is_advice_only() -> void:
	var doc := StarterKits.build("Rock 5-piece")
	var stand := _first_of_type(doc, "hihat_stand")
	var m := _m(doc)
	var hip: Vector3 = m["body"]["hip_l"]
	var pedal := Arrangement.entry(m, stand["id"])
	stand["placement"]["x"] = float(stand["placement"]["x"]) + hip.x - (pedal["centre"] as Vector3).x
	stand["placement"]["z"] = float(stand["placement"]["z"]) + hip.z - (pedal["centre"] as Vector3).z + 0.05
	var store := KitStore.new(doc)
	var got := _fix_for(store, stand["id"])
	assert_eq(got.get("tip", {}).get("kind"), "in_front", "setup: %s" % str(got.get("tip", {}).get("text")))
	assert_eq(got.get("fix"), [])


## A floor tom stands on its own legs: played often and set too low, its own
## head height is the fix, and nothing else changes.
func test_floor_tom_height_fix_uses_its_own_legs() -> void:
	var doc := StarterKits.build("Rock 5-piece")
	var tom := _first_of_type(doc, "floor_tom")
	tom["importance"] = "often"
	tom["params"]["batter_height"] = PartRegistry.get_type("floor_tom").param("batter_height").min_value
	var store := KitStore.new(doc)
	var got := _fix_for(store, tom["id"])
	assert_eq(got.get("tip", {}).get("kind"), "height", "setup: %s" % got.get("tip", {}).get("text"))
	var fix: Array = got.get("fix", [])
	assert_eq(fix.size(), 1, str(fix))
	if fix.size() != 1:
		return
	assert_eq(fix[0].get("id"), tom["id"])
	assert_eq((fix[0].get("params", {}) as Dictionary).keys(), ["batter_height"])
	assert_false(fix[0].has("placement"))
	assert_eq(store.apply_changes(fix), "")
	assert_near(Arrangement.entry(_m(store.doc), tom["id"])["height_off"], 0.0, 1e-9)


# --- a lever goes on past a step the store refuses ---------------------------

## Two congas and a cowbell (often) out to the right on a percussion stand:
## sliding the stand toward the drummer goes through the near conga at first
## and clears it further on, which is the fix.
func test_a_slide_goes_on_past_a_refused_step() -> void:
	var b := KitBuilder.new()
	b.on_floor("throne", 0, 35)
	b.on_floor("conga", -40, -10)
	b.on_floor("conga", 55, -40)
	var ps := b.on_floor("percussion_stand", 95, -30, 0, {"height": 100.0})
	b.on(ps, "post", "cowbell")
	var doc := b.doc("Congas")
	var bell := _first_of_type(doc, "cowbell")
	bell["importance"] = "often"
	var store := KitStore.new(doc)
	var world := KitWorld.compute(store.doc)
	var m := Arrangement.measure(store.doc, world)
	var ctx := ArrangementFix._context(store.doc, world, m)
	var first: Array = ArrangementFix._too_far(ctx, bell["id"])
	assert_eq(first.size(), 1, "setup: one lever, the slide")
	if first.size() == 1:
		assert_true(store.check_changes(first[0]["changes"]) != "", "setup: its first step goes through the conga")
	var got := _fix_for(store, bell["id"])
	assert_eq(got.get("tip", {}).get("kind"), "too_far", "setup")
	var fix: Array = got.get("fix", [])
	assert_eq(_changed_ids(fix), [ps], str(fix))
	if fix.is_empty():
		return
	assert_eq(store.apply_changes(fix), "")
	var after := _m(store.doc)
	assert_true(float(Arrangement.entry(after, bell["id"])["over"]) < 1e-6, "in its zone")
	assert_eq(_worse(m, after, []), [])
	assert_true(Overlap.check(store.doc, KitWorld.compute(store.doc)).is_empty(), "nothing overlaps")


## Rock for a 150 cm drummer with every piece played every bar: most first
## steps go through something, and still some tip gets a Fix.
func test_crowded_kit_still_gets_a_fix() -> void:
	var doc := StarterKits.build("Rock 5-piece")
	doc["drummer"]["height_cm"] = 150.0
	for it in doc["items"]:
		if Importance.playable(it["type"]):
			it["importance"] = "every_bar"
	var store := KitStore.new(doc)
	var world := KitWorld.compute(store.doc)
	var m := Arrangement.measure(store.doc, world)
	var list := Arrangement.tips(store.doc, world, m)
	assert_true(list.size() >= 3, "setup: %d tips" % list.size())
	var fixed := []
	for tip in list:
		var fix := ArrangementFix.find(store, world, m, tip)
		if not fix.is_empty():
			fixed.append(tip["text"])
			assert_eq(store.check_changes(fix), "", tip["text"])
	assert_true(fixed.size() >= 1, "no fix among %s" % str(list.map(func(t: Dictionary) -> String: return t["text"])))


## Fusion for a 175 cm drummer with every piece played every bar: the
## 12 in rack tom's stand slides into the bass drum, then the tom into the
## 10 in tom, and further on it is clear: the Fix is that further slide.
func test_a_starter_kit_fix_past_two_refused_steps() -> void:
	var doc := StarterKits.build("Fusion")
	doc["drummer"]["height_cm"] = 175.0
	for it in doc["items"]:
		if Importance.playable(it["type"]):
			it["importance"] = "every_bar"
	var tom := {}
	for it in doc["items"]:
		if it["type"] == "rack_tom" and float(it["params"]["diameter"]) == 12.0:
			tom = it
	assert_false(tom.is_empty(), "setup: the 12 in tom")
	if tom.is_empty():
		return
	var store := KitStore.new(doc)
	var m := _m(store.doc)
	var got := _fix_for(store, tom["id"])
	assert_eq(got.get("tip", {}).get("kind"), "too_far", "setup")
	var fix: Array = got.get("fix", [])
	assert_eq(fix.size(), 1, str(fix))
	if fix.is_empty():
		return
	assert_true(fix[0].has("placement"), "a slide: %s" % str(fix))
	assert_eq(store.apply_changes(fix), "")
	var after := _m(store.doc)
	assert_true(float(Arrangement.entry(after, tom["id"])["over"]) < float(Arrangement.entry(m, tom["id"])["over"]), "nearer")
	assert_eq(_worse(m, after, []), [])


## A starter kit for a drummer `height_cm` tall, every piece played every bar.
func _every_bar(name: String, height_cm: float) -> Dictionary:
	var doc := StarterKits.build(name)
	doc["drummer"]["height_cm"] = height_cm
	for it in doc["items"]:
		if Importance.playable(it["type"]):
			it["importance"] = "every_bar"
	return doc


## Every lever the too_far tip about `pid` has, each stepped through all its
## steps: the candidates the store passes, cheapest first.
func _clean_candidates(store: KitStore, world: Dictionary, m: Dictionary, pid: String) -> Array:
	var ctx := ArrangementFix._context(store.doc, world, m)
	var out := []
	for first in ArrangementFix._too_far(ctx, pid):
		var lever: Dictionary = first["lever"]
		var ways := 1 if first["changes"][0].has("placement") else 2
		for way in ways:
			for k in range(1, int(lever["n"]) + 1):
				var r: Dictionary = (lever["try"] as Callable).call(way, k, k - 1, true)
				if not r.is_empty() and not r["c"].is_empty() and store.check_changes(r["c"]["changes"]) == "":
					out.append(r["c"])
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["cost"] < b["cost"])
	return out


## Crowded starter kits whose first steps go through other pieces, one
## further step on the same lever being clean (the final review's cases):
## the Fix is there, and no clean step of any lever is smaller.
func test_a_continued_fix_is_the_smallest_clean_step() -> void:
	for case in [["Fusion", 150.0, "crash_cymbal", 18.0], ["Fusion", 150.0, "rack_tom", 12.0],
			["Jazz 4-piece", 175.0, "crash_ride_cymbal", 18.0], ["Hybrid", 150.0, "multi_pad", 0.0]]:
		var store := KitStore.new(_every_bar(case[0], case[1]))
		var piece := {}
		for it in store.doc["items"]:
			if it["type"] == case[2] and (case[3] == 0.0 or float(it["params"].get("size", it["params"].get("diameter", 0.0))) == case[3]):
				piece = it
				break
		var label := "%s %d cm, %s" % [case[0], case[1], case[2]]
		assert_false(piece.is_empty(), "setup: %s" % label)
		if piece.is_empty():
			continue
		var world := KitWorld.compute(store.doc)
		var m := Arrangement.measure(store.doc, world)
		var got := _fix_for(store, piece["id"])
		assert_eq(got.get("tip", {}).get("kind"), "too_far", "setup: %s" % label)
		var clean := _clean_candidates(store, world, m, piece["id"])
		assert_false(clean.is_empty(), "setup: %s has a clean step" % label)
		if clean.is_empty():
			continue
		var fix: Array = got.get("fix", [])
		assert_false(fix.is_empty(), "%s: no Fix, though a step %.0f is clean" % [label, clean[0]["cost"]])
		var cost := -1.0
		for c in clean:
			if c["changes"] == fix:
				cost = c["cost"]
				break
		assert_true(cost >= 0.0 and cost <= float(clean[0]["cost"]) + 0.5,
			"%s: the Fix costs %.1f, the smallest clean step %.1f" % [label, cost, clean[0]["cost"]])


## A slide's candidate is the kit worked out where the stand lands: on a
## riser the same as working the whole kit out again.
func test_a_slide_world_is_the_kit_worked_out() -> void:
	var slides := 0
	for width in [1.6, 2.0]:
		var doc := _riser_doc(width, 0.0)
		var crash := _first_of_type(doc, "crash_cymbal")
		var world := KitWorld.compute(doc)
		var m := Arrangement.measure(doc, world)
		var ctx := ArrangementFix._context(doc, world, m)
		var chain := ArrangementFix._chain(ctx, crash["id"])
		var c := ArrangementFix._slide(ctx, crash["id"], chain[-1], ArrangementFix._metric("too_far", m["body"]))
		if c.is_empty():
			continue
		slides += 1
		var full := KitWorld.compute(c["variant"])
		for id in full["xforms"]:
			var a: Transform3D = c["world"]["xforms"][id]
			var b: Transform3D = full["xforms"][id]
			assert_true(a.origin.distance_to(b.origin) < 1e-4 and a.basis.is_equal_approx(b.basis), "%.1f m riser: %s" % [width, id])
	assert_true(slides > 0, "setup: a slide candidate")


## Metal for a 150 cm drummer: the hi-hat's slide moves the whole drum rack,
## and every step of it leaves some piece on the rack worse. Ruling that out
## step after step is still quick.
func test_a_fix_on_a_big_rack_is_fast() -> void:
	var store := KitStore.new(StarterKits.build("Metal double-kick"))
	store.doc["drummer"]["height_cm"] = 150.0
	var world := KitWorld.compute(store.doc)
	Overlap.check(store.doc, world)
	var m := Arrangement.measure(store.doc, world)
	var hats := _first_of_type(store.doc, "hihat_cymbals")
	var tip := {}
	for t in Arrangement.tips(store.doc, world, m):
		if (t["ids"] as PackedStringArray).has(hats["id"]):
			tip = t
	assert_eq(tip.get("kind"), "too_far", "setup")
	if tip.is_empty():
		return
	var work := func() -> void: ArrangementFix.find(store, world, m, tip)
	var best := INF
	var runs := 0
	while runs < 3 or (best >= 20.0 and runs < 7):
		best = minf(best, KitStats.timed(work))
		runs += 1
	assert_true(best < 20.0, "%.2f ms at the reference speed (budget 20, best of %d)" % [best, runs])


## The kit's stage "level" warnings (StageChecks.levels) as {key: message}.
func _levels(doc: Dictionary) -> Dictionary:
	var out := {}
	for w in StageChecks.levels(doc, KitWorld.compute(doc)):
		out[StageChecks.key_of(w)] = w["message"]
	return out


## A tip's Fix never moves a piece half off the riser or onto two levels
## (the design: a Fix keeps a piece on a deck at the same level). On a 2 m
## metric riser, a stand pushed 0.6 m out gets a "past easy reach" tip: its
## Fix is refused anything that adds a level warning. The Rock crash's boom
## cymbal stand, the Metal gong stand and the Hybrid multi-pad's snare stand
## each got one before.
func test_a_fix_keeps_a_stand_on_the_riser() -> void:
	for c in [["Rock 5-piece", "boom_cymbal_stand"], ["Metal double-kick", "gong_stand"], ["Hybrid", "snare_stand"]]:
		var s := KitStore.new(StarterKits.build(c[0]))
		s.set_setting("environment.deck_set", "metric")
		s.set_setting("environment.mode", "stage")
		s.set_setting("environment.riser.enabled", true)
		s.set_setting("environment.riser.width", 2.0)
		s.set_setting("environment.riser.depth", 2.0)
		var tips := 0
		for stand in s.doc["items"].filter(func(it: Dictionary) -> bool: return it["type"] == c[1]):
			var base := KitStore.new(s.doc)
			var p: Dictionary = KitDoc.find_item(base.doc, stand["id"])["placement"]
			var out := Vector2(float(p["x"]), float(p["z"])).normalized() * 0.6
			base.move_floor(PackedStringArray([stand["id"]]), out.x, out.y)
			var world := KitWorld.compute(base.doc)
			var m := Arrangement.measure(base.doc, world)
			var before := _levels(base.doc)
			for tip in Arrangement.tips(base.doc, world, m):
				tips += 1
				var changes := ArrangementFix.find(base, world, m, tip)
				if changes.is_empty():
					continue
				var after := _levels(KitStore.with_changes(base.doc, changes))
				var new := []
				for k in after:
					if not before.has(k):
						new.append(after[k])
				assert_eq(new, [], "%s, %s pushed out: the Fix for '%s'" % [c[0], c[1], tip.get("text", tip["kind"])])
		assert_true(tips > 0, "setup: %s has a tip to fix" % c[0])
