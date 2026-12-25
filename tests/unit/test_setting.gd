extends TestCase
## The three settings, Floor, Stage and Outdoor, and what each keeps of its own.


## A stand-in for a stage piece until the stage pieces exist: a floor piece in
## the "stage" category with a post on top for something to mount on.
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


func _env(mode: String, walls: bool) -> Dictionary:
	var env: Dictionary = KitDoc.new_doc()["environment"]
	env["mode"] = mode
	env["room"]["enabled"] = walls
	return env


func _stage(s: KitStore) -> Dictionary:
	return s.doc["environment"]["stage"]


func _metric() -> KitStore:
	var s := KitStore.new()
	s.set_setting("environment.deck_set", "metric")
	return s


func _room_pieces(s: KitStore) -> Array:
	return s.doc["items"].filter(func(it: Dictionary) -> bool: return RoomPieces.is_room_piece(it))


func _ids(s: KitStore) -> Array:
	return s.doc["items"].map(func(it: Dictionary) -> String: return it["id"])


## The items Built for you did not lay out.
func _unbuilt(items: Array) -> Array:
	return items.filter(func(it: Dictionary) -> bool: return not it.has("built"))


func _built_ids(s: KitStore) -> Array:
	return s.doc["items"].filter(func(it: Dictionary) -> bool: return it.has("built")).map(func(it: Dictionary) -> String: return it["id"])


func test_new_kit_has_a_deck_set_and_an_outdoor_dict() -> void:
	var env: Dictionary = KitDoc.new_doc()["environment"]
	assert_eq(env["deck_set"], "imperial")
	assert_eq(env["stage"], StageRules.defaults("stage", "imperial"))
	# To the micrometre: a single-precision number would be 0.1 µm off.
	assert_near(env["stage"]["width"], 7.3152, 1e-9)
	assert_near(env["stage"]["depth"], 6.096, 1e-9)
	assert_eq(env["stage"]["top"], "black")
	assert_true(env["stage"]["skirt"])
	assert_eq(env["outdoor"], {"time": "night", "crowd": 30.0})
	assert_near(env["riser"]["width"], 2.4384, 1e-9)
	assert_near(env["riser"]["depth"], 2.4384, 1e-9)


func test_stage_defaults() -> void:
	var d := StageRules.defaults("stage", "metric")
	assert_eq(d, {"width": 8.0, "depth": 6.0, "height": 0.6, "build": "auto", "top": "black", "stairs": true,
		"ramp": false, "wings": false, "canopy": false, "skirt": true, "kept": []})
	d["kept"].append("x")
	assert_eq(StageRules.defaults("stage", "metric")["kept"], [], "a copy each time")


func test_outdoor_defaults() -> void:
	var d := StageRules.defaults("outdoor", "metric")
	assert_eq([d["width"], d["depth"], d["height"], d["top"], d["skirt"]], [8.0, 6.0, 0.6, "phenolic", false])
	var ft := StageRules.defaults("outdoor", "imperial")
	assert_near(ft["width"], 7.3152, 1e-9)
	assert_near(ft["depth"], 6.096, 1e-9)


func test_a_stage_dict_is_cleaned() -> void:
	var raw := {"width": 50, "depth": "deep", "height": 1.2, "build": "decks", "top": "gold", "stairs": false,
		"ramp": 1, "canopy": true, "skirt": true, "colour": "red", "kept": "junk"}
	var want := StageRules.defaults("outdoor", "metric")
	want.merge({"width": 20.0, "height": 1.2, "build": "decks", "stairs": false, "canopy": true, "skirt": true}, true)
	assert_eq(StageRules.clean(raw, "outdoor", "metric"), want, "clamped, with the setting's own defaults where a value is bad")
	for bad in [5, "x", [], null]:
		assert_eq(StageRules.clean(bad, "stage", "imperial"), StageRules.defaults("stage", "imperial"), str(bad))


func test_setting_helpers() -> void:
	assert_eq(Setting.MODES, ["floor", "stage", "outdoor"])
	assert_false(Setting.has_stage(_env("floor", true)))
	assert_true(Setting.has_stage(_env("stage", false)))
	assert_true(Setting.has_stage(_env("outdoor", false)))
	assert_false(Setting.is_outdoor(_env("stage", true)))
	assert_true(Setting.is_outdoor(_env("outdoor", false)))
	assert_false(Setting.walls(_env("outdoor", true)), "no walls outdoors, even with room.enabled")
	assert_true(Setting.walls(_env("stage", true)))
	assert_false(Setting.walls(_env("stage", false)))
	assert_true(Setting.walls(_env("floor", true)))
	assert_true(Setting.sound(_env("outdoor", false)), "outdoors the sound is always worked out")
	assert_true(Setting.sound(_env("stage", true)))
	assert_false(Setting.sound(_env("stage", false)))
	assert_false(Setting.sound(_env("floor", false)))
	assert_false(Setting.is_stage_type("snare_drum"))
	assert_false(Setting.is_stage_type("no_such_type"))


func test_outdoor_is_a_setting() -> void:
	assert_eq(KitStore.coerce_setting("environment.mode", "outdoor"), "outdoor")
	assert_eq(RoomRules.defaults("outdoor"), RoomRules.HALL, "a valid room, unused outdoors")
	assert_eq(KitStore.coerce_setting("environment.deck_set", "metric"), "metric")
	assert_eq(KitStore.coerce_setting("environment.deck_set", "cubits"), null)
	assert_eq(KitStore.coerce_setting("environment.stage.build", "decks"), "decks")
	assert_eq(KitStore.coerce_setting("environment.stage.top", "carpet"), "carpet")
	assert_eq(KitStore.coerce_setting("environment.stage.top", "gold"), null)
	for k in ["stairs", "ramp", "wings", "canopy", "skirt"]:
		assert_eq(KitStore.coerce_setting("environment.stage." + k, true), true, k)
		assert_eq(KitStore.coerce_setting("environment.stage." + k, 1), null, k)
	assert_eq(KitStore.coerce_setting("environment.outdoor.time", "day"), "day")
	assert_eq(KitStore.coerce_setting("environment.outdoor.time", "dusk"), null)
	assert_eq(KitStore.coerce_setting("environment.outdoor.crowd", 1), 5.0)
	assert_eq(KitStore.coerce_setting("environment.outdoor.crowd", 500), 150.0)


func test_each_stage_setting_keeps_its_own_stage() -> void:
	var s := _metric()
	s.set_setting("environment.mode", "stage")
	s.set_setting("environment.stage.height", 1.0)
	s.set_setting("environment.stage.ramp", true)
	s.set_setting("environment.mode", "outdoor")
	assert_eq(_stage(s)["height"], 0.6, "the first visit outdoors gives its own stage")
	assert_false(_stage(s)["ramp"])
	assert_eq(_stage(s)["top"], "phenolic")
	assert_false(_stage(s)["skirt"])
	assert_eq(s.doc["environment"]["room"]["width"], RoomRules.HALL["width"])
	s.set_setting("environment.stage.height", 1.2)
	s.set_setting("environment.mode", "floor")
	s.set_setting("environment.mode", "stage")
	assert_eq(_stage(s)["height"], 1.0, "the indoor stage is back")
	assert_true(_stage(s)["ramp"])
	assert_eq(_stage(s)["top"], "black")
	s.set_setting("environment.mode", "outdoor")
	assert_eq(_stage(s)["height"], 1.2, "and so is the outdoor one")
	assert_eq(s.doc["environment"]["room"]["saved"].keys().size(), 2, "the two settings not in use")


func test_one_undo_takes_back_a_switch_to_outdoor() -> void:
	var s := _metric()
	s.set_setting("environment.mode", "stage")
	s.set_setting("environment.stage.height", 1.0)
	var before: Dictionary = s.doc.duplicate(true)
	s.set_setting("environment.mode", "outdoor")
	assert_true(s.undo())
	assert_eq(s.doc, before)


func test_the_kit_comes_with_you() -> void:
	var s := _metric()
	s.set_setting("environment.mode", "stage")
	var ids := s.add_items([
		{"ref": "s", "type": "snare_stand", "params": {}, "placement": KitDoc.floor_placement(0, 0)},
		{"type": "snare_drum", "params": {}, "placement": {"kind": "mount", "parent_ref": "s", "socket": "basket"}},
	])
	assert_eq(ids.size(), 2)
	var kit: Array = _unbuilt(s.doc["items"]).duplicate(true)
	assert_eq(kit.size(), 2, "the kit, beside the stage's 27 decks")
	var stage_decks := _built_ids(s)
	assert_eq(stage_decks.size(), 28, "27 decks and the stairs")
	s.set_setting("environment.mode", "outdoor")
	assert_eq(_unbuilt(s.doc["items"]), kit, "on Outdoor")
	var outdoor_decks := _built_ids(s)
	assert_eq(outdoor_decks.size(), 28, "with decks and stairs of its own")
	assert_false(outdoor_decks.any(func(id: String) -> bool: return stage_decks.has(id)), "not the indoor stage's")
	s.set_setting("environment.mode", "floor")
	assert_eq(s.doc["items"], kit, "and on the Floor, which has no decks")


func test_walls_never_show_outdoors() -> void:
	var s := _metric()
	s.set_setting("environment.mode", "stage")
	s.set_setting("environment.room.enabled", true)
	var id := s.add_item("wall_panel", KitDoc.surface_placement("back", 9.0, 3.0))
	assert_true(id != "")
	var panel: Dictionary = KitDoc.find_item(s.doc, id).duplicate(true)
	s.set_setting("environment.mode", "outdoor")
	assert_eq(_room_pieces(s), [], "no room piece outdoors")
	assert_eq(s.doc["environment"]["room"]["hidden_pieces"], [], "nor any put away: they stay with the hall")
	assert_false(RoomGeometry.enabled(s.doc["environment"]))
	assert_true(s.doc["environment"]["room"]["enabled"], "the Walls setting is kept for indoors")
	s.set_setting("environment.room.enabled", false)
	s.set_setting("environment.room.enabled", true)
	assert_eq(_room_pieces(s), [], "turning the walls on outdoors shows none")
	s.set_setting("environment.mode", "stage")
	assert_eq(_room_pieces(s), [panel], "the panel is back where it was")


func test_stage_pieces_and_what_is_on_them_go_with_their_setting() -> void:
	PartRegistry.register(FxStageBox.new())
	var s := _metric()
	# The kit's post first, so it comes before the stage's pieces in the items
	# (the kit stays first through a switch).
	var post := s.add_item("fx_post", KitDoc.floor_placement(0, 0))
	s.set_setting("environment.mode", "stage")
	var box := s.add_item("fx_stage_box", KitDoc.floor_placement(2, 1, 90))
	var disc := s.add_item("fx_disc", KitDoc.mount_placement(box, "top"))
	assert_false([post, box, disc].has(""), "all three added")
	assert_true(Setting.is_stage_type("fx_stage_box"))
	var decks := _built_ids(s)
	assert_eq(decks.size(), 28, "beside the stage's own decks and stairs")
	var own := {box: true, disc: true}
	for id in decks:
		own[id] = true
	assert_eq(Setting.setting_pieces(s.doc), own, "the stage piece and what is on it, and the decks")
	var on_stage: Array = s.doc["items"].duplicate(true)
	s.set_setting("environment.mode", "outdoor")
	assert_eq(_ids(s), [post] + _built_ids(s), "Outdoor has none of the indoor stage's pieces, only decks of its own")
	assert_false(_built_ids(s).any(func(id: String) -> bool: return decks.has(id)))
	var saved: Dictionary = s.doc["environment"]["room"]["saved"]["stage"]
	assert_eq(saved["pieces"].map(func(it: Dictionary) -> String: return it["id"]), decks + [box, disc], "kept in item order")
	var outdoor_box := s.add_item("fx_stage_box", KitDoc.floor_placement(-2, 1))
	assert_true(outdoor_box != "")
	var outdoors: Array = s.doc["items"].duplicate(true)
	s.set_setting("environment.mode", "floor")
	assert_eq(_ids(s), [post], "the Floor has no stage pieces")
	s.set_setting("environment.mode", "stage")
	assert_eq(s.doc["items"], on_stage, "the stage's pieces are back where they were")
	s.set_setting("environment.mode", "outdoor")
	assert_eq(s.doc["items"], outdoors, "and Outdoor's")
	_drop_box()
