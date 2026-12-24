extends TestCase
## The input list: what each mic or DI box picks up, the rows of the patch, the
## summary line and the exports.


func before_each() -> void:
	Detail.set_level("normal")


## A boom stand with a mic of `type` at (x, z) cm. Returns the mic's id.
func _mic(b: KitBuilder, x: float, z: float, params: Dictionary = {}, type: String = "instrument_mic") -> String:
	var stand := b.on_floor("boom_mic_stand", x, z)
	return b.on(stand, "clip", type, params)


## Moves mic `id` in `world` so that its front is at `at`, facing `toward`.
func _aim(doc: Dictionary, world: Dictionary, id: String, at: Vector3, toward: Vector3) -> void:
	var it := KitDoc.find_item(doc, id)
	var front: Dictionary = PartRegistry.get_type(it["type"]).front(it["params"])
	var basis := Basis(Quaternion((front["dir"] as Vector3).normalized(), (toward - at).normalized()))
	world["xforms"][id] = Transform3D(basis, at - basis * (front["pos"] as Vector3))


## The world point of the first strike point of piece `id`, or of its batter
## head for a bass drum.
func _strike(doc: Dictionary, world: Dictionary, id: String) -> Vector3:
	var it := KitDoc.find_item(doc, id)
	var t := PartRegistry.get_type(it["type"])
	var local: Vector3 = (t as KickDrum).batter_centre(it["params"]) if t is KickDrum else t.strike_points(it["params"])[0]["pos"]
	return (world["xforms"][id] as Transform3D) * local


func _picks(doc: Dictionary, world: Dictionary, id: String) -> String:
	return InputList.pickup(doc, world, id)["label"]


func _of_type(doc: Dictionary, type: String) -> Array:
	return doc["items"].filter(func(it: Dictionary) -> bool: return it["type"] == type)


func _snare(b: KitBuilder, x: float, z: float) -> String:
	return b.on(b.on_floor("snare_stand", x, z), "basket", "snare_drum")


func test_a_mic_aimed_at_the_snare_picks_up_the_snare() -> void:
	var b := KitBuilder.new()
	var snare := _snare(b, 0, 0)
	var mic := _mic(b, -60, 0)
	var doc := b.doc("t")
	var world := KitWorld.compute(doc)
	var head := _strike(doc, world, snare)
	_aim(doc, world, mic, head + Vector3(-0.03, 0.04, 0.0), head)
	assert_eq(InputList.pickup(doc, world, mic), {"piece": snare, "label": "Snare"})
	# Straight down: a kit with no cymbals has no overheads this close.
	_aim(doc, world, mic, head + Vector3(0, 0.05, 0), head)
	assert_eq(_picks(doc, world, mic), "Snare")


func test_a_mic_takes_the_piece_nearest_its_line() -> void:
	var b := KitBuilder.new()
	var snare := _snare(b, 0, 0)
	var stand := b.on_floor("hihat_stand", -40, 0)
	var hats := b.on(stand, "top", "hihat_cymbals")
	var mic := _mic(b, -60, 0)
	var doc := b.doc("t")
	var world := KitWorld.compute(doc)
	var top := _strike(doc, world, hats)
	_aim(doc, world, mic, top + Vector3(-0.1, 0.04, 0.0), top)
	assert_eq(InputList.pickup(doc, world, mic), {"piece": hats, "label": "Hi-hat"})
	var head := _strike(doc, world, snare)
	_aim(doc, world, mic, head + Vector3(0.1, 0.08, 0.0), head)
	assert_eq(_picks(doc, world, mic), "Snare")


func test_a_hihat_mic_over_the_only_cymbal_reads_hihat() -> void:
	var b := KitBuilder.new()
	var hats := b.on(b.on_floor("hihat_stand", -40, 0), "top", "hihat_cymbals")
	var mic := _mic(b, -100, 0, {}, "pencil_condenser")
	var doc := b.doc("t")
	var world := KitWorld.compute(doc)
	var top := _strike(doc, world, hats)
	_aim(doc, world, mic, top + Vector3(0, 0.12, 0), top)
	assert_eq(InputList.pickup(doc, world, mic), {"piece": hats, "label": "Hi-hat"})


## A head or cymbal is a disc: a mic hears it where its line meets the disc,
## or at the disc's nearest point to that line, not only at its middle.
func test_a_mic_aimed_at_the_edge_of_a_head_picks_it_up() -> void:
	var b := KitBuilder.new()
	var snare := _snare(b, 0, 0)
	var hats := b.on(b.on_floor("hihat_stand", -30, 0), "top", "hihat_cymbals")
	var mic := _mic(b, -150, 0, {}, "pencil_condenser")
	var doc := b.doc("t")
	var world := KitWorld.compute(doc)
	var top := _strike(doc, world, hats)
	var hat_r: float = PartRegistry.get_type("hihat_cymbals").strike_points(KitDoc.find_item(doc, hats)["params"])[0]["radius"]
	# Straight down from 12 cm over the hi-hat's far half, at 0.6 of its
	# radius: its middle is 40° off the mic's line.
	var at := top + Vector3(0, 0.12, -0.6 * hat_r)
	_aim(doc, world, mic, at, at + Vector3.DOWN)
	assert_eq(InputList.pickup(doc, world, mic), {"piece": hats, "label": "Hi-hat"})
	var head := _strike(doc, world, snare)
	var r: float = PartRegistry.get_type("snare_drum").strike_points(KitDoc.find_item(doc, snare)["params"])[0]["radius"]
	# Straight down over the snare's far edge, its middle 70° off the line.
	at = head + Vector3(0.1, 0.05, -0.1)
	_aim(doc, world, mic, at, at + Vector3.DOWN)
	assert_eq(_picks(doc, world, mic), "Snare")
	# Just past the rim: the nearest of the head is the rim, 11° off.
	at = head + Vector3(r + 0.02, 0.1, 0)
	_aim(doc, world, mic, at, at + Vector3.DOWN)
	assert_eq(_picks(doc, world, mic), "Snare")
	# Down through the hi-hat and the snare's edge below it: the nearer one.
	var x := (maxf(top.x - hat_r, head.x - r) + minf(top.x + hat_r, head.x + r)) * 0.5
	at = Vector3(x, top.y + 0.1, head.z)
	_aim(doc, world, mic, at, at + Vector3.DOWN)
	assert_eq(_picks(doc, world, mic), "Hi-hat")
	at.y = (top.y + head.y) * 0.5
	_aim(doc, world, mic, at, at + Vector3.DOWN)
	assert_eq(_picks(doc, world, mic), "Snare")


func test_toms_are_numbered_high_to_low() -> void:
	# The Rock kit's toms are 10, 12 and 16 in.
	var doc := StarterKits.build("Rock 5-piece")
	var toms := _of_type(doc, "rack_tom")
	toms.sort_custom(func(p: Dictionary, q: Dictionary) -> bool: return p["params"]["diameter"] < q["params"]["diameter"])
	toms.append_array(_of_type(doc, "floor_tom"))
	var b := KitBuilder.new()
	var mics: Array = []
	for t in toms:
		var clip := b.on(t["id"], "hoop", "drum_rim_clip")
		mics.append(b.on(clip, "clip", "instrument_mic"))
	doc["items"].append_array(b.doc("t")["items"])
	var world := KitWorld.compute(doc)
	assert_eq(world["orphans"], PackedStringArray())
	for i in toms.size():
		var head := _strike(doc, world, toms[i]["id"])
		_aim(doc, world, mics[i], head + Vector3(0, 0.05, 0), head)
	assert_eq(mics.map(func(id: String) -> String: return _picks(doc, world, id)), ["Tom 1", "Tom 2", "Floor tom"])


func test_same_size_toms_go_left_to_right_and_floor_toms_are_numbered() -> void:
	var b := KitBuilder.new()
	b.on_floor("throne", 0, 60)
	var right := b.on_floor("floor_tom", 80, 0)
	var left := b.on_floor("floor_tom", -80, 0)
	var mics: Array = [_mic(b, -200, 0), _mic(b, 200, 0)]
	var doc := b.doc("t")
	var world := KitWorld.compute(doc)
	for i in 2:
		var head := _strike(doc, world, [left, right][i])
		_aim(doc, world, mics[i], head + Vector3(0, 0.05, 0), head)
	assert_eq([_picks(doc, world, mics[0]), _picks(doc, world, mics[1])], ["Floor tom 1", "Floor tom 2"])


## Each tube of tube toms is a tom of its own: Metal's eight 5 in tubes come
## before its 10, 12 and 13 in toms, left to right as the drummer sees them.
func test_each_tube_of_tube_toms_is_a_tom() -> void:
	var doc := StarterKits.build("Metal double-kick")
	var world := KitWorld.compute(doc)
	var labels := InputList.labels(doc, world)
	var frame := (BodyDims.for_kit(doc, world)["xform"] as Transform3D).affine_inverse()
	var tubes: Array = []  # [x in the drummer's frame, label]
	for it in _of_type(doc, "tube_toms"):
		for sp in PartRegistry.get_type("tube_toms").strike_points(it["params"]):
			var pos: Vector3 = (world["xforms"][it["id"]] as Transform3D) * (sp["pos"] as Vector3)
			tubes.append([(frame * pos).x, labels.get(InputList.tube_key(it["id"], sp["id"]), "none")])
	tubes.sort()
	assert_eq(tubes.map(func(t: Array) -> String: return t[1]),
		["Tom 1", "Tom 2", "Tom 3", "Tom 4", "Tom 5", "Tom 6", "Tom 7", "Tom 8"])
	var toms := _of_type(doc, "rack_tom")
	toms.sort_custom(func(p: Dictionary, q: Dictionary) -> bool: return p["params"]["diameter"] < q["params"]["diameter"])
	assert_eq(toms.map(func(it: Dictionary) -> String: return labels[it["id"]]), ["Tom 9", "Tom 10", "Tom 11"])
	# A mic over a tube picks up that tube, as part of the tube toms.
	var tube: Dictionary = _of_type(doc, "tube_toms")[0]
	var sp: Dictionary = PartRegistry.get_type("tube_toms").strike_points(tube["params"])[2]
	var b := KitBuilder.new()
	var mic := _mic(b, 300, 300)
	doc["items"].append_array(b.doc("t")["items"])
	world = KitWorld.compute(doc)
	var head: Vector3 = (world["xforms"][tube["id"]] as Transform3D) * (sp["pos"] as Vector3)
	_aim(doc, world, mic, head + Vector3(0, 0.05, 0), head)
	assert_eq(InputList.pickup(doc, world, mic),
		{"piece": tube["id"], "label": labels.get(InputList.tube_key(tube["id"], sp["id"]), "none")})


## Two or more pieces with the same short name are numbered, nearest the
## throne first, or in kit order with no throne.
func test_repeated_short_names_are_numbered_nearest_the_throne_first() -> void:
	# Fusion's 14 in snare is by the throne, its 10 in side snare out to the left.
	var doc := StarterKits.build("Fusion")
	var labels := InputList.labels(doc, KitWorld.compute(doc))
	var snares := {}
	for it in _of_type(doc, "snare_drum"):
		snares[labels[it["id"]]] = float(it["params"]["diameter"])
	assert_eq(snares, {"Snare 1": 14.0, "Snare 2": 10.0})
	var b := KitBuilder.new()
	var far := b.on_floor("kick_drum", 0, -200)
	var near := b.on_floor("kick_drum", 0, 0)
	var one := _snare(b, 80, 60)
	doc = b.doc("t")
	labels = InputList.labels(doc, KitWorld.compute(doc))
	assert_eq([labels[far], labels[near], labels[one]], ["Kick 1", "Kick 2", "Snare"])
	b.on_floor("throne", 0, 60)
	doc = b.doc("t")
	labels = InputList.labels(doc, KitWorld.compute(doc))
	assert_eq([labels[far], labels[near], labels[one]], ["Kick 2", "Kick 1", "Snare"])


## An overhead stand with a pencil condenser pointing down, its front at world x
## and `y`. Returns the mic's id.
func _overhead(doc: Dictionary, x: float, y: float) -> String:
	var b := KitBuilder.new()
	var stand := b.on_floor("overhead_boom_stand", 0, -100, 0, {"height": y * 100.0})
	var mic := b.on(stand, "clip", "pencil_condenser", {"tilt": -90.0})
	doc["items"].append_array(b.doc("t")["items"])
	var p: Dictionary = KitDoc.find_item(doc, stand)["placement"]
	var at := _front(doc, mic)
	p["x"] = float(p["x"]) + x - at["pos"].x
	at = _front(doc, mic)
	assert_true(at["dir"].y < -0.5, "points down: %s" % at["dir"])
	assert_near(at["pos"].x, x, 1e-3)
	return mic


func _front(doc: Dictionary, id: String) -> Dictionary:
	var it := KitDoc.find_item(doc, id)
	var xform: Transform3D = KitWorld.compute(doc)["xforms"][id]
	var front: Dictionary = PartRegistry.get_type(it["type"]).front(it["params"])
	return {"pos": xform * (front["pos"] as Vector3), "dir": xform.basis * (front["dir"] as Vector3)}


func test_overheads_are_left_and_right_as_the_drummer_sees_them() -> void:
	var doc := StarterKits.build("Rock 5-piece")
	var world := KitWorld.compute(doc)
	var top := 0.0
	for it in doc["items"]:
		if PartRegistry.get_type(it["type"]).category == "cymbals":
			top = maxf(top, _strike(doc, world, it["id"]).y)
	var left := _overhead(doc, -0.5, top + 0.7)
	var right := _overhead(doc, 0.5, top + 0.7)
	world = KitWorld.compute(doc)
	assert_eq(InputList.pickup(doc, world, left), {"piece": "", "label": "Overhead L"})
	assert_eq(_picks(doc, world, right), "Overhead R")
	var s := KitStore.new(doc)
	s.mirror_kit()
	world = KitWorld.compute(s.doc)
	assert_eq(_picks(s.doc, world, left), "Overhead R")
	assert_eq(_picks(s.doc, world, right), "Overhead L")


func test_a_vocal_mic_at_the_mouth_is_vocal() -> void:
	var b := KitBuilder.new()
	b.on_floor("throne", 0, 35)
	var mic := _mic(b, -80, 0, {}, "vocal_mic")
	var doc := b.doc("t")
	var world := KitWorld.compute(doc)
	var body := BodyDims.for_kit(doc, world)
	var h: float = body["height_cm"] / 100.0
	var mouth := (body["xform"] as Transform3D) * Vector3(0, body["seat_y"] + 0.405 * h, -0.07 * h)
	_aim(doc, world, mic, mouth + Vector3(0, 0, -0.05), mouth)
	assert_eq(InputList.pickup(doc, world, mic), {"piece": "", "label": "Vocal"})
	_aim(doc, world, mic, mouth + Vector3(0, 0, -0.5), mouth)
	assert_eq(_picks(doc, world, mic), "Room", "too far from the mouth")


func test_room_and_nothing() -> void:
	var b := KitBuilder.new()
	var snare := _snare(b, 0, 0)
	var mic := _mic(b, -100, 0)
	var doc := b.doc("t")
	var world := KitWorld.compute(doc)
	var head := _strike(doc, world, snare)
	_aim(doc, world, mic, head + Vector3(3.0, 0, 0), head)
	assert_eq(_picks(doc, world, mic), "Room")
	_aim(doc, world, mic, head + Vector3(1.2, 0, 0), head + Vector3(2.0, 0, 0))
	assert_eq(InputList.pickup(doc, world, mic), {"piece": "", "label": "nothing"})


func test_a_di_box_picks_up_its_source_and_the_sub_kick_itself() -> void:
	var b := KitBuilder.new()
	var module := b.on_floor("drum_module", -100, 0)
	var di := b.on_floor("di_box", 0, 0, 0, {"source": module})
	var unfed := b.on_floor("di_box", 50, 0)
	var sub := b.on_floor("sub_kick", 100, 0)
	var doc := b.doc("t")
	var world := KitWorld.compute(doc)
	var t := PartRegistry.get_type("drum_module")
	assert_eq(InputList.pickup(doc, world, di),
		{"piece": module, "label": t.parts_label(KitDoc.find_item(doc, module)["params"], "in")})
	assert_eq(_picks(doc, world, unfed), "nothing")
	assert_eq(InputList.pickup(doc, world, sub), {"piece": "", "label": "Sub-kick"})


func test_rows_order_and_columns() -> void:
	var b := KitBuilder.new()
	var box := b.on_floor("stage_box", 150, 0)
	var loose := _mic(b, 0, -200)
	var third := _mic(b, 0, -100, {"plug": box, "input": 3})
	var first := _mic(b, 0, 0, {"plug": box, "input": 1})
	var second := _mic(b, 0, 100, {"plug": box, "input": 2})
	var di := b.on_floor("di_box", 100, 100, 0, {"style": "stereo", "plug": box, "input": 5})
	var doc := b.doc("t")
	doc["units"] = "cm"
	var rows := InputList.rows(doc, KitWorld.compute(doc))
	assert_eq(rows.map(func(r: Dictionary) -> String: return r["id"]), [first, second, third, di, loose])
	assert_eq(rows.map(func(r: Dictionary) -> String: return r["input"]), ["1", "2", "3", "5–6", "—"])
	if rows.size() != 5:
		return
	assert_eq(rows[0], {"id": first, "input": "1", "picks_up": "Room", "mic": "Instrument mic",
		"held_by": "Boom stand", "cable": "5 m"})
	assert_eq([rows[3]["mic"], rows[3]["held_by"]], ["DI box", "—"])
	assert_eq([rows[4]["cable"], rows[4]["held_by"]], ["not plugged in", "Boom stand"])
	doc["units"] = "in"
	assert_eq(InputList.rows(doc, KitWorld.compute(doc))[0]["cable"], "15 ft")


func test_rows_are_ordered_by_target_then_input() -> void:
	var b := KitBuilder.new()
	var desk := b.on_floor("mixing_console", 300, 100)
	var box := b.on_floor("stage_box", 300, 0)
	var on_box := _mic(b, 0, 0, {"plug": box, "input": 1})
	var on_desk := _mic(b, 0, 100, {"plug": desk, "input": 2})
	var doc := b.doc("t")
	assert_eq(InputList.rows(doc, KitWorld.compute(doc)).map(func(r: Dictionary) -> String: return r["id"]),
		[on_desk, on_box])


func test_held_by_names_each_holder() -> void:
	var b := KitBuilder.new()
	var snare := _snare(b, 0, 0)
	var expected := {}
	expected[b.on(b.on(snare, "hoop", "drum_rim_clip", {}, 0.3), "clip", "instrument_mic")] = "Rim clip"
	expected[b.on(snare, "hoop", "clip_on_drum_mic", {}, 0.7)] = "On the drum"
	var x := 100
	for pair in [["short_boom_mic_stand", "Short boom"], ["boom_mic_stand", "Boom stand"],
			["overhead_boom_stand", "Overhead stand"], ["round_base_mic_stand", "Round base"]]:
		expected[b.on(b.on_floor(pair[0], x, 0), "clip", "instrument_mic")] = pair[1]
		x += 100
	expected[b.on_floor("sub_kick", 0, -100)] = "—"
	var doc := b.doc("t")
	var rows := InputList.rows(doc, KitWorld.compute(doc))
	assert_eq(rows.size(), expected.size())
	for r in rows:
		assert_eq(r["held_by"], expected[r["id"]], r["mic"])


func test_summary() -> void:
	var b := KitBuilder.new()
	var desk := b.on_floor("mixing_console", 300, 100)
	var box := b.on_floor("stage_box", 300, 0, 0, {"console": desk})
	for i in 12:
		_mic(b, 0, i * 50, {"plug": box, "input": i + 1})
	var doc := b.doc("t")
	assert_eq(InputList.summary(doc), "12 of 16 console channels · 12 of 16 stage box inputs")
	var desk_only := doc.duplicate(true)
	desk_only["items"] = desk_only["items"].filter(func(it: Dictionary) -> bool: return it["id"] != box)
	assert_eq(InputList.summary(desk_only), "0 of 16 console channels")
	var box_only := doc.duplicate(true)
	box_only["items"] = box_only["items"].filter(func(it: Dictionary) -> bool: return it["id"] != desk)
	assert_eq(InputList.summary(box_only), "12 of 16 stage box inputs")
	assert_eq(InputList.summary(KitDoc.new_doc()), "Nothing to plug into yet.")


func test_orphan_and_unknown_sources_are_skipped() -> void:
	# Review Focus 2.
	var b := KitBuilder.new()
	var box := b.on_floor("stage_box", 300, 0)
	var gone := b.on_floor("floor_tom", 100, 0)
	var clip := b.on(gone, "hoop_1", "drum_rim_clip")
	var orphan := b.on(clip, "clip", "instrument_mic", {"plug": box, "input": 1})
	var unknown := _mic(b, -200, 0, {"plug": box, "input": 2})
	var kept := _mic(b, 0, 0, {"plug": box, "input": 3})
	var doc := b.doc("t")
	doc["items"] = doc["items"].filter(func(it: Dictionary) -> bool: return it["id"] != gone)
	KitDoc.find_item(doc, unknown)["type"] = "no_such_mic"
	var world := KitWorld.compute(doc)
	assert_eq(InputList.rows(doc, world).map(func(r: Dictionary) -> String: return r["id"]), [kept])
	for id in [orphan, unknown, "no_such_id"]:
		assert_eq(InputList.pickup(doc, world, id), {"piece": "", "label": "nothing"})


## A kick with its mic on a short boom stand, plugged into a stage box.
func _kick_kit() -> Array:
	var b := KitBuilder.new()
	var kick := b.on_floor("kick_drum", 0, -50)
	var box := b.on_floor("stage_box", 200, 0)
	var mic := b.on(b.on_floor("short_boom_mic_stand", 0, -120), "clip", "kick_mic", {"plug": box, "input": 1})
	var doc := b.doc("Kit")
	doc["units"] = "cm"
	var world := KitWorld.compute(doc)
	var head := _strike(doc, world, kick)
	_aim(doc, world, mic, head + Vector3(0, 0, -0.5), head)
	return [doc, world]


func test_text_export_has_the_input_list() -> void:
	var kit := _kick_kit()
	var inputs := InputList.rows(kit[0], kit[1])
	var list := PartsList.rows(kit[0], kit[1])
	var text := PartsList.to_text(list, "Kit", inputs)
	assert_true(text.begins_with(PartsList.to_text(list, "Kit")), "after the parts")
	assert_true(text.ends_with("\nInput list\n  In · Picks up · Mic · Held by · Cable\n  1 · Kick · Kick drum mic · Short boom · 5 m\n"), text)


func test_csv_export_has_the_input_list() -> void:
	var kit := _kick_kit()
	var inputs := InputList.rows(kit[0], kit[1])
	var list := PartsList.rows(kit[0], kit[1])
	var csv := PartsList.to_csv(list, inputs)
	assert_true(csv.begins_with(PartsList.to_csv(list)), "after the parts")
	assert_true(csv.ends_with("\nInput list\nIn,Picks up,Mic,Held by,Cable\n1,Kick,Kick drum mic,Short boom,5 m\n"), csv)


func test_the_parts_list_dialog_saves_the_input_list() -> void:
	var dlg := PartsListDialog.new()
	var b := KitBuilder.new()
	_mic(b, 0, 0)
	var doc := b.doc("Kit")
	dlg.fill(doc)
	var path := "user://input_list_test.txt"
	assert_eq(dlg.save_text(path), OK)
	assert_true(FileAccess.get_file_as_string(path).contains("Input list\n"))
	path = "user://input_list_test.csv"
	assert_eq(dlg.save_csv(path), OK)
	assert_true(FileAccess.get_file_as_string(path).contains("Input list\n"))
	DirAccess.remove_absolute("user://input_list_test.txt")
	DirAccess.remove_absolute("user://input_list_test.csv")
	dlg.free()
