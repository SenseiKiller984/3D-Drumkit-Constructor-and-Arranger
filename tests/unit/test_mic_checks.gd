extends TestCase
## Stick zones and cymbal swings: the warnings for a mic or its holder in the
## way, and the arrangement fixes that must not make one.

const STICKS := "%s is where the sticks come down."


func before_each() -> void:
	Detail.set_level("normal")


func _first(doc: Dictionary, type_id: String) -> Dictionary:
	for it in doc["items"]:
		if it["type"] == type_id:
			return it
	fail("no %s" % type_id)
	return {}


## A boom stand out of everything's way at x cm, holding a mic of `type`.
## Returns [stand id, mic id].
func _spare_mic(b: KitBuilder, x: float = -300.0, type: String = "instrument_mic") -> Array:
	var stand := b.on_floor("boom_mic_stand", x, 150)
	return [stand, b.on(stand, "clip", type)]


## `doc` with `b`'s items added.
func _join(doc: Dictionary, b: KitBuilder) -> void:
	doc["items"].append_array(b.doc("t")["items"])


## Moves mic `id` in `world` so that its front is at `at`, facing `toward`.
func _aim(doc: Dictionary, world: Dictionary, id: String, at: Vector3, toward: Vector3) -> void:
	var it := KitDoc.find_item(doc, id)
	var front: Dictionary = PartRegistry.get_type(it["type"]).front(it["params"])
	var basis := Basis(Quaternion((front["dir"] as Vector3).normalized(), (toward - at).normalized()))
	world["xforms"][id] = Transform3D(basis, at - basis * (front["pos"] as Vector3))


func _strike(doc: Dictionary, world: Dictionary, id: String) -> Vector3:
	var it := KitDoc.find_item(doc, id)
	return (world["xforms"][id] as Transform3D) * (PartRegistry.get_type(it["type"]).strike_points(it["params"])[0]["pos"] as Vector3)


func _messages(warnings: Array) -> Array:
	return warnings.map(func(w: Dictionary) -> String: return w["message"])


## Rock with a spare mic: {"doc", "world", "snare", "head", "radius", "mic", "stand"}.
func _rock_with_mic() -> Dictionary:
	var doc := StarterKits.build("Rock 5-piece")
	var b := KitBuilder.new()
	var ids := _spare_mic(b)
	_join(doc, b)
	var world := KitWorld.compute(doc)
	var snare := _first(doc, "snare_drum")
	return {"doc": doc, "world": world, "snare": snare["id"], "head": _strike(doc, world, snare["id"]),
		"radius": PartRegistry.get_type("snare_drum").strike_points(snare["params"])[0]["radius"],
		"stand": ids[0], "mic": ids[1]}


func test_a_mic_over_the_snare_is_in_the_sticks_way() -> void:
	var k := _rock_with_mic()
	assert_eq(MicChecks.check(k["doc"], k["world"]), [] as Array[Dictionary], "setup: the spare mic is clear")
	_aim(k["doc"], k["world"], k["mic"], k["head"] + Vector3(0, 0.05, 0), k["head"])
	var got := MicChecks.check(k["doc"], k["world"])
	assert_eq(got, [{"kind": "stick_zone", "ids": PackedStringArray([k["snare"], k["stand"], k["mic"]]),
		"message": "Snare mic is where the sticks come down."}] as Array[Dictionary])
	assert_true(_messages(KitWarnings.compute(k["doc"], k["world"])).has(STICKS % "Snare mic"), "in the kit's warnings")


func test_a_mic_at_the_rim_is_clear() -> void:
	var k := _rock_with_mic()
	var head: Vector3 = k["head"]
	_aim(k["doc"], k["world"], k["mic"], head + Vector3(0.95 * float(k["radius"]), 0.04, 0), head)
	assert_eq(InputList.pickup(k["doc"], k["world"], k["mic"])["label"], "Snare", "setup")
	assert_eq(MicChecks.check(k["doc"], k["world"]), [] as Array[Dictionary])


## A holder alone in the zone is named for the mic on it, else for itself.
func test_a_holder_is_named_for_its_mic() -> void:
	var k := _rock_with_mic()
	var doc: Dictionary = k["doc"]
	var world: Dictionary = k["world"]
	var head: Vector3 = k["head"]
	# The stand's boom at the snare's head, its mic left far away, hearing nothing.
	var clip: Vector3 = PartRegistry.get_type("boom_mic_stand").sockets(KitDoc.find_item(doc, k["stand"])["params"])[0].pose(0.0).origin
	world["xforms"][k["stand"]] = Transform3D(Basis.IDENTITY, head + Vector3(0, 0.05, 0) - clip)
	# A mic picking nothing up goes by its type, one hearing the room by that.
	_aim(doc, world, k["mic"], head + Vector3(1.2, 0, 0), head + Vector3(2.0, 0, 0))
	var got := MicChecks.check(doc, world)
	assert_true(_messages(got).has(STICKS % "Instrument mic"), str(_messages(got)))
	_aim(doc, world, k["mic"], head + Vector3(3.0, 0, 0), head + Vector3(4.0, 0, 0))
	got = MicChecks.check(doc, world)
	assert_true(_messages(got).has(STICKS % "Room mic"), str(_messages(got)))
	_aim(doc, world, k["mic"], head + Vector3(0.95 * float(k["radius"]), 0.04, 0), head)
	got = MicChecks.check(doc, world)
	assert_eq(_messages(got).count(STICKS % "Snare mic"), 1, str(_messages(got)))
	assert_false(_messages(got).has(STICKS % "Instrument mic"), str(_messages(got)))
	doc["items"] = doc["items"].filter(func(it: Dictionary) -> bool: return it["id"] != k["mic"])
	assert_true(_messages(MicChecks.check(doc, world)).has(STICKS % "Boom mic stand"))


## Review Focus 2: a mic whose drum is gone has no place, so it is not checked.
func test_orphan_mics_are_skipped() -> void:
	var b := KitBuilder.new()
	var snare := b.on(b.on_floor("snare_stand", 0, 0), "basket", "snare_drum")
	var gone := b.on_floor("floor_tom", 100, 0)
	var clip := b.on(gone, "hoop_1", "drum_rim_clip")
	var mic := b.on(clip, "clip", "instrument_mic")
	var doc := b.doc("t")
	doc["items"] = doc["items"].filter(func(it: Dictionary) -> bool: return it["id"] != gone)
	var world := KitWorld.compute(doc)
	var head := _strike(doc, world, snare)
	world["xforms"][mic] = Transform3D(Basis.IDENTITY, head + Vector3(0, 0.05, 0))
	world["xforms"][clip] = Transform3D(Basis.IDENTITY, head + Vector3(0, 0.05, 0))
	assert_eq(MicChecks.check(doc, world), [] as Array[Dictionary])


func test_a_mic_under_a_cymbal_edge_can_be_hit() -> void:
	var b := KitBuilder.new()
	b.on_floor("throne", 0, 60)
	var hats := b.on(b.on_floor("hihat_stand", -35, 0), "top", "hihat_cymbals")
	var ride := b.on(b.on_floor("straight_cymbal_stand", 30, 0, 0, {"height": 90.0}), "top", "ride_cymbal", {"size": 20.0})
	var stand := b.on_floor("short_boom_mic_stand", -300, 150)
	var mic := b.on(stand, "clip", "pencil_condenser")
	var doc := b.doc("t")
	var world := KitWorld.compute(doc)
	var params: Dictionary = KitDoc.find_item(doc, ride)["params"]
	var sp: Dictionary = PartRegistry.get_type("ride_cymbal").strike_points(params)[0]
	var xform: Transform3D = world["xforms"][ride]
	var top := _strike(doc, world, hats)
	var toward := xform.affine_inverse() * top
	var flat := Vector3(toward.x, 0, toward.z).normalized() * float(sp["radius"])
	var edge := xform * (flat + Vector3(0, (sp["pos"] as Vector3).y, 0))
	_aim(doc, world, mic, edge + Vector3(0, -0.03, 0), top)
	var got := MicChecks.check(doc, world)
	assert_eq(got, [{"kind": "cymbal_swing", "ids": PackedStringArray([ride, stand, mic]),
		"message": "Ride cymbal 20 in can swing into the Hi-hat mic."}] as Array[Dictionary])
	# Well under it, the cymbal swings clear.
	_aim(doc, world, mic, edge + Vector3(0, -0.3, 0), top + Vector3(0, -0.3, 0))
	assert_eq(MicChecks.check(doc, world), [] as Array[Dictionary])


## A stack has a zone for each cymbal, but it is one piece: one warning.
func test_a_mic_by_the_cup_chimes_gives_one_warning() -> void:
	var b := KitBuilder.new()
	var chimes := b.on(b.on_floor("straight_cymbal_stand", 0, 0), "top", "cup_chimes")
	var ids := _spare_mic(b)
	var doc := b.doc("t")
	var world := KitWorld.compute(doc)
	assert_eq(MicChecks.check(doc, world), [] as Array[Dictionary], "setup")
	var points: Array[Dictionary] = PartRegistry.get_type("cup_chimes").strike_points(KitDoc.find_item(doc, chimes)["params"])
	assert_eq(points.size(), 3, "setup")
	var middle: Vector3 = (world["xforms"][chimes] as Transform3D) * (points[1]["pos"] as Vector3)
	# Facing away, so it hears nothing and goes by its type.
	_aim(doc, world, ids[1], middle + Vector3(0.05, 0, 0), middle + Vector3(1, 0, 0))
	var got := MicChecks.check(doc, world)
	assert_eq(_messages(got), ["Cup chimes, 3 (6, 5.25 and 4.5 in) can swing into the Instrument mic."])


## The mic in one bongo's zone and its stand in the other's: one warning.
func test_a_mic_and_its_stand_over_two_heads_give_one_warning() -> void:
	var b := KitBuilder.new()
	var bongos := b.on_floor("bongos", 0, 0)
	var ids := _spare_mic(b)
	var doc := b.doc("t")
	var world := KitWorld.compute(doc)
	var points: Array[Dictionary] = PartRegistry.get_type("bongos").strike_points(KitDoc.find_item(doc, bongos)["params"])
	assert_eq(points.size(), 2, "setup")
	var xform: Transform3D = world["xforms"][bongos]
	var small := xform * (points[0]["pos"] as Vector3)
	var large := xform * (points[1]["pos"] as Vector3)
	# The mic low over the small head, the stand's clip over the large one.
	var out := (small - large).normalized()
	_aim(doc, world, ids[1], small + Vector3(0, 0.03, 0), small - out + Vector3(0, 0.03, 0))
	var clip: Vector3 = PartRegistry.get_type("boom_mic_stand").sockets(KitDoc.find_item(doc, ids[0])["params"])[0].pose(0.0).origin
	world["xforms"][ids[0]] = Transform3D(Basis.IDENTITY, large + Vector3(0, 0.05, 0) - clip)
	var stand_only := doc.duplicate(true)
	stand_only["items"] = stand_only["items"].filter(func(it: Dictionary) -> bool: return it["id"] != ids[1])
	assert_eq(MicChecks.check(stand_only, world).size(), 1, "setup: the stand is in a zone")
	var mic_only := doc.duplicate(true)
	KitDoc.find_item(mic_only, ids[1])["placement"] = KitDoc.floor_placement(0.0, 0.0, 0.0)
	mic_only["items"] = mic_only["items"].filter(func(it: Dictionary) -> bool: return it["id"] != ids[0])
	assert_eq(MicChecks.check(mic_only, world).size(), 1, "setup: the mic is in a zone")
	var got := MicChecks.check(doc, world)
	assert_eq(got.size(), 1, str(_messages(got)))
	if got.size() == 1:
		assert_eq([got[0]["kind"], got[0]["ids"]], ["stick_zone", PackedStringArray([bongos, ids[0], ids[1]])])


func test_consoles_and_boxes_are_not_checked() -> void:
	for type_id in ["mixing_console", "stage_box", "di_box"]:
		assert_false(MicChecks.is_mic_piece(PartRegistry.get_type(type_id)), type_id)
	for type_id in ["instrument_mic", "boom_mic_stand", "round_base_mic_stand", "drum_rim_clip"]:
		assert_true(MicChecks.is_mic_piece(PartRegistry.get_type(type_id)), type_id)
	var doc := StarterKits.build("Rock 5-piece")
	var b := KitBuilder.new()
	var box := b.on_floor("stage_box", 300, 0)
	_spare_mic(b)
	_join(doc, b)
	var world := KitWorld.compute(doc)
	var tom := _first(doc, "floor_tom")
	world["xforms"][box] = Transform3D(Basis.IDENTITY, _strike(doc, world, tom["id"]))
	assert_eq(MicChecks.check(doc, world), [] as Array[Dictionary])
	assert_true(Overlap.pair_keys(doc, world).has(Overlap.key_of(box, tom["id"])), "still an overlap")


## Puts the front of mic `mic`, on boom stand `stand`, at `at`, by moving the
## stand and setting its height.
func _put_front(doc: Dictionary, stand: String, mic: String, at: Vector3) -> void:
	var it := KitDoc.find_item(doc, mic)
	var front: Dictionary = PartRegistry.get_type(it["type"]).front(it["params"])
	var now: Vector3 = (KitWorld.compute(doc)["xforms"][mic] as Transform3D) * (front["pos"] as Vector3)
	var s := KitDoc.find_item(doc, stand)
	s["placement"]["x"] = float(s["placement"]["x"]) + at.x - now.x
	s["placement"]["z"] = float(s["placement"]["z"]) + at.z - now.z
	s["params"]["height"] = float(s["params"]["height"]) + (at.y - now.y) * 100.0
	now = (KitWorld.compute(doc)["xforms"][mic] as Transform3D) * (front["pos"] as Vector3)
	assert_vec_near(now, at, 1e-3)


## Rock with the left crash played every bar and its stand 30 cm further out:
## its too_far tip has a fix. A mic is put where the fix would bring the
## crash's edge down on it.
func test_a_fix_never_adds_a_mic_warning() -> void:
	var doc := StarterKits.build("Rock 5-piece")
	var crash := _first(doc, "crash_cymbal")
	crash["importance"] = "every_bar"
	var root := KitDoc.find_item(doc, crash["placement"]["parent"])
	var world := KitWorld.compute(doc)
	var m := Arrangement.measure(doc, world)
	var mid: Vector3 = (m["body"]["shoulder_l"] + m["body"]["shoulder_r"]) * 0.5
	var centre: Vector3 = Arrangement.entry(m, crash["id"])["centre"]
	var away := Vector2(centre.x - mid.x, centre.z - mid.z).normalized() * 0.3
	root["placement"]["x"] += away.x
	root["placement"]["z"] += away.y

	var store := KitStore.new(doc)
	world = KitWorld.compute(store.doc)
	m = Arrangement.measure(store.doc, world)
	var tip := {}
	for t in Arrangement.tips(store.doc, world, m):
		if (t["ids"] as PackedStringArray).has(crash["id"]):
			tip = t
	var fix := ArrangementFix.find(store, world, m, tip)
	assert_false(fix.is_empty(), "setup: the fix without a mic")
	if fix.is_empty():
		return

	# 5 cm under the edge of where the crash would end up, on the drummer's side.
	var moved := KitStore.with_changes(store.doc, fix)
	var new_world := KitWorld.compute(moved)
	var at := _strike(moved, new_world, crash["id"])
	var r: float = PartRegistry.get_type("crash_cymbal").strike_points(crash["params"])[0]["radius"]
	var side := Vector3(mid.x - at.x, 0, mid.z - at.z).normalized()
	var b := KitBuilder.new()
	var stand := b.on_floor("boom_mic_stand", 0, 0)
	var mic := b.on(stand, "clip", "instrument_mic")
	var mic_doc: Dictionary = store.doc.duplicate(true)
	_join(mic_doc, b)
	var s := KitDoc.find_item(mic_doc, stand)
	# The boom points from the stand in toward the cymbal.
	s["params"]["boom_direction"] = rad_to_deg(atan2(side.x, side.z))
	_put_front(mic_doc, stand, mic, at + side * r + Vector3(0, -0.06, 0))

	store = KitStore.new(mic_doc)
	world = KitWorld.compute(store.doc)
	m = Arrangement.measure(store.doc, world)
	assert_eq(MicChecks.check(store.doc, world), [] as Array[Dictionary], "setup: clear as it is")
	assert_eq(store.check_changes(fix), "", "setup: the store passes the old fix")
	var after := KitStore.with_changes(store.doc, fix)
	assert_false(MicChecks.check(after, KitWorld.compute(after)).is_empty(), "setup: the old fix swings into the mic")
	var got := ArrangementFix.find(store, world, m, tip)
	if not got.is_empty():
		after = KitStore.with_changes(store.doc, got)
		assert_eq(MicChecks.check(after, KitWorld.compute(after)), [] as Array[Dictionary], str(got))
	# The room tip's changes are held to the same.
	assert_eq(ArrangementFix.find(store, world, m, {"kind": "room", "changes": fix}), [])


## A rim clip's mic that dips through its own drum is not an overlap, with or
## without the clip in the list of pieces being checked.
func test_a_mic_is_never_through_its_own_drum_in_part_of_a_kit() -> void:
	var b := KitBuilder.new()
	var drum := b.on_floor("floor_tom", 0, 0)
	var clip := b.on(drum, "hoop_1", "drum_rim_clip", {"arm_length": 8.0, "arm_lean": 0.0})
	var mic := b.on(clip, "clip", "instrument_mic", {"tilt": 60.0})
	var doc := b.doc("t")
	var world := KitWorld.compute(doc)
	var part := {"items": [KitDoc.find_item(doc, drum), KitDoc.find_item(doc, mic)]}
	assert_eq(Overlap.pairs(part, world).size(), 1, "setup: the mic dips into the drum")
	assert_eq(Overlap.pairs(doc, world), [], "the whole kit")
	assert_eq(Overlap.pairs(part, world, {}, Overlap.parents_of(doc)), [], "part of it")
	var ctx := ArrangementFix._context(doc, world, {"pieces": [], "body": {}})
	assert_false(ArrangementFix._overlapped(ctx, drum, mic))


func test_a_fix_is_not_blocked_by_a_mic_on_its_own_drum() -> void:
	var doc := StarterKits.build("Jazz 4-piece")
	var tom := _first(doc, "rack_tom")
	tom["importance"] = "every_bar"
	var arm := KitDoc.find_item(doc, tom["placement"]["parent"])
	arm["params"]["height"] = 25.0
	arm["params"]["reach"] = 25.0
	var b := KitBuilder.new()
	var clip := b.on(tom["id"], "hoop", "drum_rim_clip", {}, 0.0)
	b.on(clip, "clip", "instrument_mic", {"tilt": -30.0})
	_join(doc, b)
	var store := KitStore.new(doc)
	var world := KitWorld.compute(store.doc)
	assert_eq(world["orphans"], PackedStringArray())
	var m := Arrangement.measure(store.doc, world)
	var tip := {}
	for t in Arrangement.tips(store.doc, world, m):
		if (t["ids"] as PackedStringArray).has(tom["id"]):
			tip = t
	assert_eq(tip.get("kind"), "too_far", "setup")
	var fix := ArrangementFix.find(store, world, m, tip)
	assert_false(fix.is_empty())
	assert_eq(store.apply_changes(fix), "")


## The speed budget: Metal double-kick, a mic on a rim clip on every hooped
## drum and a kick mic on a short boom stand at each bass drum.
func test_checks_are_quick() -> void:
	var doc := StarterKits.build("Metal double-kick")
	var at: Dictionary = KitWorld.compute(doc)["xforms"]
	var b := KitBuilder.new()
	var mics := 0
	for it in doc["items"]:
		var t := PartRegistry.get_type(it["type"])
		if t.category != "drums":
			continue
		if t is KickDrum:
			b.on(b.on_floor("short_boom_mic_stand", 0, -110), "clip", "kick_mic")
			mics += 1
			continue
		for s in t.sockets(it["params"]):
			if s.id.begins_with("hoop"):
				# At the hoop's far side, leaning out, as a clean mic-up would.
				var far := 0.0
				var far_z := INF
				for i in 24:
					var z: float = ((at[it["id"]] as Transform3D) * s.pose(i / 24.0).origin).z
					if z < far_z:
						far_z = z
						far = i / 24.0
				b.on(b.on(it["id"], s.id, "drum_rim_clip", {"arm_length": 12.0, "arm_lean": 70.0}, far), "clip", "instrument_mic")
				mics += 1
	_join(doc, b)
	var world := KitWorld.compute(doc)
	assert_true(mics > 10, "setup: %d mics" % mics)
	assert_eq(world["orphans"], PackedStringArray())
	var work := func() -> void:
		MicChecks.check(doc, world)
		Patch.warnings(doc)
	var best := INF
	var runs := 0
	while runs < 3 or (best >= 5.0 and runs < 7):
		best = minf(best, KitStats.timed(work))
		runs += 1
	assert_true(best < 5.0, "%.2f ms at the reference speed (budget 5, best of %d)" % [best, runs])
