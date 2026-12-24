extends TestCase
## Mic up the kit, the mics: which pieces get one, where each goes, and that
## every mic and holder passes the checks a change by hand must pass.

## Mic up's answers, worked out once for the file, by kit, choice and walls:
## {"before": the kit before, "after": the kit after, "result": run's answer}.
static var _runs := {}


func before_each() -> void:
	Detail.set_level("normal")


func _mic_up(kit_name: String, choice: String = MicUp.EVERY, walls := false) -> Dictionary:
	var key := "%s|%s|%s" % [kit_name, choice, walls]
	if not _runs.has(key):
		var store := KitStore.new(StarterKits.build(kit_name))
		if walls:
			store.set_setting("environment.room.enabled", true)
		var before := store.doc.duplicate(true)
		var r := MicUp.run(store, KitWorld.compute(store.doc), choice, false)
		_runs[key] = {"before": before, "after": store.doc, "result": r}
	return _runs[key]


func _first(doc: Dictionary, type_id: String) -> Dictionary:
	for it in doc["items"]:
		if it["type"] == type_id:
			return it
	fail("no %s" % type_id)
	return {}


func _mic_ids(doc: Dictionary) -> Array:
	return doc["items"].filter(func(it: Dictionary) -> bool: return Microphone.CONFIGS.has(it["type"])).map(
		func(it: Dictionary) -> String: return it["id"])


## mic id -> its pickup ({"piece", "label"}).
func _pickups(doc: Dictionary, world: Dictionary) -> Dictionary:
	return InputList.pickups(doc, world, _mic_ids(doc))


## The mic picking up piece `id`.
func _mic_for(doc: Dictionary, world: Dictionary, id: String) -> Dictionary:
	var picks := _pickups(doc, world)
	for mic in picks:
		if picks[mic]["piece"] == id:
			return KitDoc.find_item(doc, mic)
	fail("nothing picks up %s" % id)
	return {}


## The mic labelled `label` ("Overhead L").
func _mic_labelled(doc: Dictionary, world: Dictionary, label: String) -> Dictionary:
	var picks := _pickups(doc, world)
	for mic in picks:
		if picks[mic]["label"] == label:
			return KitDoc.find_item(doc, mic)
	fail("no %s mic" % label)
	return {}


## The type of what `item` is mounted on.
func _holder(doc: Dictionary, item: Dictionary) -> String:
	return KitDoc.find_item(doc, item["placement"].get("parent", "")).get("type", "")


## The world front {"pos", "dir"} of mic `id`.
func _front(doc: Dictionary, world: Dictionary, id: String) -> Dictionary:
	var it := KitDoc.find_item(doc, id)
	var front: Dictionary = PartRegistry.get_type(it["type"]).front(it["params"])
	var t: Transform3D = world["xforms"][id]
	return {"pos": t * (front["pos"] as Vector3), "dir": (t.basis * (front["dir"] as Vector3)).normalized()}


## Piece `item`'s first hand strike point in the world: {"pos", "normal", "radius"}.
func _head(world: Dictionary, item: Dictionary) -> Dictionary:
	var sp: Dictionary = PartRegistry.get_type(item["type"]).strike_points(item["params"])[0]
	var t: Transform3D = world["xforms"][item["id"]]
	return {"pos": t * (sp["pos"] as Vector3), "normal": (t.basis * (sp["normal"] as Vector3)).normalized(),
		"radius": float(sp["radius"])}


func _degrees_between(a: Vector3, b: Vector3) -> float:
	return rad_to_deg(a.normalized().angle_to(b.normalized()))


## The hoop sockets of drum `item`.
func _hoops(item: Dictionary) -> Array:
	return PartRegistry.get_type(item["type"]).sockets(item["params"]).filter(
		func(s: Socket) -> bool: return s.kind == Socket.HOOP)


func test_every_drum_on_every_starter_kit_gets_a_mic() -> void:
	for kit in StarterKits.names():
		var run := _mic_up(kit)
		var after: Dictionary = run["after"]
		var skipped: PackedStringArray = run["result"]["skipped"]
		var picks := _pickups(after, KitWorld.compute(after))
		var count := {}
		var labels := []
		for mic in picks:
			count[picks[mic]["piece"]] = int(count.get(picks[mic]["piece"], 0)) + 1
			labels.append(picks[mic]["label"])
		for it in run["before"]["items"]:
			var t := PartRegistry.get_type(it["type"])
			if t.category != "drums" or skipped.has(t.parts_label(it["params"], "in")):
				continue
			# Tube toms get a mic on each tube's hoop; any other drum one mic.
			var wanted := 1
			if it["type"] == "tube_toms":
				wanted = _hoops(it).size()
				for s in _hoops(it):
					var on: Array = after["items"].filter(func(m: Dictionary) -> bool:
						return m["placement"].get("parent", "") == it["id"] and m["placement"].get("socket", "") == s.id)
					assert_eq(on.size(), 1, "%s: tube toms, %s" % [kit, s.id])
			assert_eq(count.get(it["id"], 0), wanted, "%s: %s" % [kit, t.parts_label(it["params"], "in")])
		assert_eq(skipped, PackedStringArray(), kit)
		assert_eq(labels.count("Overhead L"), 1, "%s: %s" % [kit, labels])
		assert_eq(labels.count("Overhead R"), 1, "%s: %s" % [kit, labels])


func test_mic_up_passes_every_check() -> void:
	var cases: Array = []
	for kit in StarterKits.names():
		cases.append(_mic_up(kit))
	# With the walls on as well, where the room can turn a spot down.
	cases.append(_mic_up("Rock 5-piece", MicUp.EVERY, true))
	for run in cases:
		var before: Dictionary = run["before"]
		var after: Dictionary = run["after"]
		var kit: String = before["name"]
		var world_before := KitWorld.compute(before)
		var world := KitWorld.compute(after)
		assert_true(int(run["result"]["placed"]) > 0, kit)
		var had := {}
		for w in Overlap.check(before, world_before):
			had[Overlap.key_of(w["ids"][0], w["ids"][1])] = true
		for w in Overlap.check(after, world):
			assert_true(had.has(Overlap.key_of(w["ids"][0], w["ids"][1])), "%s: %s" % [kit, w["message"]])
		assert_eq(MicChecks.check(after, world), [] as Array[Dictionary], kit)
		assert_eq(RoomFit.warnings(after, world), RoomFit.warnings(before, world_before), kit)


func test_kick_mic_is_5_cm_off_the_front_head() -> void:
	var after: Dictionary = _mic_up("Rock 5-piece")["after"]
	var world := KitWorld.compute(after)
	var kick := _first(after, "kick_drum")
	var mic := _mic_for(after, world, kick["id"])
	assert_eq([mic.get("type"), _holder(after, mic)], ["kick_mic", "short_boom_mic_stand"])
	if mic.is_empty():
		return
	var xform: Transform3D = world["xforms"][kick["id"]]
	var batter := (PartRegistry.get_type("kick_drum") as KickDrum).batter_centre(kick["params"])
	var head := xform * Vector3(batter.x, batter.y, -batter.z)
	var toward_drummer := (xform.basis * Vector3.BACK).normalized()
	var front := _front(after, world, mic["id"])
	assert_vec_near(front["pos"], head - toward_drummer * 0.05, 0.005)
	assert_true(_degrees_between(front["dir"], head - front["pos"]) < 1.0, "dir %s" % front["dir"])


func test_snare_mic_is_at_the_rim_above_the_head() -> void:
	var after: Dictionary = _mic_up("Rock 5-piece")["after"]
	var world := KitWorld.compute(after)
	var snare := _first(after, "snare_drum")
	var mic := _mic_for(after, world, snare["id"])
	assert_eq([mic.get("type"), _holder(after, mic)], ["instrument_mic", "drum_rim_clip"])
	if mic.is_empty():
		return
	assert_eq(KitDoc.find_item(after, mic["placement"]["parent"])["placement"]["parent"], snare["id"], "clipped to the snare")
	var head := _head(world, snare)
	var front := _front(after, world, mic["id"])
	var rel: Vector3 = front["pos"] - head["pos"]
	var up: float = rel.dot(head["normal"])
	assert_true(up >= 0.03 and up <= 0.05, "%.3f m above the head" % up)
	var out: float = (rel - head["normal"] * up).length() / float(head["radius"])
	assert_true(out >= 0.75 and out <= 1.05, "%.2f of the radius out" % out)
	assert_true(_degrees_between(front["dir"], head["pos"] - front["pos"]) < 15.0, "dir %s" % front["dir"])


func test_hihat_mic_is_12_cm_above_on_the_far_side() -> void:
	var after: Dictionary = _mic_up("Rock 5-piece")["after"]
	var world := KitWorld.compute(after)
	var hats := _first(after, "hihat_cymbals")
	var mic := _mic_for(after, world, hats["id"])
	assert_eq([mic.get("type"), _holder(after, mic)], ["pencil_condenser", "boom_mic_stand"])
	if mic.is_empty():
		return
	var top := _head(world, hats)
	var front := _front(after, world, mic["id"])
	var rel: Vector3 = front["pos"] - top["pos"]
	assert_near(rel.y, 0.12, 0.005, "height above the top cymbal")
	assert_near(Vector2(rel.x, rel.z).length(), 0.6 * float(top["radius"]), 0.005, "out from its middle")
	var frame := (BodyDims.for_kit(after, world)["xform"] as Transform3D).affine_inverse()
	assert_true((frame * front["pos"]).z < (frame * top["pos"]).z, "on the half away from the drummer")
	assert_true(_degrees_between(front["dir"], Vector3.DOWN) < 1.0, "straight down: %s" % front["dir"])


func test_overheads_are_equidistant_from_the_snare() -> void:
	for kit in StarterKits.names():
		var run := _mic_up(kit)
		var before: Dictionary = run["before"]
		var after: Dictionary = run["after"]
		var world := KitWorld.compute(after)
		var snare: Vector3 = _head(world, _first(after, "snare_drum"))["pos"]
		var top := -INF
		for it in before["items"]:
			var t := PartRegistry.get_type(it["type"])
			if t.category == "cymbals":
				for sp in t.strike_points(it["params"]):
					top = maxf(top, ((world["xforms"][it["id"]] as Transform3D) * (sp["pos"] as Vector3)).y)
		var footprint := Footprint.compute(before, KitWorld.compute(before))
		var distances: Array[float] = []
		for label in ["Overhead L", "Overhead R"]:
			var mic := _mic_labelled(after, world, label)
			if mic.is_empty():
				continue
			assert_eq([mic["type"], _holder(after, mic)], ["pencil_condenser", "overhead_boom_stand"], "%s: %s" % [kit, label])
			var front: Vector3 = _front(after, world, mic["id"])["pos"]
			distances.append(front.distance_to(snare))
			var rise := front.y - top
			assert_true(rise >= 0.60 and rise <= 0.80, "%s: %s %.2f m above the highest cymbal" % [kit, label, rise])
			var stand := KitDoc.find_item(after, mic["placement"]["parent"])
			var foot := Vector2(stand["placement"]["x"], stand["placement"]["z"])
			assert_false(footprint.has_point(foot), "%s: %s's stand at %s, inside %s" % [kit, label, foot, footprint])
		assert_eq(distances.size(), 2, kit)
		if distances.size() == 2:
			assert_true(absf(distances[0] - distances[1]) < 0.02, "%s: %s from the snare" % [kit, distances])


## The X-hat on its closed hi-hat arm is left to the overheads.
func test_only_a_hihat_with_a_pedal_gets_a_hihat_mic() -> void:
	var after: Dictionary = _mic_up("Fusion")["after"]
	var world := KitWorld.compute(after)
	var hats: Array = after["items"].filter(func(it: Dictionary) -> bool: return it["type"] == "hihat_cymbals")
	assert_eq(hats.size(), 2, "setup: Fusion has an X-hat")
	var picks := _pickups(after, world)
	var heard := picks.values().filter(func(p: Dictionary) -> bool: return p["label"] == "Hi-hat 1").map(
		func(p: Dictionary) -> String: return p["piece"])
	var pedal: Array = hats.filter(func(it: Dictionary) -> bool: return _holder(after, it) != "closed_hihat_arm")
	assert_eq(heard, [pedal[0]["id"]])


## Mic up on a throne with pieces of `types` before it: {"doc", "world",
## "ids" (type -> id), "result"}.
func _percussion(types: Array) -> Dictionary:
	var b := KitBuilder.new()
	b.on_floor("throne", 0, 60)
	var ids := {}
	var spots := [Vector2(-70, -20), Vector2(0, -60), Vector2(80, -20)]
	for i in types.size():
		ids[types[i]] = b.on_floor(types[i], spots[i].x, spots[i].y)
	var store := KitStore.new(b.doc("t"))
	var r := MicUp.run(store, KitWorld.compute(store.doc), MicUp.EVERY, false)
	return {"doc": store.doc, "world": KitWorld.compute(store.doc), "ids": ids, "result": r}


## Heads `heads` (_head's) as one: their middle and their normal.
func _middle(heads: Array) -> Array:
	var pos := Vector3.ZERO
	var normal := Vector3.ZERO
	for h in heads:
		pos += h["pos"]
		normal += h["normal"]
	return [pos / heads.size(), normal.normalized()]


func _all_heads(world: Dictionary, item: Dictionary) -> Array:
	var t: Transform3D = world["xforms"][item["id"]]
	return PartRegistry.get_type(item["type"]).strike_points(item["params"]).map(func(sp: Dictionary) -> Dictionary:
		return {"pos": t * (sp["pos"] as Vector3), "normal": (t.basis * (sp["normal"] as Vector3)).normalized()})


func test_hand_drums_get_a_mic_10_cm_out_from_the_head() -> void:
	var k := _percussion(["conga", "bongos", "djembe"])
	var doc: Dictionary = k["doc"]
	var world: Dictionary = k["world"]
	assert_eq(k["result"]["skipped"], PackedStringArray())
	assert_eq(MicChecks.check(doc, world), [] as Array[Dictionary])
	for type in ["conga", "djembe"]:
		var drum := KitDoc.find_item(doc, k["ids"][type])
		var mic := _mic_for(doc, world, drum["id"])
		assert_eq([mic.get("type"), _holder(doc, mic)], ["instrument_mic", "short_boom_mic_stand"], type)
		if mic.is_empty():
			continue
		var head := _head(world, drum)
		var front := _front(doc, world, mic["id"])
		var rel: Vector3 = front["pos"] - head["pos"]
		var out: float = rel.dot(head["normal"])
		assert_near(out, 0.10, 0.005, "%s: out along the head's normal" % type)
		var flat: Vector3 = rel - head["normal"] * out
		assert_near(flat.length(), head["radius"], 0.005, "%s: over the rim" % type)
		var stand := KitDoc.find_item(doc, mic["placement"]["parent"])
		var foot := Vector3(stand["placement"]["x"] - head["pos"].x, 0, stand["placement"]["z"] - head["pos"].z)
		assert_true(flat.dot(foot) > 0.0, "%s: on the stand's side" % type)
		assert_true(_degrees_between(front["dir"], head["pos"] - front["pos"]) < 1.0, "%s: aimed at the centre" % type)
	# One mic for the bongos, 10 cm over the middle of the pair: too high for
	# a short boom, so on a boom stand.
	var bongos := KitDoc.find_item(doc, k["ids"]["bongos"])
	var picks := _pickups(doc, world)
	assert_eq(picks.values().filter(func(p: Dictionary) -> bool: return p["piece"] == bongos["id"]).size(), 1)
	var mic := _mic_for(doc, world, bongos["id"])
	assert_eq([mic.get("type"), _holder(doc, mic)], ["instrument_mic", "boom_mic_stand"])
	if mic.is_empty():
		return
	var pair := _middle(_all_heads(world, bongos))
	var front := _front(doc, world, mic["id"])
	assert_vec_near(front["pos"], pair[0] + pair[1] * 0.10, 0.005)
	assert_true(_degrees_between(front["dir"], pair[0] - front["pos"]) < 1.0, "aimed at the middle")


func test_timbales_and_tenors_get_one_mic_for_all_their_heads() -> void:
	var k := _percussion(["timbales", "marching_tenors", "timpani"])
	var doc: Dictionary = k["doc"]
	var world: Dictionary = k["world"]
	assert_eq(k["result"]["skipped"], PackedStringArray())
	assert_eq(MicChecks.check(doc, world), [] as Array[Dictionary])
	var picks := _pickups(doc, world)
	for type in ["timbales", "marching_tenors", "timpani"]:
		var heard := picks.values().filter(func(p: Dictionary) -> bool: return p["piece"] == k["ids"][type])
		assert_eq(heard.size(), 1, type)
	# The timbales' clip-on, on the first hoop, aimed at the middle of the pair.
	var timbales := KitDoc.find_item(doc, k["ids"]["timbales"])
	var mic := _mic_for(doc, world, timbales["id"])
	assert_eq([mic.get("type"), mic.get("placement", {}).get("parent"), mic.get("placement", {}).get("socket")],
		["clip_on_drum_mic", timbales["id"], "hoop_1"])
	if not mic.is_empty():
		var front := _front(doc, world, mic["id"])
		assert_true(_degrees_between(front["dir"], _middle(_all_heads(world, timbales))[0] - front["pos"]) < 1.0, "aimed between them")
	# The tenors' one mic, 10 cm out from the middle of their four heads.
	var tenors := KitDoc.find_item(doc, k["ids"]["marching_tenors"])
	mic = _mic_for(doc, world, tenors["id"])
	if not mic.is_empty():
		var four := _middle(_all_heads(world, tenors))
		var front := _front(doc, world, mic["id"])
		assert_vec_near(front["pos"], four[0] + four[1] * 0.10, 0.005)
		assert_true(_degrees_between(front["dir"], four[0] - front["pos"]) < 1.0, "aimed at the middle")


func test_targets_are_in_input_order() -> void:
	var doc := StarterKits.build("Rock 5-piece")
	var world := KitWorld.compute(doc)
	var toms: Array = doc["items"].filter(func(it: Dictionary) -> bool: return it["type"] == "rack_tom")
	toms.sort_custom(func(p: Dictionary, q: Dictionary) -> bool: return p["params"]["diameter"] < q["params"]["diameter"])
	var expected: Array = [
		{"piece": _first(doc, "kick_drum")["id"], "rule": "kick"},
		{"piece": _first(doc, "snare_drum")["id"], "rule": "snare"},
		{"piece": _first(doc, "hihat_cymbals")["id"], "rule": "hihat"},
		{"piece": toms[0]["id"], "rule": "tom"},
		{"piece": toms[1]["id"], "rule": "tom"},
		{"piece": _first(doc, "floor_tom")["id"], "rule": "tom"},
		{"piece": "", "rule": "overhead_l"},
		{"piece": "", "rule": "overhead_r"},
	]
	assert_eq(MicUp.targets(doc, world, MicUp.EVERY), expected)
	assert_eq(MicUp.targets(doc, world, MicUp.BASICS), [expected[0], expected[1], expected[6], expected[7]])


func test_basics_places_four_mics() -> void:
	var run := _mic_up("Rock 5-piece", MicUp.BASICS)
	var after: Dictionary = run["after"]
	assert_eq(run["result"]["placed"], 4)
	var labels: Array = _pickups(after, KitWorld.compute(after)).values().map(func(p: Dictionary) -> String: return p["label"])
	labels.sort()
	assert_eq(labels, ["Kick", "Overhead L", "Overhead R", "Snare"])


## Basics mics the snare by the throne and leaves Fusion's side snare to Every.
func test_basics_mics_only_the_main_snare() -> void:
	var run := _mic_up("Fusion", MicUp.BASICS)
	var after: Dictionary = run["after"]
	assert_eq([run["result"]["placed"], run["result"]["skipped"]], [4, PackedStringArray()])
	var main: Array = after["items"].filter(func(it: Dictionary) -> bool:
		return it["type"] == "snare_drum" and float(it["params"]["diameter"]) == 14.0)
	var heard: Array = _pickups(after, KitWorld.compute(after)).values().map(func(p: Dictionary) -> String:
		return p["label"] if p["piece"] == "" else p["piece"])
	heard.sort()
	var expected: Array = [_first(after, "kick_drum")["id"], main[0]["id"], "Overhead L", "Overhead R"]
	expected.sort()
	assert_eq(heard, expected)


## A tube left without a mic gets one on the next press, and the rest keep theirs.
func test_a_second_press_mics_a_tube_left_without_one() -> void:
	var doc: Dictionary = _mic_up("Metal double-kick")["after"].duplicate(true)
	var world := KitWorld.compute(doc)
	var tubes := _first(doc, "tube_toms")
	var picks := _pickups(doc, world)
	var on_tubes: Array = picks.keys().filter(func(id: String) -> bool: return picks[id]["piece"] == tubes["id"])
	assert_eq(on_tubes.size(), 4, "setup: a mic on each tube")
	if on_tubes.size() < 2:
		return
	var gone: String = on_tubes[1]
	doc["items"] = doc["items"].filter(func(it: Dictionary) -> bool: return it["id"] != gone)
	var store := KitStore.new(doc)
	var r := MicUp.run(store, KitWorld.compute(store.doc), MicUp.EVERY, false)
	assert_eq([r["placed"], r["skipped"], r["message"]], [1, PackedStringArray(), "Placed 1 mic."])
	world = KitWorld.compute(store.doc)
	var mic := KitDoc.find_item(store.doc, r["ids"][-1]) if not r["ids"].is_empty() else {}
	assert_eq(mic.get("type"), "clip_on_drum_mic")
	if not mic.is_empty():
		assert_eq(InputList.pickup(store.doc, world, mic["id"]), picks[gone], "the tube left without a mic")


## Metal's tube mics each have a row of their own: no two rows pick up the same.
func test_no_two_rows_pick_up_the_same_after_mic_up() -> void:
	var after: Dictionary = _mic_up("Metal double-kick")["after"]
	var world := KitWorld.compute(after)
	var rows := InputList.rows(after, world)
	var on_tubes: Array = rows.filter(func(row: Dictionary) -> bool:
		return _holder(after, KitDoc.find_item(after, row["id"])) == "tube_toms").map(
		func(row: Dictionary) -> String: return row["picks_up"])
	assert_eq(on_tubes.size(), 8, "a row for each tube")
	assert_eq(on_tubes.filter(func(label: String) -> bool: return on_tubes.count(label) > 1), [], "tube rows: %s" % [on_tubes])
	var labels: Array = rows.map(func(row: Dictionary) -> String: return row["picks_up"])
	assert_eq(labels.filter(func(label: String) -> bool: return labels.count(label) > 1), [], "rows: %s" % [labels])


func test_running_it_again_adds_nothing() -> void:
	for kit in StarterKits.names():
		var after: Dictionary = _mic_up(kit)["after"]
		assert_eq(MicUp.targets(after, KitWorld.compute(after), MicUp.EVERY), [] as Array[Dictionary], kit)
	var store := KitStore.new(_mic_up("Rock 5-piece")["after"])
	var world := KitWorld.compute(store.doc)
	var before := store.doc.duplicate(true)
	assert_eq(MicUp.targets(store.doc, world, MicUp.EVERY), [] as Array[Dictionary])
	var r := MicUp.run(store, world, MicUp.EVERY, false)
	assert_eq([r["placed"], r["skipped"], r["ids"]], [0, PackedStringArray(), PackedStringArray()])
	assert_eq(r["message"], "Every piece already has a mic.")
	assert_eq(store.doc, before)
	assert_false(store.can_undo(), "no undo step for nothing")


func test_it_keeps_the_mics_already_there() -> void:
	var store := KitStore.new(StarterKits.build("Rock 5-piece"))
	var world := KitWorld.compute(store.doc)
	var snare := _first(store.doc, "snare_drum")
	var head := _head(world, snare)
	var hoop := KitWorld.socket_world(store.doc, world, snare["id"], "hoop", 0.5)
	var front_at: Vector3 = head["pos"] + hoop.basis.z.normalized() * (float(head["radius"]) * 0.9) + head["normal"] * 0.04
	var aim := MicAim.on_rim(store.doc, world, snare["id"], "hoop", 0.5, "instrument_mic", head["pos"], front_at)
	assert_false(aim.is_empty(), "setup")
	if aim.is_empty():
		return
	var mic_params: Dictionary = aim["mic"]["params"].duplicate()
	mic_params["plug"] = ""
	var added := store.try_add([
		{"ref": "c", "type": "drum_rim_clip", "params": aim["clip"]["params"], "placement": aim["clip"]["placement"]},
		{"type": "instrument_mic", "params": mic_params, "placement": {"kind": "mount", "parent_ref": "c", "socket": "clip", "spin": aim["mic"]["spin"]}},
	])
	assert_eq(added["reason"], "", "setup")
	store.commit(added["work"])
	world = KitWorld.compute(store.doc)
	var mic: Dictionary = KitDoc.find_item(store.doc, added["ids"][1]).duplicate(true)
	assert_eq(InputList.pickup(store.doc, world, mic["id"])["label"], "Snare", "setup")
	MicUp.run(store, world, MicUp.EVERY, false)
	world = KitWorld.compute(store.doc)
	assert_eq(KitDoc.find_item(store.doc, mic["id"]), mic, "kept as it was")
	var picks := _pickups(store.doc, world)
	var on_snare := picks.keys().filter(func(id: String) -> bool: return picks[id]["piece"] == snare["id"])
	assert_eq(on_snare, [mic["id"]], "no second snare mic")
	assert_true(picks.size() > 2, "the rest of the kit was miked")


func test_message() -> void:
	assert_eq(MicUp.message({"placed": 11, "skipped": PackedStringArray(["Floor tom 18 × 16 in"])}),
		"Placed 11 mics. No clean spot for: Floor tom 18 × 16 in.")
	assert_eq(MicUp.message({"placed": 1, "skipped": PackedStringArray()}), "Placed 1 mic.")
	assert_eq(MicUp.message({"placed": 0, "skipped": PackedStringArray()}), "Every piece already has a mic.")
	assert_eq(MicUp.message({"placed": 3, "skipped": PackedStringArray(["Conga 11.75 in", "Overhead R"])}),
		"Placed 3 mics. No clean spot for: Conga 11.75 in, Overhead R.")


func test_mic_up_is_quick() -> void:
	var store := KitStore.new(StarterKits.build("Metal double-kick"))
	var world := KitWorld.compute(store.doc)
	var before := store.doc.duplicate(true)
	var placed := [0]
	var work := func() -> void: placed[0] = MicUp.plan(store, world, MicUp.EVERY, false)["placed"]
	var best := INF
	var runs := 0
	while runs < 1 or (best >= 3000.0 and runs < 7):
		best = minf(best, KitStats.timed(work))
		runs += 1
	assert_true(placed[0] >= 18, "%d mics placed" % placed[0])
	assert_eq(store.doc, before, "plan leaves the kit as it was")
	assert_true(best < 3000.0, "%.0f ms at the reference speed (budget 3000, best of %d)" % [best, runs])
