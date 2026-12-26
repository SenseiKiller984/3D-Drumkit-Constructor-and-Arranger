extends TestCase


## A kit on a stage with the riser on, its decks laid out as the app keeps
## them (StageRules.relay), after the kit's own pieces. The decks get fixed
## ids, so every call gives the same kit.
func _sample_doc() -> Dictionary:
	var d := FixtureTypes.chain_doc()
	d["name"] = "Sample"
	d["units"] = "cm"
	d["environment"]["mode"] = "stage"
	d["environment"]["room"].merge(RoomRules.defaults("stage"), true)
	d["environment"]["riser"]["enabled"] = true
	d["drummer"]["height_cm"] = 182.5
	d["items"][0]["placement"] = KitDoc.floor_placement(0.123456789, -0.1, 33.3)
	StageRules.relay(d)
	var n := 0
	for it in d["items"]:
		if it.has("built"):
			it["id"] = "deck%d" % n
			n += 1
	StageRules.sync(d)
	return d


func _damaged_json() -> String:
	var items := [
		{"id": "h", "type": "laser_harp", "params": {}, "placement": KitDoc.floor_placement(0, 0)},
		{"id": "tall", "type": "fx_post", "params": {"height": 900}, "placement": {"kind": "floor", "x": "oops"}},
		{"id": "lost", "type": "fx_disc", "params": {}, "placement": KitDoc.mount_placement("ghost", "top")},
		{"id": "p", "type": "fx_clamp", "params": {}, "placement": KitDoc.mount_placement("q", "out")},
		{"id": "q", "type": "fx_clamp", "params": {}, "placement": KitDoc.mount_placement("p", "out")},
	]
	return JSON.stringify({"format": "drumkit", "version": 1, "name": "Damaged", "items": items})


func test_round_trip_is_identical() -> void:
	var d := _sample_doc()
	var r := KitFile.parse(KitFile.serialize(d))
	assert_eq(r["doc"], d)
	assert_eq(r["notes"].size(), 0)


func test_not_a_kit_file() -> void:
	assert_eq(KitFile.parse("{oops")["error"], "This isn't a drum kit file.")
	assert_eq(KitFile.parse("{\"hello\": 1}")["error"], "This isn't a drum kit file.")
	assert_eq(KitFile.parse("[1, 2]")["error"], "This isn't a drum kit file.")
	assert_eq(KitFile.parse("")["error"], "This isn't a drum kit file.")


func test_newer_version_refused() -> void:
	assert_eq(KitFile.parse("{\"format\":\"drumkit\",\"version\":6,\"items\":[]}")["error"], "This kit was made by a newer version of the app.")


func test_missing_sections_are_filled() -> void:
	var r := KitFile.parse("{\"format\":\"drumkit\",\"version\":1}")
	assert_eq(r["doc"], KitDoc.new_doc("Untitled kit"))


func test_bad_settings_are_repaired() -> void:
	var r := KitFile.parse(JSON.stringify({"format": "drumkit", "version": 1, "units": "furlongs", "environment": {"mode": "moon", "stage": {"height": 9}}, "drummer": {"height_cm": "tall"}}))
	assert_eq(r["doc"]["units"], "in")
	assert_eq(r["doc"]["environment"]["mode"], "floor")
	assert_eq(r["doc"]["environment"]["stage"]["height"], 2.0)
	assert_eq(r["doc"]["drummer"]["height_cm"], 175.0)


func test_damaged_items_are_dropped_with_notes() -> void:
	var r := KitFile.parse(_damaged_json())
	assert_eq(r["doc"]["items"].size(), 1)
	assert_eq(r["doc"]["items"][0]["params"]["height"], 185.0)
	assert_eq(r["doc"]["items"][0]["placement"], KitDoc.floor_placement(0, 0, 0))
	assert_eq(Array(r["notes"]), ["Skipped 1 unknown part: 'laser_harp'.", "Removed 3 pieces whose mount was missing."])


func test_wrong_kind_and_overfull_mounts_are_dropped() -> void:
	var d := FixtureTypes.chain_doc()
	d["items"].append({"id": "second", "type": "fx_disc", "params": {}, "placement": KitDoc.mount_placement("arm", "top"), "locked": false})
	d["items"].append({"id": "wrong", "type": "fx_disc", "params": {}, "placement": KitDoc.mount_placement("post", "tube"), "locked": false})
	var r := KitFile.parse(KitFile.serialize(d))
	assert_eq(r["doc"]["items"].size(), 4)
	assert_eq(Array(r["notes"]), ["Removed 2 pieces whose mount was missing."])


func test_duplicate_ids_are_reissued() -> void:
	var d := FixtureTypes.chain_doc()
	d["items"].append({"id": "post", "type": "fx_post", "params": {"height": 100.0}, "placement": KitDoc.floor_placement(1, 0), "locked": false})
	var r := KitFile.parse(KitFile.serialize(d))
	var ids := {}
	for it in r["doc"]["items"]:
		ids[it["id"]] = true
	assert_eq(ids.size(), 5)


## Godot reads about one long number in eight back one step off in its last
## digit. A kit saved and opened again still saves to the same file, and keeps
## its positions to well under a micrometre.
func test_save_open_save_gives_the_same_file() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for run in 40:
		# Floor points from the 3D view are single precision, like these.
		var x := float(Vector2(rng.randf_range(-2.0, 2.0), 0).x)
		var z := rng.randf_range(-2.0, 2.0)
		if run == 0:
			x = float(Vector2(0.075, 0).x)
			z = float(Vector2(-0.235, 0).x)
		var d := _sample_doc()
		d["items"][0]["placement"] = KitDoc.floor_placement(x, z, rng.randf_range(-170.0, 170.0))
		var text := KitFile.serialize(d)
		var back: Dictionary = KitFile.parse(text)["doc"]
		assert_eq(KitFile.serialize(back), text, "saving again changes nothing (run %d)" % run)
		var p: Dictionary = back["items"][0]["placement"]
		assert_true(absf(float(p["x"]) - x) < 1e-6 and absf(float(p["z"]) - z) < 1e-6, "position kept (run %d)" % run)

func test_save_and_load_path() -> void:
	var p := "user://test_kit.drumkit.json"
	assert_eq(KitFile.save(p, _sample_doc()), OK)
	assert_eq(KitFile.save(p, _sample_doc()), OK)
	assert_eq(KitFile.load_path(p)["doc"], _sample_doc())
	DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func test_load_missing_file() -> void:
	assert_eq(KitFile.load_path("user://nope.drumkit.json")["error"], "Couldn't read nope.drumkit.json.")


func test_autosave_round_trip() -> void:
	var s := KitStore.new(_sample_doc())
	var a := Autosave.new()
	a.path = "user://test_autosave.drumkit.json"
	a.attach(s)
	a.save_now()
	assert_eq(Autosave.restore(a.path), _sample_doc())
	DirAccess.remove_absolute(ProjectSettings.globalize_path(a.path))
	assert_eq(Autosave.restore(a.path), {})
	a.free()


func test_open_is_one_undo_step() -> void:
	var p := "user://test_open_undo.drumkit.json"
	assert_eq(KitFile.save(p, _sample_doc()), OK)
	var unsaved := KitDoc.new_doc()
	unsaved["name"] = "Unsaved work"
	var s := KitStore.new(unsaved)
	var fa := FileActions.new()
	fa.bind(s)
	assert_eq(fa.open_path(p), "")
	assert_eq(s.doc["name"], "Sample")
	assert_true(s.undo(), "Open can be undone")
	assert_eq(s.doc["name"], "Unsaved work", "the previous kit comes back")
	fa.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


# --- version 1 kits: the single "Cymbal" entry ------------------------------

## A version 1 kit text: a boom stand per cymbal, each old cymbal on its top.
func _v1(cymbals: Array, free_mode := false) -> String:
	var items := []
	for i in cymbals.size():
		var stand := "s%d" % i
		items.append({"id": stand, "type": "boom_cymbal_stand", "params": {}, "placement": KitDoc.floor_placement(i * 0.8, -1.0, 10.0 * i)})
		items.append({"id": "c%d" % i, "type": "cymbal", "params": cymbals[i], "placement": KitDoc.mount_placement(stand, "top", 0.5, 15.0)})
	return JSON.stringify({"format": "drumkit", "version": 1, "name": "Old", "free_mode": free_mode, "items": items})


func _cym(r: Dictionary, i: int) -> Dictionary:
	return KitDoc.find_item(r["doc"], "c%d" % i)


func test_version_1_cymbals_open_as_their_new_entries() -> void:
	var old := [
		{"kind": "crash", "size": 16.0, "weight": "thin", "finish": "brilliant"},
		{"kind": "splash", "size": 8.0, "weight": "paper_thin", "finish": "traditional"},
		{"kind": "crash_ride", "size": 18.0, "weight": "medium", "finish": "dark"},
		{"kind": "ride", "size": 22.0, "weight": "heavy", "finish": "raw"},
		{"kind": "flat_ride", "size": 20.0, "weight": "thin", "finish": "dark"},
		{"kind": "china", "size": 18.0, "weight": "medium", "finish": "brilliant"},
		{"kind": "swish", "size": 20.0, "weight": "thin", "finish": "traditional", "rivets": true},
		{"kind": "bell", "size": 9.0, "weight": "heavy", "finish": "brilliant"},
		{"kind": "effect", "size": 14.0, "weight": "thin", "finish": "raw"},
	]
	var want := [["crash_cymbal", ""], ["splash_cymbal", ""], ["crash_ride_cymbal", ""], ["ride_cymbal", "standard"], ["ride_cymbal", "flat"],
		["china_cymbal", ""], ["swish_cymbal", ""], ["bell_cymbal", "bell"], ["effect_cymbal", ""]]
	var r := KitFile.parse(_v1(old))
	assert_eq(r["notes"], PackedStringArray())
	assert_eq(r["doc"]["items"].size(), 18, "every piece opens")
	for i in old.size():
		var it := _cym(r, i)
		var tag: String = old[i]["kind"]
		assert_eq(it["type"], want[i][0], tag)
		assert_eq(it["params"].get("kind", ""), want[i][1], tag)
		for k in ["size", "weight", "finish"]:
			assert_eq(it["params"][k], old[i][k], "%s %s" % [tag, k])
		assert_eq(it["placement"], KitDoc.mount_placement("s%d" % i, "top", 0.5, 15.0), tag)
	assert_eq(KitDoc.find_item(r["doc"], "s3")["placement"], KitDoc.floor_placement(2.4, -1.0, 30.0))


func test_old_holes_become_o_zone_and_rivets_stay() -> void:
	var r := KitFile.parse(_v1([{"kind": "bell", "size": 8.0, "holes": true, "rivets": true}]))
	var it := _cym(r, 0)
	assert_eq(it["type"], "bell_cymbal")
	assert_eq(it["params"]["holes"], "o_zone")
	assert_true(it["params"]["rivets"])


func test_old_swish_without_rivets_stays_without() -> void:
	var it := _cym(KitFile.parse(_v1([{"kind": "swish", "size": 20.0}])), 0)
	assert_eq(it["type"], "swish_cymbal")
	assert_false(it["params"]["rivets"], "the saved kit had none")
	assert_false(it["params"]["inverted"])


func test_old_effect_keeps_no_holes() -> void:
	var it := _cym(KitFile.parse(_v1([{"kind": "effect", "size": 16.0, "inverted": true}])), 0)
	assert_eq(it["type"], "effect_cymbal")
	assert_eq(it["params"]["holes"], "none")
	assert_true(it["params"]["inverted"])


func test_out_of_range_sizes_come_into_range_with_a_note() -> void:
	var r := KitFile.parse(_v1([{"kind": "crash", "size": 26.0}]))
	assert_eq(_cym(r, 0)["params"]["size"], 24.0)
	assert_eq(r["notes"], PackedStringArray(["Adjusted 1 cymbal size to fit its new catalog entry."]))
	var two := KitFile.parse(_v1([{"kind": "crash", "size": 26.0}, {"kind": "bell", "size": 4.0}, {"kind": "splash", "size": 4.0}, {"kind": "ride", "size": 14.0}]))
	assert_eq(_cym(two, 3)["params"]["size"], 16.0)
	assert_eq(two["notes"], PackedStringArray(["Adjusted 2 cymbal sizes to fit their new catalog entries."]))


func test_free_mode_keeps_sizes_past_the_ranges() -> void:
	var r := KitFile.parse(_v1([{"kind": "crash", "size": 30.0}], true))
	assert_eq(_cym(r, 0)["params"]["size"], 30.0)
	assert_eq(r["notes"], PackedStringArray())


func test_missing_or_unknown_kind_opens_as_a_crash() -> void:
	var r := KitFile.parse(_v1([{"size": 18.0}, {"kind": "gong", "size": 18.0}, {"kind": 7, "size": 18.0}]))
	for i in 3:
		assert_eq(_cym(r, i)["type"], "crash_cymbal", str(i))
		assert_false(_cym(r, i)["params"].has("kind"), str(i))


func test_a_kit_saved_now_says_version_5_and_reopens_the_same() -> void:
	assert_eq(KitDoc.VERSION, 5)
	var d := StarterKits.build("Metal double-kick")
	var text := KitFile.serialize(d)
	assert_eq(JSON.parse_string(text)["version"], 5.0)
	var r := KitFile.parse(text)
	assert_eq(r["notes"], PackedStringArray())
	assert_eq(KitFile.serialize(r["doc"]), text)


# --- version 3: the room -----------------------------------------------------

func test_version_3_round_trip_with_room() -> void:
	var d := _sample_doc()
	var room: Dictionary = d["environment"]["room"]
	room.merge(RoomRules.defaults("stage"), true)
	room["enabled"] = true
	room["height"] = 7.5
	room["audience"] = "full"
	room["playing"] = "soft"
	room["materials"] = {"floor": "carpet", "ceiling": "acoustic_tiles", "front": "glass", "back": "curtains", "left": "brick", "right": "wood_panel"}
	var r := KitFile.parse(KitFile.serialize(d))
	assert_eq(r["doc"], d)
	assert_eq(r["notes"].size(), 0)


## The room each setting keeps while the other is in use is saved with the
## kit and opens again as it was.
func test_saved_rooms_round_trip() -> void:
	var s := KitStore.new(_sample_doc())
	s.set_setting("environment.mode", "floor")
	s.set_setting("environment.room.length", 6.0)
	s.set_setting("environment.room.materials.left", "brick")
	s.set_setting("environment.mode", "stage")
	var saved: Dictionary = s.doc["environment"]["room"]["saved"]
	assert_eq(saved.keys(), ["floor"])
	var r := KitFile.parse(KitFile.serialize(s.doc))
	assert_eq(r["notes"].size(), 0)
	assert_eq(r["doc"], s.doc)
	assert_eq(r["doc"]["version"], 5)
	var back := KitStore.new(r["doc"])
	back.set_setting("environment.mode", "floor")
	assert_eq(back.doc["environment"]["room"]["length"], 6.0)
	assert_eq(back.doc["environment"]["room"]["materials"]["left"], "brick")


## A saved room keeps only what a setting remembers, within the room's
## limits; anything else, or a setting that doesn't exist, is dropped.
func test_bad_saved_rooms_are_repaired() -> void:
	var r := KitFile.parse(JSON.stringify({"format": "drumkit", "version": 3, "environment": {"mode": "stage", "room": {"saved": {
		"floor": {"length": 500, "width": 0.2, "height": "tall", "from_back": 7.0, "enabled": true, "playing": "loud",
			"materials": {"floor": "lava", "left": "brick", "ceiling": "acoustic_tiles", "door": "glass"}, "colour": "red"},
		"garden": {"length": 5.0}}}}}))
	var saved: Dictionary = r["doc"]["environment"]["room"]["saved"]
	assert_eq(saved.keys(), ["floor"], "only the settings there are")
	var floor_room: Dictionary = saved.get("floor", {})
	var want := RoomRules.defaults("floor")
	want.merge({"length": 100.0, "width": 1.5, "from_back": 7.0, "from_left": 1.5}, true)
	want["materials"].merge({"left": "brick", "ceiling": "acoustic_tiles"}, true)
	assert_eq(floor_room, want, "clamped, with the setting's own defaults where a value is bad")
	for bad in [5, "x", [], {"floor": 3}]:
		var raw := {"format": "drumkit", "version": 3, "environment": {"room": {"saved": bad}}}
		assert_eq(KitFile.parse(JSON.stringify(raw))["doc"]["environment"]["room"]["saved"], {}, str(bad))


## Room pieces dropped for having no valid place get their own note, apart
## from pieces whose mount was missing.
func test_room_pieces_without_a_place_have_their_own_note() -> void:
	var raw := KitDoc.new_doc()
	raw["environment"]["room"]["enabled"] = true
	raw["items"] = [
		{"id": "trap", "type": "bass_trap", "params": {}, "placement": {"kind": "surface", "surface": "left", "u": 1.0, "v": 1.0}},
		{"id": "panel", "type": "wall_panel", "params": {}, "placement": {"kind": "corner", "corner": "back_left"}},
		{"id": "floor", "type": "wall_panel", "params": {}, "placement": KitDoc.floor_placement(0, 0)},
		{"id": "lost", "type": "fx_disc", "params": {}, "placement": KitDoc.mount_placement("ghost", "top")},
	]
	var r := KitFile.parse(JSON.stringify(raw))
	assert_eq(Array(r["notes"]), ["Removed 1 piece whose mount was missing.", "Removed 3 room pieces that had no valid place."])
	assert_eq(r["doc"]["items"], [])
	raw["items"] = raw["items"].slice(0, 1)
	assert_eq(Array(KitFile.parse(JSON.stringify(raw))["notes"]), ["Removed 1 room piece that had no valid place."])


func _v2(mode: String) -> Dictionary:
	return KitFile.parse(JSON.stringify({"format": "drumkit", "version": 2, "environment": {"mode": mode}}))


func test_version_2_opens_with_walls_off() -> void:
	for mode in ["floor", "stage"]:
		var room: Dictionary = _v2(mode)["doc"]["environment"]["room"]
		var want := (RoomRules.HALL if mode == "stage" else RoomRules.PRACTICE).duplicate(true)
		want.merge({"enabled": false, "audience": "empty", "playing": "medium", "hidden_pieces": [], "saved": {}})
		assert_eq(room, want, mode)


func test_a_bad_room_is_repaired() -> void:
	# Metric, so a 15 m stage is on the deck grid.
	var r := KitFile.parse(JSON.stringify({"format": "drumkit", "version": 3, "units": "cm", "environment": {"mode": "stage",
			"stage": {"width": 15.0}, "room": {"enabled": true, "width": 5.0, "materials": {"floor": "lava", "left": "acoustic_tiles"}}}}))
	var room: Dictionary = r["doc"]["environment"]["room"]
	assert_true(room["enabled"])
	assert_near(room["width"], 15.0 + 2.0 * StageStairs.run(0.6), 1e-6, "the room fits round the stage and its stairs")
	assert_eq(room["materials"], RoomRules.HALL["materials"], "bad materials take the hall's")
	assert_eq(room["height"], 6.0)


# --- version 4: importance ----------------------------------------------------

func _item_of(doc: Dictionary, type_id: String) -> Dictionary:
	for it in doc["items"]:
		if it["type"] == type_id:
			return it
	fail("no %s in the kit" % type_id)
	return {}


## A starter kit as a version 3 file had it: no "importance" keys.
func _rock_raw(version: int) -> Dictionary:
	var raw := StarterKits.build("Rock 5-piece")
	raw["version"] = version
	return raw


func test_version_3_opens_with_starting_values() -> void:
	var r := KitFile.parse(JSON.stringify(_rock_raw(3)))
	assert_eq(r["notes"], PackedStringArray())
	assert_eq(r["doc"]["version"], 5)
	assert_eq(Importance.of(r["doc"], _item_of(r["doc"], "ride_cymbal")), "often")
	assert_eq(Importance.of(r["doc"], _item_of(r["doc"], "snare_drum")), "every_bar")


func test_version_4_keeps_importance() -> void:
	var raw := _rock_raw(4)
	_item_of(raw, "snare_drum")["importance"] = "rarely"
	var r := KitFile.parse(JSON.stringify(raw))
	assert_eq(r["notes"], PackedStringArray())
	assert_eq(_item_of(r["doc"], "snare_drum").get("importance"), "rarely")
	# Saving writes every playable item's value, so compare what is written.
	var text := KitFile.serialize(r["doc"])
	var again := KitFile.parse(text)
	assert_eq(_item_of(again["doc"], "snare_drum").get("importance"), "rarely")
	assert_eq(KitFile.serialize(again["doc"]), text)


func test_save_writes_importance_for_every_playable_item() -> void:
	var text := KitFile.serialize(StarterKits.build("Rock 5-piece"))
	var raw: Dictionary = JSON.parse_string(text)
	for it in raw["items"]:
		assert_eq(it.has("importance"), Importance.playable(it["type"]), it["type"])


func test_save_leaves_the_kit_as_it_was() -> void:
	var d := StarterKits.build("Rock 5-piece")
	var before := d.duplicate(true)
	KitFile.serialize(d)
	assert_eq(d, before)


func test_unknown_importance_and_keys_on_stands_are_dropped() -> void:
	var raw := _rock_raw(4)
	_item_of(raw, "snare_drum")["importance"] = "loud"
	_item_of(raw, "snare_stand")["importance"] = "often"
	var r := KitFile.parse(JSON.stringify(raw))
	assert_eq(r["notes"], PackedStringArray())
	assert_eq(Importance.of(r["doc"], _item_of(r["doc"], "snare_drum")), "every_bar")
	assert_false(_item_of(r["doc"], "snare_drum").has("importance"))
	assert_false(_item_of(r["doc"], "snare_stand").has("importance"))


## The pieces a saved room keeps are cleaned like the kit's own: a piece that
## isn't a room piece, or has no valid place, is dropped with a note.
func test_bad_saved_room_pieces_are_dropped() -> void:
	var panel := {"id": "p1", "type": "wall_panel", "params": {}, "placement": {"kind": "surface", "surface": "back", "u": 9.0, "v": 3.0}}
	var nowhere := {"id": "p2", "type": "bass_trap", "params": {}, "placement": {"kind": "surface", "surface": "back", "u": 1.0, "v": 1.0}}
	var drum := {"id": "d1", "type": "snare_drum", "params": {}, "placement": {"kind": "floor", "x": 0.0, "z": 0.0, "rot_y": 0.0}}
	var r := KitFile.parse(JSON.stringify({"format": "drumkit", "version": 4, "environment": {"mode": "floor", "room": {"saved": {
		"stage": {"length": 20.0, "pieces": [panel, nowhere, drum, "junk"]}}}}}))
	var pieces: Array = r["doc"]["environment"]["room"]["saved"]["stage"].get("pieces", [])
	assert_eq(pieces.map(func(it: Dictionary) -> String: return it["id"]), ["p1"], "only the panel with a place is kept")
	assert_eq(r["doc"]["items"], [], "nothing from the saved room lands in the kit")
	assert_true("Removed 2 room pieces that had no valid place." in r["notes"], str(r["notes"]))


# --- version 5: three settings, each with its own stage ----------------------

## A stand-in for a stage piece until the stage pieces exist: a floor piece in
## the "stage" category.
class FxStageBox:
	extends PartType

	func _init() -> void:
		id = "fx_stage_box"
		name = "Fixture stage box"
		category = "stage"
		mounts_on = PackedStringArray(["floor"])

	func sockets(_p: Dictionary) -> Array[Socket]:
		return [Socket.at("top", Socket.CYMBAL_POST, "Box top", Vector3(0, 0.05, 0), Vector3.UP)]

	func build(_p: Dictionary) -> Node3D:
		return FixtureTypes.box()


## Takes the fixture out of the registry again, so that only the test that
## adds it ever sees it.
func _drop_box() -> void:
	PartRegistry._types.erase("fx_stage_box")


func _box(id: String, x: float, built := "") -> Dictionary:
	var it := {"id": id, "type": "fx_stage_box", "params": {}, "placement": KitDoc.floor_placement(x, 0.0), "locked": false}
	if built != "":
		it["built"] = built
	return it


func _v4(units: String, mode: String, stage: Dictionary) -> Dictionary:
	var env := {"mode": mode, "stage": stage, "riser": {"enabled": true, "width": 2.4, "depth": 2.4, "height": 0.4, "x": 0.0, "z": 0.0}}
	return KitFile.parse(JSON.stringify({"format": "drumkit", "version": 4, "units": units, "environment": env}))


func test_v4_file_opens_as_v5_rounding_sizes_up() -> void:
	var r := _v4("cm", "stage", {"width": 7.5, "depth": 5.5, "height": 0.6})
	assert_eq(r["notes"], PackedStringArray())
	assert_eq(r["doc"]["version"], 5)
	var env: Dictionary = r["doc"]["environment"]
	assert_eq(env["deck_set"], "metric")
	assert_eq([env["stage"]["width"], env["stage"]["depth"], env["stage"]["height"]], [8.0, 6.0, 0.6])
	assert_eq([env["riser"]["width"], env["riser"]["depth"]], [3.0, 3.0])
	assert_eq(env["stage"]["build"], "auto")
	assert_eq(env["stage"]["top"], "black")
	env = _v4("in", "stage", {"width": 7.5, "depth": 5.5, "height": 0.6})["doc"]["environment"]
	assert_eq(env["deck_set"], "imperial")
	assert_near(env["stage"]["width"], 8.5344, 1e-6, "28 ft")
	assert_near(env["stage"]["depth"], 6.096, 1e-6, "20 ft")
	assert_near(env["riser"]["width"], 2.4384, 1e-6, "8 ft")
	assert_near(env["riser"]["depth"], 2.4384, 1e-6)
	env = _v4("in", "stage", {"width": 7.3152, "depth": 20.0, "height": 0.6})["doc"]["environment"]
	assert_near(env["stage"]["width"], 7.3152, 1e-6, "a size on the grid stays")
	assert_near(env["stage"]["depth"], 14.6304, 1e-6, "rounding stays within the limits: 48 ft")
	env = _v4("cm", "stage", {"width": 1.0, "depth": 2.0, "height": 0.6})["doc"]["environment"]
	assert_eq(env["stage"]["width"], 2.0, "and up to the least")


func test_v4_floor_kit_keeps_its_stage_for_the_stage_setting() -> void:
	var r := _v4("cm", "floor", {"width": 10.0, "depth": 6.0, "height": 0.8})
	assert_eq(r["notes"], PackedStringArray())
	var env: Dictionary = r["doc"]["environment"]
	var saved: Dictionary = env["room"]["saved"]
	assert_eq(saved.keys(), ["stage"])
	assert_eq(saved["stage"]["stage"]["width"], 10.0)
	assert_eq(saved["stage"]["stage"], env["stage"])
	var s := KitStore.new(r["doc"])
	s.set_setting("environment.mode", "stage")
	assert_eq(s.doc["environment"]["stage"]["width"], 10.0, "the Stage setting opens with it")
	assert_eq(s.doc["environment"]["stage"]["height"], 0.8)
	assert_eq(s.doc["environment"]["room"]["length"], RoomRules.HALL["length"], "in the hall a first visit gives")
	var stage_kit := _v4("cm", "stage", {"width": 10.0, "depth": 6.0, "height": 0.8})
	assert_eq(stage_kit["doc"]["environment"]["room"]["saved"], {}, "a stage kit has its stage in use")


func test_v5_round_trip() -> void:
	PartRegistry.register(FxStageBox.new())
	var d := KitDoc.new_doc("Five")
	var env: Dictionary = d["environment"]
	env["mode"] = "stage"
	env["room"].merge(RoomRules.defaults("stage"), true)
	env["deck_set"] = "metric"
	env["stage"] = {"width": 10.0, "depth": 7.0, "height": 1.1, "build": "decks", "top": "carpet", "stairs": false,
		"ramp": true, "wings": true, "canopy": true, "skirt": false, "kept": [_box("k1", 1.0), _box("k2", 2.0)]}
	env["outdoor"] = {"time": "day", "crowd": 80.0}
	env["riser"].merge({"enabled": true, "width": 2.0, "depth": 2.0}, true)
	var outdoor_stage := StageRules.defaults("outdoor", "metric")
	outdoor_stage.merge({"height": 1.4, "top": "black", "canopy": true, "kept": [_box("k3", 3.0)]}, true)
	var outdoor_room := RoomRules.defaults("outdoor")
	outdoor_room.merge({"stage": outdoor_stage, "pieces": [_box("o1", 4.0, "canopy"), _box("o2", 5.0)]})
	env["room"]["saved"] = {"floor": RoomRules.defaults("floor"), "outdoor": outdoor_room}
	var riser_deck := {"id": "d1", "type": "stage_deck", "params": {}, "placement": KitDoc.floor_placement(5.0, 0.0), "locked": false, "built": "riser"}
	d["items"] = [_box("b1", 0.0, "stage"), _box("b2", 6.0, "riser"), riser_deck, _box("b3", 7.0)]
	# As the app keeps it: Deck by deck lays the riser out from its settings,
	# its first deck taking the id of the deck that was the riser's (a riser
	# piece's id goes to a piece of its own type: b2's to none), and the
	# surface follows the decks.
	StageRules.relay(d)
	StageRules.sync(d)
	assert_eq(d["items"].map(func(it: Dictionary) -> String: return it.get("built", "")), ["stage", "riser", "riser", "riser", ""])
	assert_eq(d["items"].map(func(it: Dictionary) -> String: return it["type"]), ["fx_stage_box", "stage_deck", "stage_deck", "stage_deck", "fx_stage_box"])
	assert_eq(d["items"][1]["id"], "d1")
	assert_eq(KitDoc.index_of(d, "b2"), -1, "a riser box isn't laid out again")
	var r := KitFile.parse(KitFile.serialize(d))
	assert_eq(r["notes"], PackedStringArray())
	assert_eq(r["doc"], d)
	_drop_box()


## A hand-edited file: "built" stays only on a stage piece, with a value it can
## take, and the layouts put aside are cleaned as the kit's own pieces are.
func test_v5_marks_and_kept_layouts_are_cleaned() -> void:
	PartRegistry.register(FxStageBox.new())
	var d := KitDoc.new_doc("Edited")
	d["environment"]["mode"] = "stage"
	d["environment"]["room"].merge(RoomRules.defaults("stage"), true)
	# Deck by deck with the riser on: relay, at the end of parse, lays out the
	# riser's decks alone, the first taking the id of the deck marked "riser".
	d["environment"]["stage"]["build"] = "decks"
	d["environment"]["riser"]["enabled"] = true
	var post := {"id": "post", "type": "fx_post", "params": {"height": 100.0}, "placement": KitDoc.floor_placement(0, 0), "locked": false, "built": "stage"}
	var deck := {"id": "b2", "type": "stage_deck", "params": {}, "placement": KitDoc.floor_placement(2.0, 0.0), "locked": false, "built": "riser"}
	d["items"] = [post, _box("b1", 1.0, "lights"), deck]
	d["environment"]["stage"]["kept"] = [_box("b2", 3.0), "junk", {"id": "h", "type": "laser_harp", "params": {}, "placement": KitDoc.floor_placement(0, 0)},
		{"id": "lost", "type": "fx_disc", "params": {}, "placement": KitDoc.mount_placement("ghost", "top")}]
	var r := KitFile.parse(KitFile.serialize(d))
	var items: Array = r["doc"]["items"]
	assert_false(items[0].has("built"), "a kit piece is never built for you")
	assert_false(items[1].has("built"), "nor marked with what isn't a build")
	assert_eq([items[2]["id"], items[2].get("built")], ["b2", "riser"], "a riser piece keeps its mark")
	var kept: Array = r["doc"]["environment"]["stage"]["kept"]
	assert_eq(kept.size(), 1, "only the stage box is kept")
	assert_true(kept[0]["id"] != "b2", "with an id of its own")
	assert_eq(kept[0]["placement"], KitDoc.floor_placement(3.0, 0.0))
	assert_eq(Array(r["notes"]), ["Skipped 1 unknown part: 'laser_harp'.", "Removed 1 piece whose mount was missing."])
	_drop_box()


## A kit left on the Floor keeps the Stage setting's put-aside layout whole:
## the Floor has none of its own, so nothing in the file collides with it.
func test_a_floor_kit_keeps_the_stage_layout_whole() -> void:
	PartRegistry.register(FxStageBox.new())
	var s := KitStore.new()
	s.set_setting("environment.deck_set", "metric")
	s.set_setting("environment.mode", "stage")
	var box := _box("k1", 1.0)
	var disc := {"id": "k2", "type": "fx_disc", "params": {}, "placement": KitDoc.mount_placement("k1", "top"), "locked": false}
	s.doc["environment"]["stage"]["kept"] = [box, disc]
	s.set_setting("environment.mode", "floor")
	assert_eq(s.doc["environment"]["stage"]["kept"], [], "the Floor keeps no layout of its own")
	var r := KitFile.parse(KitFile.serialize(s.doc))
	assert_eq(r["notes"], PackedStringArray())
	assert_eq(r["doc"], s.doc)
	var back := KitStore.new(r["doc"])
	back.set_setting("environment.mode", "stage")
	assert_eq(back.doc["environment"]["stage"]["kept"], [box, disc], "both pieces, their ids and the mount")
	_drop_box()


## A Floor file's own stage.kept, written by hand, opens empty, and the Stage
## setting's layout keeps its ids.
func test_a_floor_file_opens_with_no_stage_layout_of_its_own() -> void:
	PartRegistry.register(FxStageBox.new())
	var d := KitDoc.new_doc("Floor")
	d["environment"]["stage"]["kept"] = [_box("k1", 1.0)]
	var stage := StageRules.defaults("stage", "imperial")
	stage["kept"] = [_box("k1", 2.0)]
	var hall := RoomRules.defaults("stage")
	hall["stage"] = stage
	d["environment"]["room"]["saved"] = {"stage": hall}
	var r := KitFile.parse(KitFile.serialize(d))
	assert_eq(r["notes"], PackedStringArray())
	assert_eq(r["doc"]["environment"]["stage"]["kept"], [])
	assert_eq(r["doc"]["environment"]["room"]["saved"]["stage"]["stage"]["kept"], [_box("k1", 2.0)])
	_drop_box()
