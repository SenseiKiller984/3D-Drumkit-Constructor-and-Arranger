extends TestCase
## Placing room pieces: a catalog click puts one on a suggested spot, a drop
## puts it where the pointer meets the room, and a drag slides it along the
## walls and the ceiling or from corner to corner. The Properties panel shows
## where it is. A practice room 4.5 x 3.5 x 2.6 m with the walls on.


## A kit with the walls on: the Rock 5-piece, or ("") an empty one.
func _store(kit: String = "Rock 5-piece") -> KitStore:
	var s := KitStore.new(StarterKits.build(kit) if kit != "" else {})
	s.set_setting("environment.room.enabled", true)
	return s


func _env(s: KitStore) -> Dictionary:
	return s.doc["environment"]


## A ray hit (RoomGeometry.ray_hit's shape) at (u, v) on `surface`.
func _hit(env: Dictionary, surface: String, u: float, v: float) -> Dictionary:
	return {"surface": surface, "u": u, "v": v, "point": RoomGeometry.surface_point(env, surface, u, v)}


func _first(s: KitStore, type_id: String) -> String:
	for it in s.doc["items"]:
		if it["type"] == type_id:
			return it["id"]
	return ""


func _root() -> Window:
	return (Engine.get_main_loop() as SceneTree).root


func _assert_placement(actual: Dictionary, surface: String, u: float, v: float, msg: String = "") -> void:
	assert_eq(actual.get("kind"), "surface", msg)
	assert_eq(actual.get("surface"), surface, msg)
	assert_near(float(actual.get("u", -1.0)), u, 1e-5, "u " + msg)
	assert_near(float(actual.get("v", -1.0)), v, 1e-5, "v " + msg)


func test_catalog_add_puts_a_panel_on_a_suggested_spot() -> void:
	var s := _store()
	var tips: Array = RoomAnalysis.compute(s.doc, KitWorld.compute(s.doc))["tips"]
	var first := {}
	for tip in tips:
		if tip["add"].get("type", "") == "wall_panel":
			first = tip
			break
	assert_false(first.is_empty(), "the Rock kit's practice room has a wall-panel tip")
	var plan := PlanAdd.plan(s.doc, "wall_panel", "", Vector2.ZERO)
	assert_false(plan.has("error"), str(plan))
	assert_eq(plan.get("updates"), {})
	var specs: Array = plan.get("specs", [])
	assert_eq(specs.size(), 1)
	if specs.is_empty() or first.is_empty():
		return
	assert_eq(specs[0]["ref"], "r0")
	assert_eq(specs[0]["type"], "wall_panel")
	assert_eq(specs[0]["placement"], first["add"]["placement"], "the first wall-panel tip's spot")
	assert_eq(specs[0]["params"], first["add"]["params"], "the panel that spot was fitted for")
	assert_eq(s.try_add(specs)["reason"], "", "the spot is free")


## Walls of curtains, a ceiling of acoustic tiles and a carpet: no panel tips.
func _damp(s: KitStore) -> void:
	for wall in RoomGeometry.WALLS:
		s.set_setting("environment.room.materials.%s" % wall, "curtains")
	s.set_setting("environment.room.materials.ceiling", "acoustic_tiles")
	s.set_setting("environment.room.materials.floor", "carpet")


## Adds what a catalog click of `type_id` plans, with `faded` surfaces out of
## the camera's way; the new piece's placement, or the refusal ({"error"}).
func _click_add(s: KitStore, type_id: String, faded: Dictionary = {}) -> Dictionary:
	var plan := PlanAdd.plan(s.doc, type_id, "", Vector2.ZERO, "multi_clamp", "", {}, faded)
	if plan.has("error"):
		return plan
	var ids := s.add_items(plan["specs"], plan.get("updates", {}), false)
	if ids.is_empty():
		return {"error": "refused: %s" % str(plan["specs"])}
	return KitDoc.find_item(s.doc, ids[0])["placement"]


## With no tip of its kind, a catalog click hangs a panel on the first wall
## the camera can see that has room (back, left, right, then front), 1.5 m up,
## or as near the middle of the ceiling as there is room.
func test_catalog_add_without_tips_uses_the_first_free_wall() -> void:
	var s := _store()
	_damp(s)
	var tips: Array = RoomAnalysis.compute(s.doc, KitWorld.compute(s.doc))["tips"]
	assert_false(tips.any(func(t: Dictionary) -> bool: return t["add"].get("type", "").ends_with("_panel")), "no panel tips in a well-damped room")
	var plan := PlanAdd.plan(s.doc, "wall_panel", "", Vector2.ZERO)
	assert_false(plan.has("error"), str(plan))
	if plan.has("error"):
		return
	assert_eq(plan["specs"][0]["type"], "wall_panel")
	_assert_placement(plan["specs"][0]["placement"], "back", 3.5 / 2.0, 1.5, "centred on the back wall, 1.5 m up")
	var seen := PlanAdd.plan(s.doc, "wall_panel", "", Vector2.ZERO, "multi_clamp", "", {}, {"back": true, "front": true})
	_assert_placement(seen.get("specs", [{}])[0].get("placement", {}), "left", 4.5 / 2.0, 1.5, "the back wall faded: the left wall")
	var ceiling := PlanAdd.room_placement(s.doc, "ceiling_panel", {})
	assert_eq(ceiling.get("type"), "ceiling_panel")
	_assert_placement(ceiling.get("placement", {}), "ceiling", 3.5 / 2.0, 4.5 / 2.0, "the ceiling's centre")
	var trap := PlanAdd.room_placement(s.doc, "bass_trap", {})
	assert_eq(trap.get("placement"), KitDoc.corner_placement("back_left"), "the first free corner, back corners first")
	s.add_item("bass_trap", KitDoc.corner_placement("back_left"))
	assert_eq(PlanAdd.room_placement(s.doc, "bass_trap", {}).get("placement"), KitDoc.corner_placement("back_right"))
	# A room too low for a 1.5 m middle keeps the panel inside.
	var low := _store("")
	low.set_setting("environment.room.height", 2.0)
	_assert_placement(PlanAdd.room_placement(low.doc, "wall_panel", {}).get("placement", {}), "back", 1.75, 2.0 - 0.6, "under the ceiling")


## Click after click finds a free spot: beside the last panel, then on the
## next wall, never through one already there.
func test_catalog_clicks_find_free_spots() -> void:
	var s := _store()
	_damp(s)
	var added := []
	for i in 3:
		var p := _click_add(s, "wall_panel")
		assert_false(p.has("error"), "click %d: %s" % [i + 1, p])
		added.append(p)
	if added.any(func(p: Dictionary) -> bool: return p.has("error")):
		return
	assert_eq(added.map(func(p: Dictionary) -> String: return p.get("surface", "")), ["back", "back", "back"])
	assert_true(absf(float(added[1]["u"]) - float(added[0]["u"])) >= 0.6, "beside the first: %s" % [added])
	assert_true(absf(float(added[2]["u"]) - float(added[0]["u"])) >= 0.6 and absf(float(added[2]["u"]) - float(added[1]["u"])) >= 0.6, "beside both: %s" % [added])
	for i in 2:
		assert_false(_click_add(s, "ceiling_panel").has("error"), "ceiling click %d" % (i + 1))
	var on_ceiling: Array = s.doc["items"].filter(func(it: Dictionary) -> bool: return it["type"] == "ceiling_panel")
	assert_eq(on_ceiling.size(), 2)
	assert_eq(Overlap.pairs(s.doc, KitWorld.compute(s.doc)), [], "nothing goes through anything")


## A faded wall is used last; when every wall is full the click says so.
func test_catalog_clicks_skip_faded_walls_until_the_rest_are_full() -> void:
	# Room for one 60 x 120 panel in the middle of each wall.
	var s := _store("")
	s.set_setting("environment.room.length", 1.5)
	s.set_setting("environment.room.width", 1.5)
	s.set_setting("environment.room.height", 2.0)
	var faded := {"front": true}
	var walls := []
	for i in 4:
		walls.append(_click_add(s, "wall_panel", faded).get("surface", "refused"))
	assert_eq(walls, ["back", "left", "right", "front"], "the front wall last")
	assert_eq(_click_add(s, "wall_panel", faded), {"error": "There's no free space left for a wall panel."})
	assert_false(_click_add(s, "ceiling_panel").has("error"), "the ceiling has room")
	assert_eq(_click_add(s, "ceiling_panel"), {"error": "There's no free space left for a ceiling panel."})


func test_drop_on_a_wall_and_on_the_ceiling() -> void:
	var s := _store()
	var env := _env(s)
	var plan := PlanAdd.plan(s.doc, "wall_panel", "", Vector2.ZERO, "multi_clamp", "", _hit(env, "left", 1.0, 1.4))
	assert_false(plan.has("error"), str(plan))
	if plan.has("error"):
		return
	assert_eq(plan["specs"][0]["type"], "wall_panel")
	_assert_placement(plan["specs"][0]["placement"], "left", 1.0, 1.4, "where the pointer meets the wall")
	var up := PlanAdd.plan(s.doc, "wall_panel", "", Vector2.ZERO, "multi_clamp", "", _hit(env, "ceiling", 1.5, 2.0))
	assert_eq(up["specs"][0]["type"], "ceiling_panel", "a wall panel dropped on the ceiling")
	_assert_placement(up["specs"][0]["placement"], "ceiling", 1.5, 2.0)
	var down := PlanAdd.room_placement(s.doc, "ceiling_panel", _hit(env, "back", 1.0, 1.4))
	assert_eq(down.get("type"), "wall_panel", "a ceiling panel dropped on a wall")
	# Near an edge the panel slides inside its surface.
	_assert_placement(PlanAdd.room_placement(s.doc, "wall_panel", _hit(env, "left", 0.05, 2.55)).get("placement", {}), "left", 0.3, 2.0, "clamped")
	assert_eq(PlanAdd.room_placement(s.doc, "wall_panel", _hit(env, "floor", 1.0, 1.0)).get("error"), "A wall panel can't go there.")
	# Over a kit piece the drop still goes on the wall.
	var r := DropPlan.compute(s, "wall_panel", _first(s, "floor_tom"), Vector2(0.5, 0.05), "", _hit(env, "left", 1.0, 1.4))
	assert_eq([r["error"], r["reason"], r["target"]], ["", "", ""])
	var id: String = r["ids"][0] if not (r["ids"] as PackedStringArray).is_empty() else ""
	_assert_placement(KitDoc.find_item(r["work"], id).get("placement", {}), "left", 1.0, 1.4, "in the trial kit")
	# With the walls off there is nowhere to put one.
	s.set_setting("environment.room.enabled", false)
	assert_eq(PlanAdd.plan(s.doc, "wall_panel", "", Vector2.ZERO), {"error": "Turn on Walls to add room pieces."})


func test_trap_drop_snaps_to_the_nearest_corner() -> void:
	var s := _store()
	var env := _env(s)
	# The right wall's u runs from the front corner to the back one.
	var plan := PlanAdd.plan(s.doc, "bass_trap", "", Vector2.ZERO, "multi_clamp", "", _hit(env, "right", 0.4, 1.0))
	assert_false(plan.has("error"), str(plan))
	if plan.has("error"):
		return
	assert_eq(plan["specs"][0]["type"], "bass_trap")
	assert_eq(plan["specs"][0]["placement"], KitDoc.corner_placement("front_right"))
	assert_eq(PlanAdd.room_placement(s.doc, "bass_trap", _hit(env, "floor", 0.2, 0.3)).get("placement"), KitDoc.corner_placement("back_left"),
		"the floor's (u 0, v 0) is the back left corner")


func test_every_corner_taken() -> void:
	var s := _store("")
	for corner in RoomGeometry.CORNERS:
		assert_true(s.add_item("bass_trap", KitDoc.corner_placement(corner)) != "", corner)
	var full := {"error": "Every corner already has a bass trap."}
	assert_eq(PlanAdd.plan(s.doc, "bass_trap", "", Vector2.ZERO), full)
	assert_eq(PlanAdd.plan(s.doc, "bass_trap", "", Vector2.ZERO, "multi_clamp", "", _hit(_env(s), "left", 1.0, 1.0)), full)
	assert_eq(DropPlan.compute(s, "bass_trap", "", Vector2.ZERO)["error"], full["error"])


func test_drag_moves_a_panel_across_walls_and_onto_the_ceiling() -> void:
	var s := _store("")
	var env := _env(s)
	var id := s.add_item("wall_panel", KitDoc.surface_placement("left", 1.0, 1.4))
	var start: Dictionary = KitDoc.find_item(s.doc, id)["placement"].duplicate()
	var it := KitDoc.find_item(s.doc, id)
	# 60 x 120 cm: each one clamped inside its surface.
	var back := Interaction.room_drag_placement(env, it, _hit(env, "back", 0.1, 1.0))
	_assert_placement(back, "back", 0.3, 1.0, "back")
	var right := Interaction.room_drag_placement(env, it, _hit(env, "right", 4.4, 2.5))
	_assert_placement(right, "right", 4.2, 2.0, "right")
	var ceiling := Interaction.room_drag_placement(env, it, _hit(env, "ceiling", 3.4, 0.1))
	_assert_placement(ceiling, "ceiling", 3.2, 0.6, "ceiling")
	assert_eq(Interaction.room_drag_placement(env, it, _hit(env, "floor", 1.0, 1.0)), {}, "panels don't go on the floor")
	var trap := {"type": "bass_trap", "params": {}, "placement": KitDoc.corner_placement("back_left")}
	assert_eq(Interaction.room_drag_placement(env, trap, _hit(env, "front", 3.3, 2.0)), KitDoc.corner_placement("front_right"), "a trap snaps to the nearest corner")
	# The drag: one gesture, one undo.
	var inter := Interaction.new()
	inter.store = s
	inter._press_item = id
	inter._start_item_drag()
	assert_eq(inter._mode, Interaction.Mode.ROOM)
	for hit in [_hit(env, "back", 0.1, 1.0), _hit(env, "right", 4.4, 2.5), _hit(env, "ceiling", 3.4, 0.1)]:
		inter._room_drag(hit)
	inter._left_up(Vector2.ZERO)
	assert_eq(inter._mode, Interaction.Mode.NONE)
	var moved := KitDoc.find_item(s.doc, id)
	assert_eq(moved["type"], "ceiling_panel", "a wall panel dragged onto the ceiling")
	_assert_placement(moved["placement"], "ceiling", 3.2, 0.6)
	assert_true(s.undo())
	assert_eq(KitDoc.find_item(s.doc, id).get("type"), "wall_panel", "one undo")
	assert_eq(KitDoc.find_item(s.doc, id).get("placement"), start, "one undo")
	# A refused place keeps the last good one, and cancelling puts it back.
	var other := s.add_item("wall_panel", KitDoc.surface_placement("back", 2.5, 1.0))
	assert_true(other != "")
	var toasts := []
	inter.toast_requested.connect(func(t: String) -> void: toasts.append(t))
	inter._press_item = id
	inter._start_item_drag()
	inter._room_drag(_hit(env, "back", 0.3, 1.0))
	inter._room_drag(_hit(env, "back", 2.3, 1.0))
	_assert_placement(KitDoc.find_item(s.doc, id)["placement"], "back", 0.3, 1.0, "kept clear of the other panel")
	assert_eq(toasts.size(), 1, "says why, once: %s" % [toasts])
	assert_true(inter.cancel_drag())
	assert_eq(KitDoc.find_item(s.doc, id).get("placement"), start, "cancelled")
	assert_true(KitDoc.index_of(s.doc, other) >= 0, "nothing else undone")
	# A drag that never moved it undoes nothing when cancelled.
	inter._press_item = id
	inter._start_item_drag()
	inter._room_drag(_hit(env, "left", 1.0, 1.4))
	assert_true(inter.cancel_drag())
	assert_true(KitDoc.index_of(s.doc, other) >= 0, "the other panel stays")
	inter.free()


func test_rays_look_through_faded_surfaces() -> void:
	var s := _store("")
	var env := _env(s)
	# From outside the front wall: through it to the back wall.
	var hit := Interaction.room_ray_hit(env, Vector3(0, 1.2, -5.0), Vector3.BACK, {"front": true})
	assert_eq(hit.get("surface"), "back")
	# From inside, a faded wall is looked through too.
	var inside := Vector3(0.0, 1.2, 0.0)
	assert_eq(Interaction.room_ray_hit(env, inside, Vector3.BACK, {}).get("surface"), "back")
	assert_eq(Interaction.room_ray_hit(env, inside, Vector3.BACK, {"back": true}), {})
	s.set_setting("environment.room.enabled", false)
	assert_eq(Interaction.room_ray_hit(_env(s), inside, Vector3.BACK, {}), {}, "no room with the walls off")


func test_preview_turns_red_into_a_piece() -> void:
	var s := _store()
	var env := _env(s)
	var ride := _first(s, "ride_cymbal")
	var stand: String = KitDoc.find_item(s.doc, ride)["placement"]["parent"]
	# The ride's stand turned round, its cymbal a few cm off the right wall.
	assert_eq(s.set_placement(stand, KitDoc.floor_placement(1.01, -1.8, 180.0)), "")
	var at: Vector3 = (KitWorld.compute(s.doc)["xforms"][ride] as Transform3D).origin
	var wall := RoomGeometry.surface_uv(env, "right", at)
	var r := DropPlan.compute(s, "wall_panel", "", Vector2.ZERO, "", _hit(env, "right", wall.x, at.y))
	assert_eq(r["error"], "")
	assert_eq((r["ids"] as PackedStringArray).size(), 1, "the preview shows the panel")
	assert_true(String(r["reason"]).contains("Ride"), "red: %s" % r["reason"])
	# Further along the wall it is clear.
	var clear := DropPlan.compute(s, "wall_panel", "", Vector2.ZERO, "", _hit(env, "right", wall.x + 1.5, at.y))
	assert_eq(clear["reason"], "")


func test_properties_show_room_positions() -> void:
	var s := _store("")
	var id := s.add_item("wall_panel", KitDoc.surface_placement("right", 4.0, 1.4))
	var panel := PropertiesPanel.new()
	_root().add_child(panel)
	panel.bind(s)
	panel.show_selection(PackedStringArray([id]))
	for k in ["surface", "u", "v"]:
		assert_true(panel.fields.has(k), k)
	for k in ["x", "z", "rot_y", "along", "spin", "corner"]:
		assert_false(panel.fields.has(k), k)
	if not (panel.fields.has("surface") and panel.fields.has("u") and panel.fields.has("v")):
		panel.free()
		return
	assert_eq(panel.fields["surface"].label.text, "On")
	assert_eq(panel.fields["u"].label.text, "Across")
	assert_eq(panel.fields["v"].label.text, "Height")
	assert_eq(panel.fields["u"].def.unit, "cm")
	assert_eq(panel.fields["surface"].value, "right")
	assert_near(float(panel.fields["u"].value), 400.0, 1e-3)
	assert_near(float(panel.fields["v"].value), 140.0, 1e-3)
	assert_near(panel.fields["u"].def.max_value, 450.0, 1e-3, "across the right wall")
	# Onto the front wall: u kept, but inside its 3.5 m.
	panel.fields["surface"].set_display_value("front")
	panel.refresh()
	_assert_placement(KitDoc.find_item(s.doc, id)["placement"], "front", 3.5 - 0.3, 1.4, "front")
	assert_near(panel.fields["u"].def.max_value, 350.0, 1e-3, "across the front wall")
	# Across 0 slides it to the edge rather than being refused.
	panel.fields["u"].set_display_value(panel.fields["u"].to_display(0.0))
	panel.refresh()
	_assert_placement(KitDoc.find_item(s.doc, id)["placement"], "front", 0.3, 1.4, "at the edge")
	assert_near(float(panel.fields["u"].value), 30.0, 1e-3, "the field shows where it went")
	panel.fields["v"].set_display_value(panel.fields["v"].to_display(200.0))
	_assert_placement(KitDoc.find_item(s.doc, id)["placement"], "front", 0.3, 2.0, "height")
	panel.fields["surface"].set_display_value("ceiling")
	panel.refresh()
	assert_eq(KitDoc.find_item(s.doc, id)["type"], "ceiling_panel")
	assert_eq(panel.fields["v"].label.text, "From front wall")
	_assert_placement(KitDoc.find_item(s.doc, id)["placement"], "ceiling", 0.3, 2.0, "ceiling")
	# Locked: shown, not editable.
	s.set_locked(PackedStringArray([id]), true)
	panel.refresh()
	assert_true(panel.fields["surface"].option.disabled, "On locked")
	assert_false(panel.fields["u"].slider.editable, "Across locked")
	assert_false(panel.fields["v"].box.editable, "From front wall locked")
	# A trap shows its corner.
	var t := s.add_item("bass_trap", KitDoc.corner_placement("back_left"))
	panel.show_selection(PackedStringArray([t]))
	assert_true(panel.fields.has("corner"), "Corner")
	assert_false(panel.fields.has("surface"))
	if panel.fields.has("corner"):
		assert_eq(panel.fields["corner"].label.text, "Corner")
		assert_eq(panel.fields["corner"].value, "back_left")
		panel.fields["corner"].set_display_value("front_right")
		assert_eq(KitDoc.find_item(s.doc, t)["placement"], KitDoc.corner_placement("front_right"))
		s.set_locked(PackedStringArray([t]), true)
		panel.refresh()
		assert_true(panel.fields["corner"].option.disabled, "Corner locked")
	panel.free()


func test_resizing_a_panel_at_an_edge_slides_it_inside() -> void:
	var s := _store("")
	var id := s.add_item("wall_panel", KitDoc.surface_placement("front", 0.3, 0.6), {"size": "60x60"})
	s.update_params(id, {"size": "120x120"})
	var it := KitDoc.find_item(s.doc, id)
	assert_eq(it["params"]["size"], "120x120", "not refused")
	_assert_placement(it["placement"], "front", 0.6, 0.6, "slid inside")
	assert_true(s.undo())
	_assert_placement(KitDoc.find_item(s.doc, id)["placement"], "front", 0.3, 0.6, "one undo")


## A finger drags a panel along the back wall, seen from the front through
## the faded front wall: the same drag as the mouse's, one undo step.
func test_touch_drag_slides_a_panel_along_its_wall() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(1600, 900)
	vp.own_world_3d = true
	_root().add_child(vp)
	var rig := CameraRig.new()
	vp.add_child(rig)
	var s := _store()
	var env := _env(s)
	var id := s.add_item("wall_panel", KitDoc.surface_placement("back", 1.75, 2.0))
	assert_true(id != "", "setup: a panel high on the back wall")
	var start: Dictionary = KitDoc.find_item(s.doc, id)["placement"].duplicate()
	var kv := KitView.new()
	kv.bind(s)
	vp.add_child(kv)
	rig.apply_preset("front", kv.items_box(), BodyDims.for_kit(s.doc, KitWorld.compute(s.doc))["eye"], true)
	rig.ortho = false
	rig.distance = 6.0
	rig.zoom(1.0)
	var cam := rig.camera()
	var rv := RoomView.new()
	rv.apply(env)
	rv.update_fade(cam.global_position)
	assert_true(rv.faded_surfaces().has("front"), "setup: the camera is outside the front wall")
	kv.set_faded_surfaces(rv.faded_surfaces())
	var inter := Interaction.new()
	inter.store = s
	inter.kit_view = kv
	inter.rig = rig
	inter.viewport = vp
	inter.ring = RotateRing.new()
	inter.faded_surfaces = rv.faded_surfaces
	inter.finger_radius = 0.0
	# Pressed on the panel's top part, dragged 75 cm along the wall.
	var lift := Vector3(0, 0, -0.05)
	var from := cam.unproject_position(RoomGeometry.surface_point(env, "back", 1.75, 2.3) + lift)
	var mid := cam.unproject_position(RoomGeometry.surface_point(env, "back", 1.4, 2.3))
	var to := cam.unproject_position(RoomGeometry.surface_point(env, "back", 1.0, 2.3))
	assert_eq(inter.item_at(from), id, "setup: the finger is on the panel")
	inter._run_touch([{"kind": "drag_begin", "from": from, "pos": mid, "held": false}])
	assert_eq(inter._mode, Interaction.Mode.ROOM)
	inter._run_touch([{"kind": "drag_move", "pos": to}])
	inter._run_touch([{"kind": "drag_end", "pos": to}])
	assert_eq(inter._mode, Interaction.Mode.NONE)
	# Its centre follows the finger, kept under the ceiling.
	_assert_placement(KitDoc.find_item(s.doc, id)["placement"], "back", 1.0, 2.0, "after the drag")
	assert_true(s.undo())
	assert_eq(KitDoc.find_item(s.doc, id).get("placement"), start, "one undo")
	inter.ring.free()
	inter.free()
	rv.free()
	vp.free()
