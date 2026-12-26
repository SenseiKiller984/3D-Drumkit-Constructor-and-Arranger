extends TestCase
## Wall panels, ceiling panels and bass traps: room pieces that hang on the
## walls and the ceiling or stand in a corner, and that are put away while the
## walls are off.


## A fresh kit with the walls on: a practice room 4.5 x 3.5 x 2.6 m.
func _walled() -> KitStore:
	var s := KitStore.new()
	s.set_setting("environment.room.enabled", true)
	return s


func _env(s: KitStore) -> Dictionary:
	return s.doc["environment"]


func _room(s: KitStore) -> Dictionary:
	return s.doc["environment"]["room"]


func _root() -> Window:
	return (Engine.get_main_loop() as SceneTree).root


func _has_room_row(doc: Dictionary) -> bool:
	return PartsList.rows(doc).any(func(r: Dictionary) -> bool: return r["category"] == "Room")


func test_room_types_are_registered() -> void:
	assert_eq(PartRegistry.CATEGORY_ORDER[-1], "room")
	for id in ["wall_panel", "ceiling_panel", "bass_trap"]:
		var t := PartRegistry.get_type(id)
		assert_true(t != null, id + " registered")
		if t == null:
			continue
		assert_eq(t.category, "room", id)
		assert_false(t.is_floor(), id + " is not a floor piece")
		assert_false(t.in_footprint, id + " is out of the footprint")
		assert_true(t.sockets(t.defaults()).is_empty() and t.strike_points(t.defaults()).is_empty(), id + " has no sockets or strikes")
	var cat := CatalogPanel.new()
	_root().add_child(cat)
	cat.rebuild()
	for id in ["wall_panel", "ceiling_panel", "bass_trap"]:
		assert_true(cat.entry_for(id) != null, id + " in the catalog")
	cat.free()


func test_panel_sizes_labels_and_hidden_params() -> void:
	var t := PartRegistry.get_type("wall_panel")
	var p := t.defaults()
	assert_eq(p, {"size": "60x120", "turned": false, "thickness": "10", "color": "#3c4048"})
	assert_eq(PartRegistry.get_type("ceiling_panel").defaults(), p, "both panels share their params")
	assert_eq(AcousticPanel.panel_size(p), Vector2(0.6, 1.2))
	assert_eq(AcousticPanel.panel_size({"size": "60x120", "turned": true}), Vector2(1.2, 0.6))
	assert_eq(AcousticPanel.panel_size({"size": "120x120", "turned": true}), Vector2(1.2, 1.2))
	assert_eq(t.parts_label(p, "cm"), "Wall panel 60 × 120 × 10 cm")
	assert_eq(PartRegistry.get_type("ceiling_panel").parts_label({"size": "60x60", "turned": false, "thickness": "5", "color": "#3c4048"}, "cm"), "Ceiling panel 60 × 60 × 5 cm")
	var n := t.build(p)
	var box := MeshKit.aabb_of(n)
	n.free()
	assert_vec_near(box.position, Vector3(-0.3, -0.6, 0.0), 1e-4, "back face at z = 0, centred")
	assert_vec_near(box.end, Vector3(0.3, 0.6, 0.1), 1e-4, "10 cm thick along +Z")
	var trap := PartRegistry.get_type("bass_trap")
	var fit := trap.param("fit_height")
	assert_true(fit.hidden, "the trap's height is hidden")
	assert_false(trap.param("reach").hidden)
	assert_near(float(ParamDef.sanitize(trap.params, {"fit_height": 4.0}, false)["fit_height"]), 4.0, 1e-9, "sanitize keeps hidden params")
	assert_near(BassTrap.height_m({"reach": "ceiling", "fit_height": 3.1}), 3.1)
	assert_near(BassTrap.height_m({"reach": "120", "fit_height": 3.1}), 1.2)
	assert_near(BassTrap.height_m({"reach": "120", "fit_height": 0.9}), 0.9)


func test_panel_sits_on_its_wall() -> void:
	var s := _walled()
	var id := s.add_item("wall_panel", KitDoc.surface_placement("left", 1.0, 1.5))
	assert_true(id != "", "added")
	var env := _env(s)
	var xf: Transform3D = KitWorld.compute(s.doc)["xforms"][id]
	assert_vec_near(xf.origin, RoomGeometry.surface_point(env, "left", 1.0, 1.5), 1e-6)
	assert_vec_near(xf.basis.z, RoomGeometry.surface_frame(env, "left").basis.z, 1e-6)
	var cid := s.add_item("ceiling_panel", KitDoc.surface_placement("ceiling", 1.5, 2.0))
	assert_true(cid != "", "added")
	var cxf: Transform3D = KitWorld.compute(s.doc)["xforms"][cid]
	assert_near(cxf.origin.y, 2.6 - 0.05, 1e-6)
	assert_near(AcousticPanel.CEILING_GAP, 0.05)
	assert_vec_near(cxf.basis.z, Vector3.DOWN, 1e-6, "hangs face down")


func test_trap_stands_in_its_corner_and_reaches_the_ceiling() -> void:
	var s := _walled()
	var id := s.add_item("bass_trap", KitDoc.corner_placement("back_left"))
	assert_true(id != "", "added")
	assert_near(float(KitDoc.find_item(s.doc, id)["params"]["fit_height"]), 2.6)
	var xf: Transform3D = KitWorld.compute(s.doc)["xforms"][id]
	assert_vec_near(xf.origin, RoomGeometry.corner_frame(_env(s), "back_left").origin, 1e-6)
	s.set_setting("environment.room.height", 3.0)
	var it := KitDoc.find_item(s.doc, id)
	assert_near(float(it["params"]["fit_height"]), 3.0)
	var n := PartRegistry.get_type("bass_trap").build(it["params"])
	assert_near(MeshKit.aabb_of(n).end.y, 3.0, 0.01, "the model reaches the ceiling")
	n.free()
	assert_true(s.undo())
	assert_near(float(KitDoc.find_item(s.doc, id)["params"]["fit_height"]), 2.6, 1e-9, "one undo")
	# On a stage as wide as the hall, the back corners are on the stage: a
	# 12 m hall takes 12 metric decks across (with no stairs at their side).
	var st := KitStore.new()
	st.set_setting("environment.deck_set", "metric")
	st.set_setting("environment.mode", "stage")
	st.set_setting("environment.room.enabled", true)
	st.set_setting("environment.stage.stairs", false)
	st.set_setting("environment.stage.width", 12.0)
	var env := _env(st)
	assert_near(float(env["stage"]["width"]), float(env["room"]["width"]))
	assert_near(RoomPieces.base_height(env, "back_left"), float(env["stage"]["height"]))
	assert_near(RoomPieces.base_height(env, "back_right"), float(env["stage"]["height"]))
	assert_near(RoomPieces.base_height(env, "front_left"), 0.0)
	var tid := st.add_item("bass_trap", KitDoc.corner_placement("back_right"))
	assert_true(tid != "", "added on the stage")
	assert_near(float(KitDoc.find_item(st.doc, tid)["params"]["fit_height"]), 6.0 - 0.6)
	assert_near((KitWorld.compute(st.doc)["xforms"][tid] as Transform3D).origin.y, 0.6)


func test_walls_off_hides_room_pieces() -> void:
	var s := _walled()
	var throne := s.add_item("throne", KitDoc.floor_placement(0, 0.35))
	var id := s.add_item("wall_panel", KitDoc.surface_placement("back", 1.5, 1.4))
	assert_true(id != "", "added")
	var placement: Dictionary = KitDoc.find_item(s.doc, id)["placement"].duplicate()
	assert_true(_has_room_row(s.doc), "a Room row with the walls on")
	s.set_setting("environment.room.enabled", false)
	assert_eq(KitDoc.index_of(s.doc, id), -1, "out of items")
	assert_true(KitDoc.index_of(s.doc, throne) >= 0, "the kit stays")
	var hidden: Array = _room(s)["hidden_pieces"]
	assert_eq(hidden.size(), 1)
	assert_eq(hidden[0]["id"], id)
	assert_false(KitWorld.compute(s.doc)["xforms"].has(id), "not placed")
	assert_false(_has_room_row(s.doc), "no Room row with the walls off")
	s.set_setting("environment.room.enabled", true)
	var back := KitDoc.find_item(s.doc, id)
	assert_false(back.is_empty(), "back with the same id")
	assert_eq(back.get("placement"), placement, "in the same place")
	assert_eq(_room(s)["hidden_pieces"], [])
	assert_true(s.undo())
	assert_eq(KitDoc.index_of(s.doc, id), -1, "one undo hides it again")
	assert_eq((_room(s)["hidden_pieces"] as Array).size(), 1)


func test_hidden_pieces_survive_select_all_delete_and_save() -> void:
	var s := _walled()
	s.add_item("throne", KitDoc.floor_placement(0, 0.35))
	var id := s.add_item("wall_panel", KitDoc.surface_placement("front", 1.75, 1.5))
	assert_true(id != "", "added")
	s.set_setting("environment.room.enabled", false)
	var all := PackedStringArray()
	for it in s.doc["items"]:
		all.append(it["id"])
	s.remove(all)
	assert_eq(s.doc["items"], [], "everything shown is gone")
	var hidden: Array = _room(s)["hidden_pieces"]
	assert_eq(hidden.size(), 1, "the hidden panel stays")
	var r := KitFile.parse(KitFile.serialize(s.doc))
	assert_true(r.has("doc"), str(r.get("error", "")))
	assert_eq(r.get("notes", PackedStringArray()), PackedStringArray())
	assert_eq(r["doc"]["environment"]["room"]["hidden_pieces"], hidden, "saved and reopened")
	var s2 := KitStore.new(r["doc"])
	s2.set_setting("environment.room.enabled", true)
	var back := KitDoc.find_item(s2.doc, id)
	assert_false(back.is_empty(), "the walls bring it back")
	assert_eq(back.get("placement"), KitDoc.surface_placement("front", 1.75, 1.5))


func test_file_keeps_room_pieces_and_cleans_bad_ones() -> void:
	var raw := KitDoc.new_doc()
	raw["environment"]["room"]["enabled"] = true
	raw["items"] = [
		{"id": "a", "type": "wall_panel", "params": {"size": "60x60"}, "placement": {"kind": "surface", "surface": "ceiling", "u": 1.0, "v": 1.0}, "locked": false},
		{"id": "b", "type": "wall_panel", "params": {}, "placement": {"kind": "surface", "surface": "attic", "u": -2.0, "v": "high"}, "locked": false},
		{"id": "c", "type": "bass_trap", "params": {}, "placement": {"kind": "surface", "surface": "left", "u": 1.0, "v": 1.0}, "locked": false},
		{"id": "d", "type": "bass_trap", "params": {"fit_height": 9.0}, "placement": {"kind": "corner", "corner": "nowhere"}, "locked": false},
	]
	var r := KitFile.parse(JSON.stringify(raw))
	assert_true(r.has("doc"), str(r.get("error", "")))
	var doc: Dictionary = r["doc"]
	var a := KitDoc.find_item(doc, "a")
	assert_eq(a.get("type"), "ceiling_panel", "a wall panel on the ceiling opens as a ceiling panel")
	assert_eq(a.get("params", {}).get("size"), "60x60", "keeping its params")
	assert_eq(a.get("placement"), KitDoc.surface_placement("ceiling", 1.0, 1.0))
	var b := KitDoc.find_item(doc, "b")
	assert_eq(b.get("placement", {}).get("surface"), "front", "an unknown surface becomes the front wall")
	# Its bad u and v become 0, and the panel then slides inside the wall.
	assert_near(float(b.get("placement", {}).get("u", 0.0)), 0.3)
	assert_near(float(b.get("placement", {}).get("v", 0.0)), 0.6)
	assert_true(KitDoc.find_item(doc, "c").is_empty(), "a trap on a wall is dropped")
	var d := KitDoc.find_item(doc, "d")
	assert_eq(d.get("placement"), KitDoc.corner_placement("back_left"))
	assert_near(float(d.get("params", {}).get("fit_height", 0.0)), 2.6, 1e-9, "the trap's height follows the room")
	assert_eq(Array(r["notes"]), ["Removed 1 room piece that had no valid place."], "a room piece says so, not that a mount was missing")


## A starter kit replaces the kit, not the room: main.apply_starter keeps the
## environment and carries the room pieces over (KitStore.with_starter), in
## one undo step.
func test_starter_kit_keeps_room_pieces() -> void:
	var s := _walled()
	var p := s.add_item("wall_panel", KitDoc.surface_placement("left", 1.0, 1.5))
	var t := s.add_item("bass_trap", KitDoc.corner_placement("back_left"))
	assert_true(p != "" and t != "", "added")
	var before := s.doc.duplicate(true)
	var starter := StarterKits.build("Rock 5-piece")
	var kit_ids := (starter["items"] as Array).map(func(it: Dictionary) -> String: return it["id"])
	s.replace_doc(KitStore.with_starter(s.doc, starter))
	for id in [p, t]:
		var it := KitDoc.find_item(s.doc, id)
		assert_false(it.is_empty(), id + " kept")
		assert_eq(it.get("placement"), KitDoc.find_item(before, id)["placement"], id + " in the same place")
	for id in kit_ids:
		assert_true(KitDoc.index_of(s.doc, id) >= 0, "the starter's pieces are in")
	assert_eq((s.doc["items"] as Array).size(), kit_ids.size() + 2)
	assert_true(s.undo())
	assert_eq(s.doc, before, "one undo")
	# An id the starter already uses is not added twice.
	var clash := StarterKits.build("Rock 5-piece")
	clash["items"][0]["id"] = p
	var first_type: String = clash["items"][0]["type"]
	var n: int = (clash["items"] as Array).size()
	clash = KitStore.with_starter(s.doc, clash)
	assert_eq((clash["items"] as Array).size(), n + 1, "only the trap is added")
	assert_eq(KitDoc.find_item(clash, p).get("type"), first_type, "the starter's piece keeps the id")


func test_mirror_leaves_room_pieces() -> void:
	var s := _walled()
	s.add_item("throne", KitDoc.floor_placement(0.3, 0.35))
	var p := s.add_item("wall_panel", KitDoc.surface_placement("left", 1.0, 1.5))
	var t := s.add_item("bass_trap", KitDoc.corner_placement("back_left"))
	assert_true(p != "" and t != "", "added")
	var m := KitMirror.mirrored(s.doc)
	for id in [p, t]:
		assert_eq(KitDoc.find_item(m, id), KitDoc.find_item(s.doc, id), id)


func test_room_catalog_group_shows_only_with_walls() -> void:
	var cat := CatalogPanel.new()
	_root().add_child(cat)
	cat.set_room_shown(false)
	var e := cat.entry_for("wall_panel")
	assert_true(e != null)
	if e == null:
		cat.free()
		return
	assert_false(e.is_visible_in_tree(), "hidden with the walls off")
	cat.set_query("panel")
	for t in PartRegistry.all():
		var b := cat.entry_for(t.id)
		assert_true(b == null or not b.visible, "search finds nothing: " + t.id)
	cat.set_room_shown(true)
	assert_true(e.is_visible_in_tree(), "shown with the walls on")
	cat.free()


## The Stage section is hidden on the Floor, and search can't find its pieces
## there; it shows on Stage and Outdoor.
func test_stage_catalog_group_shows_only_with_a_stage() -> void:
	var cat := CatalogPanel.new()
	_root().add_child(cat)
	var e := cat.entry_for("stage_deck")
	assert_true(e != null, "the deck is in the catalog")
	if e == null:
		cat.free()
		return
	var env: Dictionary = KitDoc.new_doc()["environment"]
	for mode in Setting.MODES:
		env["mode"] = mode
		cat.set_stage_shown(Setting.has_stage(env))
		cat.set_query("")
		assert_eq(e.visible, mode != "floor", "the Stage section on " + mode)
		cat.set_query("deck")
		assert_eq(e.is_visible_in_tree(), mode != "floor", "search on " + mode)
	cat.free()


func test_duplicate_room_pieces() -> void:
	var s := _walled()
	var p := s.add_item("wall_panel", KitDoc.surface_placement("left", 1.0, 1.5))
	var copies := s.duplicate_items(PackedStringArray([p]))
	assert_eq(copies.size(), 1, "a panel copy")
	if copies.size() == 1:
		var c: Dictionary = KitDoc.find_item(s.doc, copies[0])["placement"]
		assert_eq(c["surface"], "left")
		assert_near(float(c["u"]), 1.65)
		assert_near(float(c["v"]), 1.5)
	# Near the far edge, the copy goes the other way.
	var q := s.add_item("ceiling_panel", KitDoc.surface_placement("ceiling", 3.0, 2.0))
	copies = s.duplicate_items(PackedStringArray([q]))
	assert_eq(copies.size(), 1, "a ceiling panel copy")
	if copies.size() == 1:
		var c: Dictionary = KitDoc.find_item(s.doc, copies[0])["placement"]
		assert_eq(c["surface"], "ceiling")
		assert_near(float(c["u"]), 2.35)
	var t := s.add_item("bass_trap", KitDoc.corner_placement("back_left"))
	copies = s.duplicate_items(PackedStringArray([t]))
	assert_eq(copies.size(), 1, "a trap copy")
	if copies.size() == 1:
		assert_eq(KitDoc.find_item(s.doc, copies[0])["placement"], KitDoc.corner_placement("back_right"))
	s.add_item("bass_trap", KitDoc.corner_placement("front_left"))
	s.add_item("bass_trap", KitDoc.corner_placement("front_right"))
	var notices: Array[String] = []
	s.notice.connect(func(text: String) -> void: notices.append(text))
	var before: int = (s.doc["items"] as Array).size()
	copies = s.duplicate_items(PackedStringArray([t]))
	assert_eq(copies.size(), 0, "every corner taken")
	assert_eq((s.doc["items"] as Array).size(), before, "nothing added")
	assert_true(notices.any(func(n: String) -> bool: return n.begins_with("Couldn't find a free mount")), str(notices))


func test_adding_room_pieces_needs_walls() -> void:
	var s := KitStore.new()
	var spec := {"ref": "r0", "type": "wall_panel", "params": {}, "placement": KitDoc.surface_placement("front", 1.0, 1.5)}
	assert_eq(s.try_add([spec])["reason"], "Turn on Walls to add room pieces.")
	s.set_setting("environment.room.enabled", true)
	assert_eq(s.try_add([spec])["reason"], "")
	var trap := {"ref": "r0", "type": "bass_trap", "params": {}, "placement": KitDoc.surface_placement("left", 1.0, 1.0)}
	assert_eq(s.try_add([trap])["reason"], "A bass trap can't go there.")
	var up := {"ref": "r0", "type": "wall_panel", "params": {}, "placement": KitDoc.surface_placement("ceiling", 1.5, 2.0)}
	var r := s.try_add([up])
	assert_eq(r["reason"], "")
	assert_eq(KitDoc.find_item(r["work"], r["ids"][0]).get("type"), "ceiling_panel", "the type follows the surface")


func test_set_placement_swaps_panel_type_and_refuses_wrong_kinds() -> void:
	var s := _walled()
	var p := s.add_item("wall_panel", KitDoc.surface_placement("left", 1.0, 1.5), {"size": "60x60", "color": "#aa3030"})
	var params: Dictionary = KitDoc.find_item(s.doc, p)["params"].duplicate()
	assert_eq(s.set_placement(p, KitDoc.surface_placement("ceiling", 1.5, 2.0)), "")
	var it := KitDoc.find_item(s.doc, p)
	assert_eq(it["type"], "ceiling_panel")
	assert_eq(it["params"], params, "params kept")
	assert_true(s.undo())
	assert_eq(KitDoc.find_item(s.doc, p)["type"], "wall_panel", "one undo")
	assert_eq(s.set_placement(p, KitDoc.floor_placement(0, 0)), "A wall panel can't go there.")
	var t := s.add_item("bass_trap", KitDoc.corner_placement("back_left"))
	assert_eq(s.set_placement(t, KitDoc.surface_placement("left", 1.0, 1.0)), "A bass trap can't go there.")
	assert_eq(s.set_placement(t, KitDoc.corner_placement("front_right")), "")
	var throne := s.add_item("throne", KitDoc.floor_placement(0, 0.35))
	assert_eq(s.set_placement(throne, KitDoc.corner_placement("front_left")), "A throne can't go there.")


func test_properties_show_params_but_no_floor_or_mount_fields() -> void:
	var s := _walled()
	var t := s.add_item("bass_trap", KitDoc.corner_placement("back_left"))
	var panel := PropertiesPanel.new()
	_root().add_child(panel)
	panel.bind(s)
	panel.show_selection(PackedStringArray([t]))
	assert_true(panel.field("reach") != null, "params shown")
	assert_true(panel.field("fit_height") == null, "hidden params skipped")
	for k in ["x", "z", "rot_y", "along", "spin"]:
		assert_false(panel.fields.has(k), k)
	var labels := panel.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
	assert_false(labels.has("MOUNT"), str(labels))
	panel.free()


func test_room_pieces_drag_without_socket_markers() -> void:
	var s := _walled()
	var p := s.add_item("wall_panel", KitDoc.surface_placement("left", 1.0, 1.5))
	var inter := Interaction.new()
	inter.store = s
	inter.markers = SocketMarkers.new()
	inter._press_item = p
	inter._start_item_drag()
	assert_eq(inter._mode, Interaction.Mode.ROOM)
	assert_eq(inter.markers.count(), 0, "no socket markers")
	assert_true(inter.cancel_drag())
	inter.markers.free()
	inter.free()


func test_camera_frame_skips_room_pieces() -> void:
	var s := _walled()
	s.add_item("throne", KitDoc.floor_placement(0, 0.35))
	var v := KitView.new()
	v.bind(s)
	var kit_only := v.items_box()
	s.add_item("wall_panel", KitDoc.surface_placement("front", 1.75, 1.5))
	s.add_item("bass_trap", KitDoc.corner_placement("back_left"))
	assert_eq(v.items_box(), kit_only)
	v.free()
