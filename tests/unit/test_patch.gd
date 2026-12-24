extends TestCase
## Plugging mics and DI boxes into stage boxes and consoles (Patch).


func before_each() -> void:
	Detail.set_level("normal")


func _store() -> KitStore:
	return KitStore.new(KitDoc.new_doc())


func _floor(s: KitStore, type: String, x: float, z: float, params: Dictionary = {}) -> String:
	var id := s.add_item(type, KitDoc.floor_placement(x, z), params)
	assert_true(id != "", "added " + type)
	return id


## A boom stand at (x, z) with an instrument mic on it, added as one batch.
## Returns the mic's id.
func _mic(s: KitStore, x: float, z: float, params: Dictionary = {}) -> String:
	var ids := s.add_items([
		{"ref": "s", "type": "boom_mic_stand", "placement": KitDoc.floor_placement(x, z)},
		{"ref": "m", "type": "instrument_mic", "params": params,
			"placement": {"kind": "mount", "parent_ref": "s", "socket": "clip"}},
	])
	assert_eq(ids.size(), 2, "added a mic on its stand")
	return ids[1] if ids.size() == 2 else ""


func _plug(s: KitStore, id: String) -> Array:
	var p: Dictionary = KitDoc.find_item(s.doc, id)["params"]
	return [p["plug"], int(p["input"])]


func _source(s: KitStore, id: String) -> Dictionary:
	for src in Patch.sources(s.doc):
		if src["id"] == id:
			return src
	return {}


func _messages(s: KitStore) -> Array:
	return Patch.warnings(s.doc).map(func(w: Dictionary) -> String: return w["message"])


func test_a_new_mic_plugs_into_the_nearest_stage_box() -> void:
	var s := _store()
	_floor(s, "stage_box", -2.0, 0.0)
	var near := _floor(s, "stage_box", 3.0, 0.0)
	_floor(s, "mixing_console", 2.5, 2.5)  # a stage box comes first, however near the console
	var first := _mic(s, 2.5, 1.0)
	assert_eq(_plug(s, first), [near, 1])
	var second := _mic(s, 2.5, -1.0)
	assert_eq(_plug(s, second), [near, 2])


func test_a_batch_takes_successive_inputs_and_sees_its_own_box() -> void:
	var s := _store()
	var ids := s.add_items([
		{"ref": "a", "type": "di_box", "placement": KitDoc.floor_placement(0.0, 0.0), "params": {"style": "stereo"}},
		{"ref": "b", "type": "di_box", "placement": KitDoc.floor_placement(0.5, 0.0)},
		{"ref": "x", "type": "stage_box", "placement": KitDoc.floor_placement(2.0, 0.0)},
	])
	assert_eq(ids.size(), 3)
	if ids.size() == 3:
		assert_eq(_plug(s, ids[0]), [ids[2], 1])
		assert_eq(_plug(s, ids[1]), [ids[2], 3], "after the stereo pair")


func test_an_input_the_batch_gives_later_is_not_taken() -> void:
	var s := _store()
	var box := _floor(s, "stage_box", 2.0, 0.0)
	var ids := s.add_items([
		{"ref": "a", "type": "di_box", "placement": KitDoc.floor_placement(0.0, 0.0)},
		{"ref": "b", "type": "di_box", "placement": KitDoc.floor_placement(0.5, 0.0), "params": {"plug": box, "input": 1}},
	])
	assert_eq(ids.size(), 2)
	if ids.size() == 2:
		assert_eq(_plug(s, ids[0]), [box, 2])


func test_an_explicit_empty_plug_is_left_alone() -> void:
	var s := _store()
	_floor(s, "stage_box", 2.0, 0.0)
	var mic := _mic(s, 0.0, 0.0, {"plug": ""})
	assert_eq(_plug(s, mic), ["", 1])


func test_try_add_plugs_the_copy_only() -> void:
	var s := _store()
	var box := _floor(s, "stage_box", 2.0, 0.0)
	var before := s.doc.duplicate(true)
	var r := s.try_add([{"ref": "a", "type": "di_box", "placement": KitDoc.floor_placement(0.0, 0.0)}])
	assert_eq(r["reason"], "")
	assert_eq(KitDoc.find_item(r["work"], r["ids"][0])["params"]["plug"], box)
	assert_eq(s.doc, before)


func test_without_a_stage_box_it_plugs_into_the_console() -> void:
	var s := _store()
	_floor(s, "mixing_console", -3.0, 0.0)
	var near := _floor(s, "mixing_console", 2.0, 0.0)
	var mic := _mic(s, 0.5, 0.0)
	assert_eq(_plug(s, mic), [near, 1])


func test_with_nothing_to_plug_into_it_stays_unplugged() -> void:
	var s := _store()
	var mic := _mic(s, 0.0, 0.0)
	assert_eq(_plug(s, mic), ["", 1])
	assert_eq(_source(s, mic), {"id": mic, "to": "", "input": 1, "width": 1})
	assert_eq(_messages(s), [])


func test_a_full_box_is_passed_over() -> void:
	var s := _store()
	var near := _floor(s, "stage_box", 2.0, 0.0, {"inputs": "8"})
	for i in 8:
		_floor(s, "di_box", -1.0 - 0.3 * i, 1.0, {"plug": near, "input": i + 1})
	assert_eq(Patch.free_input(s.doc, near), 0)
	var unplugged := _floor(s, "di_box", 0.0, 0.0)
	assert_eq(_plug(s, unplugged), ["", 1], "the only box is full")
	var far := _floor(s, "stage_box", -5.0, 0.0)
	var next := _floor(s, "di_box", 0.5, 0.0)
	assert_eq(_plug(s, next), [far, 1])


func test_a_full_stage_box_falls_back_to_the_console() -> void:
	var s := _store()
	var box := _floor(s, "stage_box", 2.0, 0.0, {"inputs": "8"})
	for i in 7:
		_floor(s, "di_box", -1.0 - 0.3 * i, 1.0, {"plug": box, "input": i + 1})
	_floor(s, "mixing_console", -4.0, -2.0)
	var near := _floor(s, "mixing_console", 0.0, -2.0, {"channels": "6"})
	var stereo := _floor(s, "di_box", 0.0, 0.0, {"style": "stereo"})
	assert_eq(_plug(s, stereo), [near, 1], "one input left is not room for a stereo pair")
	var mono := _floor(s, "di_box", 0.5, 0.0)
	assert_eq(_plug(s, mono), [box, 8])
	var next := _floor(s, "di_box", 1.0, 0.0)
	assert_eq(_plug(s, next), [near, 3])


func _new_of_type(s: KitStore, type: String, known: Array) -> String:
	for it in s.doc["items"]:
		if it["type"] == type and not known.has(it["id"]):
			return it["id"]
	return ""


func test_a_duplicated_mic_takes_the_next_free_input() -> void:
	var s := _store()
	var box := _floor(s, "stage_box", 3.0, 0.0)
	_floor(s, "di_box", -1.0, 0.0)
	_floor(s, "di_box", -1.5, 0.0)
	var mic := _mic(s, 0.0, 0.0)
	assert_eq(_plug(s, mic), [box, 3])
	assert_eq(s.duplicate_items(PackedStringArray([mic])).size(), 1)
	var copy := _new_of_type(s, "instrument_mic", [mic])
	assert_true(copy != "", "a copy of the mic")
	if copy != "":
		assert_eq(_plug(s, copy), [box, 4])
	assert_eq(_plug(s, mic), [box, 3])
	assert_eq(Patch.warnings(s.doc), [] as Array[Dictionary])


func test_copies_made_together_take_successive_inputs_of_their_own_width() -> void:
	var s := _store()
	var desk := _floor(s, "mixing_console", 0.0, 3.0, {"channels": "8"})
	var stereo := _floor(s, "di_box", 0.0, 0.0, {"style": "stereo"})
	var mono := _floor(s, "di_box", -1.5, 0.0)
	var copies := s.duplicate_items(PackedStringArray([stereo, mono]))
	assert_eq(copies.size(), 2)
	if copies.size() == 2:
		assert_eq(_plug(s, copies[0]), [desk, 4])
		assert_eq(_plug(s, copies[1]), [desk, 6])
	assert_eq(_messages(s), [])


func test_a_copy_with_no_free_input_is_unplugged() -> void:
	var s := _store()
	var box := _floor(s, "stage_box", 3.0, 0.0, {"inputs": "8"})
	_floor(s, "mixing_console", 0.0, 3.0)  # a copy keeps its target, it does not move on
	var ids: Array = []
	for i in 7:
		ids.append(_floor(s, "di_box", -1.0 - 0.3 * i, 1.5))
	var stereo_in := _floor(s, "di_box", 1.0, 0.0, {"plug": "", "style": "stereo"})
	s.update_params(stereo_in, {"plug": box, "input": 7})
	var copies := s.duplicate_items(PackedStringArray([ids[0]]))
	assert_eq(copies.size(), 1)
	if copies.size() == 1:
		assert_eq(_plug(s, copies[0])[0], "")
	var loose := _floor(s, "di_box", 0.0, -1.5, {"plug": ""})
	var loose_copies := s.duplicate_items(PackedStringArray([loose]))
	assert_eq(loose_copies.size(), 1)
	if loose_copies.size() == 1:
		assert_eq(_plug(s, loose_copies[0])[0], "", "an unplugged piece's copy stays unplugged")


func test_free_input_needs_room_for_the_whole_width() -> void:
	var s := _store()
	var box := _floor(s, "stage_box", 2.0, 0.0, {"inputs": "8"})
	_floor(s, "di_box", 0.0, 0.0, {"plug": box, "input": 2})
	assert_eq(Patch.free_input(s.doc, box), 1)
	assert_eq(Patch.free_input(s.doc, box, 2), 3)
	assert_eq(Patch.free_input(s.doc, box, 8), 0)


func test_size_of() -> void:
	var s := _store()
	var box := _floor(s, "stage_box", 2.0, 0.0, {"inputs": "32"})
	var desk := _floor(s, "mixing_console", -2.0, 0.0, {"channels": "12"})
	var di := _floor(s, "di_box", 0.0, 0.0)
	assert_eq([Patch.size_of(s.doc, box), Patch.size_of(s.doc, desk), Patch.size_of(s.doc, di), Patch.size_of(s.doc, "none")],
		[32, 12, 0, 0])


func test_console_inputs_count_through_stage_boxes_and_stereo_dis() -> void:
	var s := _store()
	var desk := _floor(s, "mixing_console", 0.0, 3.0)
	var box := _floor(s, "stage_box", 3.0, 0.0, {"console": desk})
	for i in 5:
		_floor(s, "di_box", -1.0 - 0.3 * i, 0.0, {"plug": box, "input": i + 1})
	_floor(s, "di_box", 0.0, 0.0, {"plug": desk, "input": 1})
	var stereo := _floor(s, "di_box", 0.5, 0.0, {"style": "stereo", "plug": box, "input": 6})
	assert_eq(_source(s, stereo), {"id": stereo, "to": box, "input": 6, "width": 2})
	assert_eq(Patch.console_inputs(s.doc, desk), 8)


func test_channel_warning() -> void:
	var s := _store()
	var desk := _floor(s, "mixing_console", 0.0, 3.0, {"channels": "6"})
	var ids: Array = [desk]
	var box := _floor(s, "stage_box", 3.0, 0.0, {"console": desk})
	for i in 8:
		ids.append(_floor(s, "di_box", -1.0 - 0.3 * i, 0.0, {"plug": box, "input": i + 1}))
	var w := Patch.warnings(s.doc)
	assert_eq(w.size(), 1)
	if w.size() == 1:
		assert_eq(w[0]["kind"], "channels")
		assert_eq(w[0]["message"], "8 inputs, but the console has 6 channels.")
		var named := Array(w[0]["ids"])
		named.sort()
		ids.sort()
		assert_eq(named, ids)


func test_busy_and_missing_input_warnings() -> void:
	var s := _store()
	var box := _floor(s, "stage_box", 3.0, 0.0)
	var desk := _floor(s, "mixing_console", 0.0, 3.0, {"channels": "6"})
	var a := _floor(s, "di_box", 0.0, 0.0, {"plug": box, "input": 5})
	var b := _floor(s, "di_box", 0.5, 0.0, {"plug": box, "input": 5})
	var high := _floor(s, "di_box", 1.0, 0.0, {"plug": box, "input": 20})
	var past := _floor(s, "di_box", 1.5, 0.0, {"plug": desk, "input": 7})
	var w := Patch.warnings(s.doc)
	assert_eq(w.map(func(x: Dictionary) -> Array: return [x["kind"], x["message"], Array(x["ids"])]), [
		["busy_input", "Two cables in input 5 of the stage box.", [a, b, box]],
		["missing_input", "Input 20 isn't on the 16-input stage box.", [high, box]],
		["missing_input", "Input 7 isn't on the 6-channel console.", [past, desk]],
	])


func test_stereo_pairs_overlap_and_run_off_the_end() -> void:
	var s := _store()
	var desk := _floor(s, "mixing_console", 0.0, 3.0, {"channels": "8"})
	_floor(s, "di_box", 0.0, 0.0, {"style": "stereo", "plug": desk, "input": 1})
	_floor(s, "di_box", 0.5, 0.0, {"plug": desk, "input": 2})
	_floor(s, "di_box", 1.0, 0.0, {"style": "stereo", "plug": desk, "input": 8})
	assert_eq(_messages(s), [
		"Two cables in input 2 of the console.",
		"Input 9 isn't on the 8-channel console.",
	])


func test_removing_the_stage_box_unplugs_its_mics() -> void:
	var s := _store()
	var box := _floor(s, "stage_box", 3.0, 0.0)
	var a := _mic(s, 0.0, 0.0)
	var b := _mic(s, 0.0, 1.5, {"plug": box, "input": 1})
	assert_eq(Patch.warnings(s.doc).size(), 1, "both in input 1")
	s.remove(PackedStringArray([box]))
	assert_eq(_source(s, a)["to"], "")
	assert_eq(_source(s, b)["to"], "")
	assert_eq(Patch.warnings(s.doc), [] as Array[Dictionary])
	assert_eq(Cables.links(s.doc, KitWorld.compute(s.doc)["xforms"]), [] as Array[Dictionary])


func test_target_labels() -> void:
	var s := _store()
	var box := _floor(s, "stage_box", 3.0, 0.0)
	var desk := _floor(s, "mixing_console", 0.0, 3.0)
	assert_eq(Patch.target_label(s.doc, box), "Stage box")
	assert_eq(Patch.target_label(s.doc, desk), "Console")
	var box2 := _floor(s, "stage_box", -3.0, 0.0)
	var desk2 := _floor(s, "mixing_console", 0.0, -3.0)
	assert_eq([Patch.target_label(s.doc, box), Patch.target_label(s.doc, box2)], ["Stage box 1", "Stage box 2"])
	assert_eq([Patch.target_label(s.doc, desk), Patch.target_label(s.doc, desk2)], ["Console 1", "Console 2"])


func test_kit_warnings_include_the_patch_ones() -> void:
	var s := _store()
	var desk := _floor(s, "mixing_console", 0.0, 3.0, {"channels": "6"})
	_floor(s, "di_box", 0.0, 0.0, {"plug": desk, "input": 7})
	var kinds := KitWarnings.compute(s.doc, KitWorld.compute(s.doc)).map(func(w: Dictionary) -> String: return w["kind"])
	assert_has(kinds, "missing_input")


func test_plugs_draw_no_part_cable_but_a_di_source_does() -> void:
	var s := _store()
	var desk := _floor(s, "mixing_console", 0.0, 3.0)
	var box := _floor(s, "stage_box", 3.0, 0.0, {"console": desk})
	var module := _floor(s, "drum_module", -1.0, 0.0)
	var di := _floor(s, "di_box", 0.0, 0.0, {"source": module, "plug": box})
	var links := Cables.links(s.doc, KitWorld.compute(s.doc)["xforms"])
	assert_eq(links.map(func(l: Dictionary) -> Array: return [l["from"], l["to"]]), [[di, module]])


func _choices(panel: PropertiesPanel, key: String) -> Array:
	var f: ParamField = panel.fields["param:" + key]
	var out := []
	for i in f.option.item_count:
		out.append(f.option.get_item_text(i))
	return out


func _shown(panel: PropertiesPanel, key: String) -> String:
	var option: OptionButton = (panel.fields["param:" + key] as ParamField).option
	return option.get_item_text(option.selected) if option.selected >= 0 else ""


func test_the_panel_names_plug_targets() -> void:
	var s := _store()
	var desk := _floor(s, "mixing_console", 0.0, 3.0)
	var box := _floor(s, "stage_box", 3.0, 0.0, {"console": desk})
	_floor(s, "stage_box", -4.0, 0.0)
	var di := _floor(s, "di_box", 0.0, 0.0)
	var panel := PropertiesPanel.new()
	Engine.get_main_loop().root.add_child(panel)
	panel.bind(s)
	panel.show_selection(PackedStringArray([di]))
	assert_eq(_choices(panel, "plug"), ["Not plugged in", "Console", "Stage box 1", "Stage box 2"])
	assert_eq(_shown(panel, "plug"), "Stage box 1")
	assert_eq(_choices(panel, "source"), ["None"], "other settings keep None")
	panel.show_selection(PackedStringArray([box]))
	assert_eq(_choices(panel, "console"), ["Not plugged in", "Console"])
	panel.show_selection(PackedStringArray([di]))
	s.remove(PackedStringArray([box]))
	panel.refresh()
	assert_eq(_shown(panel, "plug"), "Not plugged in", "its box was removed")
	panel.free()
