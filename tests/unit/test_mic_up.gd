extends TestCase
## Mic up the kit, the mics: which pieces get one, where each goes, and that
## every mic and holder passes the checks a change by hand must pass.

## Mic up's answers, worked out once for the file, by kit, choice and walls:
## {"before": the kit before, "after": the kit after, "result": run's answer}.
static var _runs := {}


func before_each() -> void:
	Detail.set_level("normal")


func _mic_up(kit_name: String, choice: String = MicUp.EVERY, walls := false, vocal := false) -> Dictionary:
	return _mic_up_with(kit_name, [["environment.room.enabled", true]] if walls else [], choice, vocal)


## _mic_up() with `settings` ([path, value] for set_setting, in order) made first.
func _mic_up_with(kit_name: String, settings: Array, choice: String = MicUp.EVERY, vocal := false) -> Dictionary:
	var key := "%s|%s|%s|%s" % [kit_name, settings, choice, vocal]
	if not _runs.has(key):
		var store := KitStore.new(StarterKits.build(kit_name))
		for s in settings:
			store.set_setting(s[0], s[1])
		var before := store.doc.duplicate(true)
		var r := MicUp.run(store, KitWorld.compute(store.doc), choice, vocal)
		_runs[key] = {"before": before, "after": store.doc, "result": r}
	return _runs[key]


func _all(doc: Dictionary, type_id: String) -> Array:
	return doc["items"].filter(func(it: Dictionary) -> bool: return it["type"] == type_id)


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
	# Kept as it was, and now plugged in.
	var kept := KitDoc.find_item(store.doc, mic["id"]).duplicate(true)
	var plug: String = kept["params"].get("plug", "")
	for it: Dictionary in [kept, mic]:
		it["params"].erase("plug")
		it["params"].erase("input")
	assert_eq(kept, mic, "kept as it was")
	assert_eq(KitDoc.find_item(store.doc, plug).get("type"), "mixing_console", "and now plugged in")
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


# --- the stage box, the console, plugs, DI boxes and the vocal mic ----------

## The walls on in a practice room wide enough for a console beside the kit.
const _ROOMY_PRACTICE := [["environment.room.enabled", true], ["environment.room.width", 7.0], ["environment.room.from_left", 3.5]]


## The drummer's frame (world to it), or the world's with no throne.
func _to_drummer(doc: Dictionary, world: Dictionary) -> Transform3D:
	var body := BodyDims.for_kit(doc, world)
	return Transform3D.IDENTITY if body.is_empty() else (body["xform"] as Transform3D).affine_inverse()


## The floor piece at the bottom of what `item` is mounted on.
func _root_of(doc: Dictionary, item: Dictionary) -> Dictionary:
	var it := item
	while it["placement"]["kind"] == "mount":
		it = KitDoc.find_item(doc, it["placement"]["parent"])
	return it


func _source_of(doc: Dictionary, id: String) -> Dictionary:
	for src in Patch.sources(doc):
		if src["id"] == id:
			return src
	fail("%s has no plug" % id)
	return {}


func test_gear_sizes() -> void:
	assert_eq(MicUp.gear_sizes(12, true), {"boxes": [16], "console": 12})
	assert_eq(MicUp.gear_sizes(12, false), {"boxes": [], "console": 12})
	assert_eq(MicUp.gear_sizes(50, true), {"boxes": [48, 8], "console": 64})
	assert_eq(MicUp.gear_sizes(70, true), {"boxes": [48, 32], "console": 64})
	assert_eq(MicUp.gear_sizes(8, true), {"boxes": [8], "console": 8})
	assert_eq(MicUp.gear_sizes(5, false), {"boxes": [], "console": 6})


func test_practice_room_mics_plug_straight_into_a_console_beside_the_kit() -> void:
	var run := _mic_up_with("Rock 5-piece", _ROOMY_PRACTICE)
	var after: Dictionary = run["after"]
	var world := KitWorld.compute(after)
	assert_eq(run["result"]["skipped"], PackedStringArray())
	assert_eq(_all(after, "stage_box"), [], "no stage box off a stage")
	var consoles := _all(after, "mixing_console")
	assert_eq(consoles.size(), 1)
	if consoles.size() != 1:
		return
	var console: Dictionary = consoles[0]
	var at: Transform3D = world["xforms"][console["id"]]
	# On the drummer's left, the first spot, beside the throne.
	var rect := Footprint.compute(after, world)
	var out := rect.position.x - at.origin.x
	assert_true(out >= 0.9 and out <= 1.3, "%.2f m out from the footprint's side" % out)
	var throne: Vector3 = (BodyDims.for_kit(after, world)["xform"] as Transform3D).origin
	assert_near(at.origin.z, throne.z, 0.05, "beside the throne")
	# The engineer stands at its +Z edge, facing -Z: toward the kit.
	assert_true((at.basis * Vector3.FORWARD).dot(Vector3.RIGHT) > 0.99, "facing the kit: %s" % (at.basis * Vector3.FORWARD))
	assert_eq(MixingConsole.channels(console["params"]), 8)
	for src in Patch.sources(after):
		assert_eq(src["to"], console["id"], src["id"])
	var rows := InputList.rows(after, world)
	assert_eq(rows.map(func(row: Dictionary) -> String: return row["input"]), ["1", "2", "3", "4", "5", "6", "7", "8"])
	assert_eq(rows.map(func(row: Dictionary) -> String: return row["picks_up"]),
		["Kick", "Snare", "Hi-hat", "Tom 1", "Tom 2", "Floor tom", "Overhead L", "Overhead R"])
	assert_eq(Patch.warnings(after), [] as Array[Dictionary])
	assert_eq(InputList.summary(after), "8 of 8 console channels")


func test_stage_has_a_box_on_the_stage_and_a_console_out_front() -> void:
	for walls in [true, false]:
		var run := _mic_up_with("Rock 5-piece", [["environment.mode", "stage"], ["environment.room.enabled", walls]])
		var after: Dictionary = run["after"]
		var world := KitWorld.compute(after)
		var env: Dictionary = after["environment"]
		var stage: Dictionary = env["stage"]
		var front := -float(stage["depth"]) * 0.5
		var label := "walls %s" % ("on" if walls else "off")
		assert_eq(run["result"]["skipped"], PackedStringArray(), label)
		var boxes := _all(after, "stage_box")
		var consoles := _all(after, "mixing_console")
		assert_eq([boxes.size(), consoles.size()], [1, 1], label)
		if boxes.size() != 1 or consoles.size() != 1:
			continue
		var box: Vector3 = (world["xforms"][boxes[0]["id"]] as Transform3D).origin
		assert_near(box.y, float(stage["height"]), 1e-4, "%s: the box on the stage top" % label)
		assert_true(float(stage["width"]) * 0.5 - absf(box.x) <= 0.5, "%s: the box by a side edge, x %.2f" % [label, box.x])
		assert_true(box.z >= float(stage["depth"]) / 6.0 and box.z <= -front, "%s: the box in the back third, z %.2f" % [label, box.z])
		var desk: Transform3D = world["xforms"][consoles[0]["id"]]
		assert_near(desk.origin.y, 0.0, 1e-4, "%s: the console on the audience floor" % label)
		assert_near(desk.origin.x, 0.0, 0.05, "%s: centred" % label)
		var z := front - 15.0
		if walls:
			z = front + (RoomGeometry.bounds(env).position.z - front) * 2.0 / 3.0
		assert_near(desk.origin.z, z, 0.3, "%s: out front" % label)
		assert_true((desk.basis * Vector3.FORWARD).dot(Vector3.BACK) > 0.99, "%s: facing the stage" % label)
		assert_eq(boxes[0]["params"]["console"], consoles[0]["id"], label)
		assert_eq([StageBox.inputs(boxes[0]["params"]), MixingConsole.channels(consoles[0]["params"])], [8, 8], label)
		for src in Patch.sources(after):
			assert_eq(src["to"], boxes[0]["id"], "%s: %s" % [label, src["id"]])
		var snakes := MicCables.runs(after, world).filter(func(r: Dictionary) -> bool: return r["kind"] == "snake")
		assert_eq(snakes.size(), 1, label)
		assert_eq(Patch.warnings(after), [] as Array[Dictionary], label)
		assert_eq(InputList.summary(after), "8 of 8 console channels · 8 of 8 stage box inputs", label)


func test_hybrid_gets_a_stereo_di_for_the_module() -> void:
	var run := _mic_up("Hybrid")
	var after: Dictionary = run["after"]
	var world := KitWorld.compute(after)
	var rows := {}
	for row in InputList.rows(after, world):
		rows[row["id"]] = row
	var mics := 0
	for src in Patch.sources(after):
		if Microphone.is_mic(KitDoc.find_item(after, src["id"])["type"]):
			mics = maxi(mics, int(src["input"]))
	# The drum module's, and the multi-pad's, after the mics.
	var first := mics + 1
	for type in ["drum_module", "multi_pad"]:
		var source := _first(after, type)
		var dis: Array = _all(after, "di_box").filter(func(it: Dictionary) -> bool: return it["params"]["source"] == source["id"])
		assert_eq(dis.size(), 1, type)
		if dis.size() != 1:
			continue
		var di: Dictionary = dis[0]
		assert_eq([di["params"]["style"], di["placement"]["kind"]], ["stereo", "floor"], type)
		var root: Vector3 = (world["xforms"][_root_of(after, source)["id"]] as Transform3D).origin
		var off := Vector2(float(di["placement"]["x"]) - root.x, float(di["placement"]["z"]) - root.z).length()
		assert_near(off, 0.3, 0.005, "%s: 0.3 m from what it stands on" % type)
		var src := _source_of(after, di["id"])
		assert_eq([src.get("width"), src.get("input")], [2, first], type)
		assert_true(src.get("to", "") != "", "%s: plugged in" % type)
		assert_eq(rows[di["id"]]["input"], "%d–%d" % [first, first + 1], type)
		assert_eq(rows[di["id"]]["picks_up"], InputList.labels(after, world)[source["id"]], type)
		first += 2
	assert_eq(Patch.warnings(after), [] as Array[Dictionary])
	# Basics gets them too.
	var basics: Dictionary = _mic_up("Hybrid", MicUp.BASICS)["after"]
	assert_eq(_all(basics, "di_box").size(), 2, "Basics")


func test_a_sub_kick_is_plugged_in() -> void:
	var store := KitStore.new(StarterKits.build("Rock 5-piece"))
	var sub := store.add_item("sub_kick", KitDoc.floor_placement(-0.45, -1.15, 20.0))
	assert_true(sub != "", "setup: %s" % store.blocked_by)
	if sub == "":
		return
	assert_eq(KitDoc.find_item(store.doc, sub)["params"]["plug"], "", "setup: nothing to plug into yet")
	var r := MicUp.run(store, KitWorld.compute(store.doc), MicUp.EVERY, false)
	assert_eq(r["skipped"], PackedStringArray())
	var world := KitWorld.compute(store.doc)
	var rows := InputList.rows(store.doc, world)
	assert_eq(rows.slice(0, 3).map(func(row: Dictionary) -> Array: return [row["input"], row["picks_up"]]),
		[["1", "Kick"], ["2", "Sub-kick"], ["3", "Snare"]])
	assert_eq(rows.size(), 9, "and the rest")
	assert_eq(Patch.warnings(store.doc), [] as Array[Dictionary])


func test_vocal_mic_is_5_cm_from_the_mouth() -> void:
	var run := _mic_up("Rock 5-piece", MicUp.EVERY, false, true)
	var after: Dictionary = run["after"]
	var world := KitWorld.compute(after)
	assert_eq(run["result"]["skipped"], PackedStringArray())
	var vocals := _all(after, "vocal_mic")
	assert_eq(vocals.size(), 1)
	if vocals.size() != 1:
		return
	var vocal: Dictionary = vocals[0]
	assert_eq(_holder(after, vocal), "boom_mic_stand")
	var mouth: Vector3 = BodyDims.for_kit(after, world)["mouth"]
	var front := _front(after, world, vocal["id"])
	var d: float = (front["pos"] as Vector3).distance_to(mouth)
	assert_true(d >= 0.04 and d <= 0.06, "%.3f m from the mouth" % d)
	assert_true(_degrees_between(front["dir"], mouth - front["pos"]) < 10.0, "aimed at the mouth: %s" % front["dir"])
	assert_eq(InputList.pickup(after, world, vocal["id"])["label"], "Vocal")
	assert_eq(MicChecks.check(after, world), [] as Array[Dictionary])
	# The boom comes in from the drummer's left.
	var stand := KitDoc.find_item(after, vocal["placement"]["parent"])
	var foot := _to_drummer(after, world) * Vector3(stand["placement"]["x"], 0, stand["placement"]["z"])
	assert_true(foot.x < 0.0, "the stand on the drummer's left: %s" % foot)
	# Last in.
	var rows := InputList.rows(after, world)
	assert_eq([rows[-1]["picks_up"], rows[-1]["input"]], ["Vocal", str(rows.size())])
	# With no throne there is no mouth to aim at.
	var b := KitBuilder.new()
	var stand_id := b.on_floor("snare_stand", 0, 0)
	b.on(stand_id, "basket", "snare_drum")
	var store := KitStore.new(b.doc("no throne"))
	var r := MicUp.run(store, KitWorld.compute(store.doc), MicUp.EVERY, true)
	assert_eq(r["skipped"], PackedStringArray(["Vocal mic"]))
	assert_true(r["message"].ends_with(" No clean spot for: Vocal mic."), r["message"])


## A console beside Rock, 6 channels, out of the way: [the store, its id].
func _rock_with_a_small_console() -> Array:
	var store := KitStore.new(StarterKits.build("Rock 5-piece"))
	var desk := store.add_item("mixing_console", KitDoc.floor_placement(-2.5, 0.35, -90.0), {"channels": "6"})
	assert_true(desk != "", "setup")
	return [store, desk]


func test_mic_up_is_one_undo_step() -> void:
	var made := _rock_with_a_small_console()
	var store: KitStore = made[0]
	var desk: String = made[1]
	var before := store.doc.duplicate(true)
	MicUp.run(store, KitWorld.compute(store.doc), MicUp.EVERY, true)
	assert_eq(_all(store.doc, "mixing_console").size(), 1, "the console is reused")
	var console := KitDoc.find_item(store.doc, desk)
	assert_eq(MixingConsole.channels(console["params"]), 12, "grown to take the 9 inputs")
	assert_eq(console["placement"], KitDoc.find_item(before, desk)["placement"], "where it was")
	for src in Patch.sources(store.doc):
		assert_eq(src["to"], desk, src["id"])
	assert_true(store.undo())
	assert_eq(store.doc, before, "one undo gives back the kit before")
	assert_eq(MixingConsole.channels(KitDoc.find_item(store.doc, desk)["params"]), 6)


func test_mic_up_leaves_locked_pieces_as_they_are() -> void:
	var made := _rock_with_a_small_console()
	var store: KitStore = made[0]
	var desk: String = made[1]
	var sub := store.add_item("sub_kick", KitDoc.floor_placement(-0.45, -1.15, 20.0), {"plug": ""})
	assert_true(sub != "", "setup")
	var snare := _first(store.doc, "snare_drum")
	store.set_locked(PackedStringArray([desk, snare["id"], sub]), true)
	var locked := {}
	for id in [desk, snare["id"], sub]:
		locked[id] = KitDoc.find_item(store.doc, id).duplicate(true)
	MicUp.run(store, KitWorld.compute(store.doc), MicUp.EVERY, false)
	var after := store.doc
	var world := KitWorld.compute(after)
	for id in locked:
		assert_eq(KitDoc.find_item(after, id), locked[id], "%s left as it was" % locked[id]["type"])
	var channels: Array = Patch.warnings(after).filter(func(w: Dictionary) -> bool: return w["kind"] == "channels")
	assert_eq(channels.size(), 1)
	if channels.size() == 1:
		assert_eq(channels[0]["message"], "8 inputs, but the console has 6 channels.")
	# Clipping a mic to the locked snare doesn't move it.
	var mic := _mic_for(after, world, snare["id"])
	assert_eq([mic.get("type"), _holder(after, mic)], ["instrument_mic", "drum_rim_clip"])


func test_console_finds_a_spot_inside_a_small_room() -> void:
	# The left wall where a practice room's is, the room wider to the right.
	var run := _mic_up_with("Rock 5-piece", [["environment.room.enabled", true], ["environment.room.width", 6.0]])
	var after: Dictionary = run["after"]
	var world := KitWorld.compute(after)
	assert_eq(run["result"]["skipped"], PackedStringArray())
	var consoles := _all(after, "mixing_console")
	assert_eq(consoles.size(), 1)
	if consoles.size() == 1:
		var rect := Footprint.compute(after, world)
		var at: Vector3 = (world["xforms"][consoles[0]["id"]] as Transform3D).origin
		assert_true(at.x > rect.end.x or at.z > rect.end.y, "on the right or behind: %s, the kit %s" % [at, rect])
		assert_eq(RoomFit.warnings(after, world), [] as Array[Dictionary])
	# A practice room too small for any spot: as wide as the default, with the
	# front and back walls closer, so that no console fits beside, behind or
	# in front of the kit.
	var small := _mic_up_with("Rock 5-piece", [["environment.room.enabled", true],
		["environment.room.length", 3.2], ["environment.room.from_back", 0.8]])
	assert_eq(_all(small["after"], "mixing_console"), [])
	assert_eq(small["result"]["skipped"], PackedStringArray(["Mixing console"]))
	assert_true(small["result"]["message"].ends_with(" No clean spot for: Mixing console."), small["result"]["message"])


## A practice room has no room beside the miked kit, but it has some nearer
## or in front of it.
func test_every_starter_kit_gets_a_console_in_the_default_practice_room() -> void:
	for kit in StarterKits.names():
		var run := _mic_up(kit, MicUp.EVERY, true)
		var before: Dictionary = run["before"]
		var after: Dictionary = run["after"]
		var world := KitWorld.compute(after)
		var consoles := _all(after, "mixing_console")
		assert_eq(consoles.size(), 1, kit)
		assert_false(run["result"]["skipped"].has("Mixing console"), "%s: %s" % [kit, run["result"]["message"]])
		if consoles.size() != 1:
			continue
		var mics := _mic_ids(after).filter(func(id: String) -> bool: return KitDoc.find_item(before, id).is_empty())
		assert_true(not mics.is_empty(), "%s: setup" % kit)
		for id: String in mics:
			assert_eq(_source_of(after, id).get("to"), consoles[0]["id"], "%s: %s plugged in" % [kit, id])
		assert_eq(RoomFit.warnings(after, world), RoomFit.warnings(before, KitWorld.compute(before)), kit)


## A vocal mic put up by hand before there was a console: [the store, its id].
func _rock_with_a_hand_placed_vocal_mic(settings: Array) -> Array:
	var store := KitStore.new(StarterKits.build("Rock 5-piece"))
	for x in settings:
		store.set_setting(x[0], x[1])
	var ids := store.add_items([
		{"ref": "h", "type": "round_base_mic_stand", "params": {}, "placement": KitDoc.floor_placement(2.6, -2.2)},
		{"type": "vocal_mic", "params": {"plug": ""}, "placement": {"kind": "mount", "parent_ref": "h", "socket": "clip"}},
	])
	assert_eq(ids.size(), 2, "setup")
	return [store, ids[1] if ids.size() == 2 else ""]


func test_mic_up_plugs_in_mics_already_there() -> void:
	var made := _rock_with_a_hand_placed_vocal_mic(_ROOMY_PRACTICE)
	var store: KitStore = made[0]
	var id: String = made[1]
	var mic := KitDoc.find_item(store.doc, id).duplicate(true)
	assert_eq(mic.get("params", {}).get("plug"), "", "setup: not plugged in")
	MicUp.run(store, KitWorld.compute(store.doc), MicUp.EVERY, false)
	var consoles := _all(store.doc, "mixing_console")
	assert_eq(consoles.size(), 1)
	var now := KitDoc.find_item(store.doc, id)
	assert_eq(now.get("placement"), mic.get("placement"), "the same mic, where it was")
	assert_eq(_all(store.doc, "vocal_mic").size(), 1, "no second vocal mic")
	if consoles.size() == 1 and not now.is_empty():
		assert_eq(now["params"]["plug"], consoles[0]["id"], "plugged into the console")
		assert_true(int(now["params"]["input"]) >= 1, "on an input")
	assert_eq(Patch.warnings(store.doc), [] as Array[Dictionary])


func test_a_second_press_plugs_into_the_console_it_now_finds_room_for() -> void:
	var store := KitStore.new(StarterKits.build("Rock 5-piece"))
	store.set_setting("environment.room.enabled", true)
	store.set_setting("environment.room.length", 3.2)
	store.set_setting("environment.room.from_back", 0.8)
	var first := MicUp.run(store, KitWorld.compute(store.doc), MicUp.EVERY, false)
	assert_eq(first["skipped"], PackedStringArray(["Mixing console"]), "setup: too small")
	store.set_setting("environment.room.length", 4.5)
	store.set_setting("environment.room.from_back", 1.2)
	assert_near(RoomGeometry.bounds(store.doc["environment"]).end.z, 1.55, 1e-4, "setup: the walls moved")
	var again := MicUp.run(store, KitWorld.compute(store.doc), MicUp.EVERY, false)
	assert_eq([again["placed"], again["skipped"]], [0, PackedStringArray()])
	var consoles := _all(store.doc, "mixing_console")
	assert_eq(consoles.size(), 1)
	if consoles.size() != 1:
		return
	var mics := _mic_ids(store.doc)
	assert_eq(mics.size(), 8)
	for mic: String in mics:
		assert_eq(_source_of(store.doc, mic).get("to"), consoles[0]["id"], mic)
	assert_eq(Patch.warnings(store.doc), [] as Array[Dictionary])


func test_mirrored_mic_up_stays_clean() -> void:
	var store := KitStore.new(_mic_up("Rock 5-piece", MicUp.EVERY, false, true)["after"])
	var world := KitWorld.compute(store.doc)
	var labels := {}
	var picks := _pickups(store.doc, world)
	for id in picks:
		labels[id] = picks[id]["label"]
	store.mirror_kit()
	world = KitWorld.compute(store.doc)
	assert_eq(MicChecks.check(store.doc, world), [] as Array[Dictionary])
	var swapped := {"Overhead L": "Overhead R", "Overhead R": "Overhead L"}
	var now := _pickups(store.doc, world)
	for id in labels:
		assert_eq(now[id]["label"], swapped.get(labels[id], labels[id]), labels[id])


func test_acoustics_ignore_sound_pieces() -> void:
	var run := _mic_up_with("Rock 5-piece", _ROOMY_PRACTICE, MicUp.EVERY, true)
	assert_eq(_all(run["after"], "mixing_console").size(), 1, "setup: a console in the room")
	var before := RoomAnalysis.compute(run["before"], KitWorld.compute(run["before"]))
	var after := RoomAnalysis.compute(run["after"], KitWorld.compute(run["after"]))
	for key in ["verdict", "levels", "spots"]:
		assert_eq(after[key], before[key], key)


## The kit's stage "level" warnings (StageChecks) as "ids: message".
func _levels(doc: Dictionary) -> Dictionary:
	var out := {}
	for w in StageChecks.check(doc, KitWorld.compute(doc)):
		if w["kind"] == "level":
			out[",".join(w["ids"])] = w["message"]
	return out


## Mic up on a drum riser leaves none of its own stands half off the riser
## or with legs on two levels: a spot that adds a stage "level" warning is
## ruled out, as one that adds a mic or room warning is. Every starter kit,
## on a 2 × 2 m and a 3 × 3 m metric riser and the imperial one (8 × 8 ft).
func test_mic_up_on_a_riser_leaves_no_stand_half_off() -> void:
	for kit in StarterKits.names():
		for c in [["metric", 2.0], ["imperial", 0.0], ["metric", 3.0]]:
			var store := KitStore.new(StarterKits.build(kit))
			store.set_setting("environment.deck_set", c[0])
			store.set_setting("environment.mode", "stage")
			store.set_setting("environment.riser.enabled", true)
			if c[1] > 0.0:
				store.set_setting("environment.riser.width", c[1])
				store.set_setting("environment.riser.depth", c[1])
			var before := _levels(store.doc)
			var r := MicUp.run(store, KitWorld.compute(store.doc), MicUp.EVERY, false)
			assert_true(int(r["placed"]) > 0, "%s %s: mics placed" % [kit, c])
			var new := []
			var after := _levels(store.doc)
			for ids in after:
				if not before.has(ids):
					new.append(after[ids])
			assert_eq(new, [], "%s, %s riser %s: no new level warning" % [kit, c[0], store.doc["environment"]["riser"]["width"]])
