extends TestCase


func _sample_doc() -> Dictionary:
	var d := FixtureTypes.chain_doc()
	d["name"] = "Sample"
	d["units"] = "cm"
	d["environment"]["mode"] = "stage"
	d["environment"]["riser"]["enabled"] = true
	d["drummer"]["height_cm"] = 182.5
	d["items"][0]["placement"] = KitDoc.floor_placement(0.123456789, -0.1, 33.3)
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
	assert_eq(KitFile.parse("{\"format\":\"drumkit\",\"version\":99,\"items\":[]}")["error"], "This kit was made by a newer version of the app.")


func test_missing_sections_are_filled() -> void:
	var r := KitFile.parse("{\"format\":\"drumkit\",\"version\":1}")
	assert_eq(r["doc"], KitDoc.new_doc("Untitled kit"))


func test_bad_settings_are_repaired() -> void:
	var r := KitFile.parse(JSON.stringify({"format": "drumkit", "version": 1, "units": "furlongs", "environment": {"mode": "moon", "stage": {"height": 9}}, "drummer": {"height_cm": "tall"}}))
	assert_eq(r["doc"]["units"], "in")
	assert_eq(r["doc"]["environment"]["mode"], "floor")
	assert_eq(r["doc"]["environment"]["stage"]["height"], 1.5)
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
