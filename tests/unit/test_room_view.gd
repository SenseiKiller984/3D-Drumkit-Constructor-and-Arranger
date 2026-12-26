extends TestCase
## The room in 3D: its six surfaces in their materials' looks, walls that fade
## out of the camera's way, ceiling lights, spot outlines, what reflections
## see, and the camera turned to a spot. The Rock 5-piece with the walls on,
## in a practice room unless a test says otherwise.


func _root() -> Node:
	return (Engine.get_main_loop() as SceneTree).root


## A starter kit with the walls on, in a practice room or ("stage") a hall.
func _store(mode: String = "floor") -> KitStore:
	var s := KitStore.new(StarterKits.build("Rock 5-piece"))
	if mode == "stage":
		s.set_setting("environment.mode", "stage")
	s.set_setting("environment.room.enabled", true)
	return s


func _view(env: Dictionary) -> RoomView:
	var rv := RoomView.new()
	rv.apply(env)
	return rv


func _assert_no_room(rv: RoomView, when: String) -> void:
	for s in RoomGeometry.SURFACES:
		assert_true(rv.surface_node(s) == null, "%s: no %s node" % [when, s])
	assert_eq(rv.find_children("*", "VisualInstance3D", true, false).size(), 0, when + ": nothing drawn")
	assert_eq(rv.lights().size(), 0, when + ": no lights")
	assert_eq(rv.spot_count(), 0, when + ": no spots")


func test_walls_off_draws_no_room() -> void:
	var rv := _view(KitDoc.new_doc()["environment"])
	_assert_no_room(rv, "a new kit")
	rv.apply(_store().doc["environment"])
	assert_true(rv.surface_node("left") != null, "setup: the walls on draw the room")
	rv.show_spots([{"corner": "back_left"}])
	rv.apply(KitDoc.new_doc()["environment"])
	_assert_no_room(rv, "walls turned off")
	rv.free()


func test_room_surfaces_match_the_room() -> void:
	for mode in ["floor", "stage"]:
		var env: Dictionary = _store(mode).doc["environment"]
		var rv := _view(env)
		for s in RoomGeometry.SURFACES:
			var tag: String = "%s %s" % [mode, s]
			var mi := rv.surface_node(s)
			assert_true(mi != null and mi.visible, tag + " drawn")
			if mi == null:
				continue
			var size := RoomGeometry.surface_size(env, s)
			var f := RoomGeometry.surface_frame(env, s)
			var box := mi.mesh.get_aabb()
			assert_vec_near(box.size, Vector3(size.x, size.y, 0.0), 1e-4, tag + " size")
			assert_vec_near(mi.transform * box.position, f.origin, 1e-4, tag + " (0, 0) corner on the frame")
			assert_vec_near(mi.transform * box.end, f * Vector3(size.x, size.y, 0.0), 1e-4, tag + " far corner on the frame")
			assert_vec_near(mi.transform.basis.z.normalized(), f.basis.z, 1e-4, tag + " faces into the room")
			assert_eq(mi.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, tag + " casts no shadow")
		assert_eq(rv.find_children("*", "CollisionObject3D", true, false).size(), 0, mode + ": nothing to pick")
		var floor_mat := rv.surface_node("floor").material_override
		var grid := floor_mat.next_pass as ShaderMaterial
		assert_true(grid != null, mode + ": the floor carries a grid")
		if grid != null:
			assert_true(float(grid.get_shader_parameter("line_alpha")) <= 0.15, mode + ": a faint one")
			assert_near(float(grid.get_shader_parameter("spacing")), 0.1, 1e-6, mode + ": every 10 cm")
		rv.free()


## Each of `rv`'s surfaces drawn where `env`'s room has it.
func _assert_drawn(rv: RoomView, env: Dictionary, what: String) -> void:
	for s in RoomGeometry.SURFACES:
		var mi := rv.surface_node(s)
		assert_true(mi != null, "%s: %s drawn" % [what, s])
		if mi == null:
			continue
		var size := RoomGeometry.surface_size(env, s)
		var f := RoomGeometry.surface_frame(env, s)
		var box := mi.mesh.get_aabb()
		assert_vec_near(box.size, Vector3(size.x, size.y, 0.0), 1e-4, "%s: %s's size" % [what, s])
		assert_vec_near(mi.transform * box.position, f.origin, 1e-4, "%s: %s's (0, 0) corner" % [what, s])
		assert_vec_near(mi.transform * box.end, f * Vector3(size.x, size.y, 0.0), 1e-4, "%s: %s's far corner" % [what, s])


## A deck dragged Deck by deck past a side wall widens the hall round it
## (RoomRules.enforce), and its panels go with the walls (KitView): the room
## is drawn again round the hall as it is now (follow, which the app calls
## after every change to the kit's pieces). A piece added or dragged that
## leaves the hall as it was leaves the room as it was drawn.
func test_the_drawn_room_follows_the_hall() -> void:
	var s := KitStore.new()
	s.set_setting("environment.deck_set", "metric")
	s.set_setting("environment.mode", "stage")
	s.set_setting("environment.stage.build", "decks")
	s.set_setting("environment.room.enabled", true)
	var rv := _view(s.doc["environment"])
	var drawn := rv.surface_node("right")
	var stand := s.add_item("snare_stand", KitDoc.floor_placement(0.0, 0.5))
	assert_true(stand != "", "setup: a stand on the stage")
	assert_false(rv.follow(s.doc["environment"]), "a piece added: the room as drawn")
	assert_eq(s.move_floor(PackedStringArray([stand]), 0.3, 0.0), Vector2(0.3, 0.0), "setup: the stand dragged")
	assert_false(rv.follow(s.doc["environment"]), "a piece dragged: the room as drawn")
	assert_true(is_instance_valid(drawn) and rv.surface_node("right") == drawn, "the walls not made again")
	var deck := ""
	for t: Dictionary in s.doc["environment"]["surface"]:
		if t["name"] == "the stage" and Rect2(t["x0"], t["z0"], float(t["x1"]) - float(t["x0"]), float(t["z1"]) - float(t["z0"])).has_point(Vector2(3.0, -2.5)):
			deck = t["id"]
	assert_true(deck != "", "setup: the front-right deck")
	assert_eq(s.move_floor(PackedStringArray([deck]), 4.5, 0.0), Vector2(4.5, 0.0), "setup: the deck to x 7.5, past the right wall")
	var env: Dictionary = s.doc["environment"]
	assert_true(float(env["room"]["width"]) >= 17.0 - 1e-6, "setup: the hall widened round it: %s" % env["room"]["width"])
	assert_true(rv.follow(env), "the hall widened: the room drawn again")
	_assert_drawn(rv, env, "the hall widened")
	assert_true(s.undo(), "setup: undone")
	assert_true(rv.follow(s.doc["environment"]), "the hall narrowed: drawn again")
	_assert_drawn(rv, s.doc["environment"], "undone")
	s.set_setting("environment.room.enabled", false)
	assert_true(rv.follow(s.doc["environment"]), "walls off: drawn again")
	_assert_no_room(rv, "walls off")
	assert_false(rv.follow(s.doc["environment"]), "and left so")
	rv.free()


func test_fading() -> void:
	var s := _store()
	var env: Dictionary = s.doc["environment"]
	var rv := _view(env)
	var eye: Vector3 = BodyDims.for_kit(s.doc, KitWorld.compute(s.doc))["eye"]
	rv.update_fade(eye)
	for surface in RoomGeometry.SURFACES:
		assert_near(rv.opacity(surface), 1.0, 1e-6, "from the drummer's eye, %s shows" % surface)
		assert_true(rv.surface_node(surface).visible, surface)
	var left := RoomGeometry.surface_frame(env, "left")
	var on_left := RoomGeometry.surface_point(env, "left", RoomGeometry.surface_size(env, "left").x * 0.5, 1.2)
	rv.update_fade(on_left - left.basis.z * 1.0)
	assert_eq(rv.opacity("left"), 0.0, "1 m outside the left wall it is gone")
	assert_false(rv.surface_node("left").visible, "and hidden")
	for surface in ["floor", "ceiling", "front", "back", "right"]:
		assert_near(rv.opacity(surface), 1.0, 1e-6, "1 m outside the left wall, %s shows" % surface)
	rv.update_fade(on_left + left.basis.z * 0.2)
	assert_true(rv.opacity("left") > 0.0 and rv.opacity("left") < 1.0, "0.2 m inside, it is fading (%s)" % rv.opacity("left"))
	assert_true(rv.surface_node("left").visible, "and still drawn")
	rv.update_fade(on_left)
	assert_eq(rv.opacity("left"), 0.0, "on its plane it is gone")
	var ceiling_mid := RoomGeometry.surface_point(env, "ceiling", 1.0, 2.0)
	rv.update_fade(ceiling_mid + Vector3.UP)
	assert_eq(rv.opacity("ceiling"), 0.0, "1 m above the ceiling it is gone")
	rv.update_fade(Vector3(0.0, -1.0, -0.5))
	assert_near(rv.opacity("floor"), 1.0, 1e-6, "the floor never fades")
	rv.update_fade(eye)
	assert_near(rv.opacity("left"), 1.0, 1e-6, "back inside, the wall comes back")
	assert_true(rv.surface_node("left").visible)
	rv.free()


## The camera rig set to `yaw` and `pitch` (degrees) at `distance` from its target.
func _orbit_to(rig: CameraRig, yaw: float, pitch: float, distance: float) -> void:
	rig.ortho = false
	rig.yaw = yaw
	rig.pitch = pitch
	rig.distance = distance
	rig.zoom(1.0)


## Each surface the segment from `cam` to `centre` crosses has faded away.
## Returns how many it crosses.
func _assert_clear(rv: RoomView, env: Dictionary, cam: Vector3, centre: Vector3, tag: String) -> int:
	var crossed := 0
	for surface in RoomGeometry.SURFACES:
		var a := RoomGeometry.outside_distance(env, surface, cam)
		var b := RoomGeometry.outside_distance(env, surface, centre)
		if a * b < 0.0:
			crossed += 1
			assert_eq(rv.opacity(surface), 0.0, "%s: the %s is between the camera and the kit" % [tag, surface])
	return crossed


func test_no_preset_view_is_blocked_by_a_wall() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(1600, 900)
	vp.own_world_3d = true
	_root().add_child(vp)
	var rig := CameraRig.new()
	vp.add_child(rig)
	for mode in ["floor", "stage"]:
		var s := _store(mode)
		var env: Dictionary = s.doc["environment"]
		var kv := KitView.new()
		kv.bind(s)
		var box := kv.items_box()
		var centre := box.get_center()
		assert_true(RoomGeometry.bounds(env).has_point(centre), mode + ": setup: the kit is in the room")
		var eye: Vector3 = BodyDims.for_kit(s.doc, KitWorld.compute(s.doc))["eye"]
		var rv := _view(env)
		var crossed := {}
		for preset in ["front", "side", "top", "drummer"]:
			rig.apply_preset(preset, box.grow(DimensionLines.MARGIN) if preset == "top" else box, eye, true)
			var cam := rig.camera().global_position
			rv.update_fade(cam)
			crossed[preset] = _assert_clear(rv, env, cam, centre, "%s %s" % [mode, preset])
		if mode == "floor":
			assert_true(crossed["front"] > 0, "setup: the front view is outside the practice room")
			assert_true(crossed["top"] > 0, "setup: the top view is above the ceiling")
			assert_eq(crossed["drummer"], 0, "the drummer is inside")
		# Out past a corner: both walls are between the camera and the kit.
		_orbit_to(rig, 225.0, -16.0, 30.0 if mode == "stage" else 6.0)
		var corner := rig.camera().global_position
		rv.update_fade(corner)
		assert_true(RoomGeometry.outside_distance(env, "left", corner) > 0.0 and RoomGeometry.outside_distance(env, "front", corner) > 0.0, mode + ": setup: outside the left and front walls")
		_assert_clear(rv, env, corner, centre, mode + " corner")
		assert_eq(rv.opacity("left"), 0.0, mode + " corner: left")
		assert_eq(rv.opacity("front"), 0.0, mode + " corner: front")
		rv.free()
		kv.free()
	vp.free()


func test_material_looks_in_both_levels() -> void:
	for id in AcousticMaterials.MATERIALS:
		var normal := RoomLooks.material(id, false)
		var high := RoomLooks.material(id, true)
		assert_true(normal != null, id + " Normal")
		assert_true(high != null, id + " High")
		assert_true(normal is StandardMaterial3D, id + " Normal is a plain material")
		if normal is StandardMaterial3D:
			assert_true((normal as StandardMaterial3D).albedo_texture == null, id + " Normal has no texture")
	var colours := {
		"brick": Color(0.55, 0.3, 0.22), "wood_panel": Color(0.55, 0.38, 0.22),
		"wood_floor": Color(0.55, 0.38, 0.22), "tiles": Color(0.8, 0.8, 0.78),
	}
	for id in colours:
		assert_true((RoomLooks.material(id, false) as StandardMaterial3D).albedo_color.is_equal_approx(colours[id]), id + " colour")
	var glass := RoomLooks.material("glass", false) as StandardMaterial3D
	assert_near(glass.albedo_color.a, 0.35, 1e-6, "glass is see-through")
	assert_eq(glass.transparency, BaseMaterial3D.TRANSPARENCY_ALPHA)
	for kind in ["brick", "tiles"]:
		var m := RoomLooks.material(kind, true) as StandardMaterial3D
		assert_eq(m.albedo_texture, SurfaceMaps.get_map(kind + "_albedo"), kind + " High shows its pattern")
		assert_eq(m.normal_texture, SurfaceMaps.get_map(kind + "_normal"), kind + " High has its relief")
		assert_true(SurfaceMaps.NAMES.has(kind + "_albedo") and SurfaceMaps.NAMES.has(kind + "_normal"), kind + " maps made with the others")
	assert_true((RoomLooks.material("carpet", true) as StandardMaterial3D).resource_name.begins_with("surface:carpet"), "High carpet")
	assert_true((RoomLooks.material("wood_floor", true) as StandardMaterial3D).albedo_texture == SurfaceMaps.get_map("wood_albedo"), "High wood")
	var curtains := RoomLooks.material("curtains", true) as StandardMaterial3D
	assert_true(curtains.resource_name.begins_with("surface:binding"), "High curtains are woven")
	assert_true(curtains.albedo_color.r > curtains.albedo_color.g * 2.0, "and dark red")
	for id in ["painted_concrete", "plaster", "plasterboard", "acoustic_tiles", "concrete"]:
		assert_true((RoomLooks.material(id, true) as StandardMaterial3D).normal_texture != null, id + " High has a surface")


func test_practice_room_has_ceiling_lights_and_stage_keeps_spots() -> void:
	var env: Dictionary = _store().doc["environment"]
	var rv := _view(env)
	var b := RoomGeometry.bounds(env)
	assert_eq(rv.lights().size(), 2, "two ceiling lights")
	var zs := []
	for l in rv.lights():
		assert_true(l is OmniLight3D, "a ceiling light")
		assert_near(l.position.y, b.end.y - 0.3, 1e-4, "0.3 m under the ceiling")
		assert_near(l.position.x, b.get_center().x, 1e-4, "across the middle")
		zs.append(l.position.z)
	zs.sort()
	if zs.size() == 2:
		assert_near(zs[0], b.position.z + b.size.z / 3.0, 1e-4, "a third along")
		assert_near(zs[1], b.position.z + b.size.z * 2.0 / 3.0, 1e-4, "two thirds along")
	var sv := StageView.new()
	sv.apply(env)
	sv.set_walls(true, "floor")
	assert_false(sv.sun().visible, "the sun is out in a practice room")
	assert_near((sv.get_node("Floor") as Node3D).position.y, -0.002, 1e-6, "the open floor lies under the room's")
	sv.set_walls(false, "floor")
	assert_true(sv.sun().visible, "walls off: the sun is back")
	assert_near((sv.get_node("Floor") as Node3D).position.y, 0.0, 1e-6, "and the open floor")
	var hall: Dictionary = _store("stage").doc["environment"]
	rv.apply(hall)
	assert_eq(rv.lights().size(), 0, "a hall has no room lights")
	sv.apply(hall)
	sv.set_walls(true, "stage")
	assert_eq(sv.spots().size(), 3)
	for spot in sv.spots():
		assert_true(spot.visible, "the stage keeps its spotlights")
	assert_near((sv.get_node("Floor") as Node3D).position.y, -0.002, 1e-6, "under the hall's floor too")
	sv.free()
	rv.free()


func test_spot_outlines_lie_on_their_surfaces() -> void:
	var env: Dictionary = _store().doc["environment"]
	var rv := _view(env)
	var spots := [
		{"surface": "left", "u": 1.5, "v": 1.2, "size": "60x120", "turned": false, "cut": 0.1},
		{"surface": "ceiling", "u": 1.75, "v": 2.0, "size": "60x120", "turned": true, "cut": 0.05},
	]
	rv.show_spots(spots)
	assert_eq(rv.spot_count(), 2)
	for i in spots.size():
		var spot: Dictionary = spots[i]
		var n := rv.get_node("Spots/Spot%d" % i) as MeshInstance3D
		var f := RoomGeometry.surface_frame(env, spot["surface"])
		var off := (n.transform.origin - f.origin).dot(f.basis.z)
		assert_true(off > 0.0 and off <= 0.01, "spot %d within 1 cm of its surface, in front of it (%s)" % [i, off])
		var uv := RoomGeometry.surface_uv(env, spot["surface"], n.transform.origin)
		assert_vec_near(Vector3(uv.x, uv.y, 0), Vector3(spot["u"], spot["v"], 0), 1e-4, "spot %d centred on its place" % i)
		var size := AcousticPanel.panel_size(spot)
		assert_vec_near(n.mesh.get_aabb().size, Vector3(size.x, size.y, 0), 1e-4, "spot %d is the panel's size" % i)
	rv.highlight_spot(1)
	var accent := func(i: int) -> bool:
		var m := (rv.get_node("Spots/Spot%d" % i) as MeshInstance3D).material_override as StandardMaterial3D
		return m.albedo_color.is_equal_approx(UiTheme.ACCENT)
	assert_true(accent.call(1), "the highlighted spot in the accent colour")
	assert_false(accent.call(0), "the other not")
	rv.highlight_spot(-1)
	assert_false(accent.call(1), "highlight off")
	# A trap's spot: its footprint on the floor in its corner.
	rv.show_spots(spots + [{"corner": "front_right"}])
	assert_eq(rv.spot_count(), 3, "both kinds counted")
	var trap := rv.get_node("Spots/Spot2") as MeshInstance3D
	var c := RoomGeometry.corner_frame(env, "front_right")
	var base := RoomPieces.base_height(env, "front_right")
	assert_true(trap.transform.origin.y > base and trap.transform.origin.y <= base + 0.01, "within 1 cm above what the trap stands on")
	assert_near(Vector2(trap.transform.origin.x, trap.transform.origin.z).distance_to(Vector2(c.origin.x, c.origin.z)), 0.0, 1e-4, "in its corner")
	var foot := trap.mesh.get_aabb()
	assert_near(foot.size.x, BassTrap.LEG, 1e-4, "a leg along one wall")
	assert_near(foot.size.z, BassTrap.LEG, 1e-4, "and along the other")
	assert_true(RoomGeometry.bounds(env).grow(1e-4).has_point(trap.transform * foot.get_center()), "inside the room")
	rv.show_spots([])
	assert_eq(rv.spot_count(), 0)
	rv.free()


func test_look_at_spot_puts_the_camera_inside() -> void:
	var env: Dictionary = _store().doc["environment"]
	var b := RoomGeometry.bounds(env)
	var rig := CameraRig.new()
	for surface in ["left", "ceiling"]:
		var f := RoomGeometry.surface_frame(env, surface)
		var point := RoomGeometry.surface_point(env, surface, 2.0, 1.4)
		rig.look_at_spot(point, f.basis.z, 2.0, true)
		var cam := rig.camera().transform
		assert_true(b.has_point(cam.origin), "%s: the camera is inside (%s)" % [surface, cam.origin])
		assert_near(cam.origin.distance_to(point), 2.0, 1e-3, surface + ": 2 m from the spot")
		var facing := (-cam.basis.z).dot((point - cam.origin).normalized())
		assert_true(facing > 0.99, "%s: facing the spot (%s)" % [surface, facing])
	rig.free()


## After Show, the first orbit carries on from where the camera looks: from
## a ceiling spot (looking straight up) or a wall's (level), outside the
## orbit's usual range, it doesn't snap the view. Within the range it is as
## before.
func test_orbit_after_show_carries_on_without_a_snap() -> void:
	var env: Dictionary = _store().doc["environment"]
	var rig := CameraRig.new()
	var up := RoomPanel.spot_view(env, {"surface": "ceiling", "u": 1.0, "v": 1.0})
	rig.look_at_spot(up["point"], up["normal"], up["distance"], true)
	assert_near(rig.pitch, 90.0, 1e-3, "looking up at the ceiling spot")
	rig.orbit(Vector2(0, -10))
	assert_near(rig.pitch, 90.0, 1e-3, "it goes no further up than it was")
	var at := rig.camera().transform.origin
	rig.orbit(Vector2(0, 2))
	assert_near(rig.pitch, 89.4, 1e-3, "a small drag turns it a little")
	var moved := rig.camera().transform.origin.distance_to(at)
	assert_true(moved < 0.05, "and the camera barely moves (%.3f m)" % moved)
	rig.orbit(Vector2(0, 400))
	assert_near(rig.pitch, 89.4 - 120.0, 1e-3, "down into the usual range")
	rig.orbit(Vector2(0, -400))
	assert_near(rig.pitch, -2.0, 1e-3, "and kept in it")
	var wall := RoomPanel.spot_view(env, {"surface": "left", "u": 1.0, "v": 1.2})
	rig.look_at_spot(wall["point"], wall["normal"], wall["distance"], true)
	assert_near(rig.pitch, 0.0, 1e-3)
	rig.orbit(Vector2(0, 1))
	assert_near(rig.pitch, -0.3, 1e-3, "a wall spot's level view goes on from level")
	rig.apply_preset("top", AABB(Vector3(-1, 0, -1), Vector3(2, 1, 2)), Vector3.ZERO, true)
	rig.orbit(Vector2(0, 1))
	assert_near(rig.pitch, -89.5, 1e-3, "the top view's first orbit as before")
	rig.free()


## A bass trap goes, and can't be picked, while both walls of its corner are
## faded out of the camera's way: a floor-to-ceiling trap would block a view
## from that corner. With one of them back it shows.
func test_traps_go_with_both_their_walls() -> void:
	var s := _store()
	var env: Dictionary = s.doc["environment"]
	var trap := s.add_item("bass_trap", KitDoc.corner_placement("front_left"))
	var other := s.add_item("bass_trap", KitDoc.corner_placement("back_right"))
	assert_true(trap != "" and other != "", "setup: traps in")
	var kv := KitView.new()
	kv.bind(s)
	var rv := _view(env)
	# Out past the front left corner.
	var corner := RoomGeometry.corner_frame(env, "front_left")
	rv.update_fade(corner.origin + (-corner.basis.x - corner.basis.z) * 1.5 + Vector3.UP * 1.2)
	assert_eq(rv.faded_surfaces(), {"front": true, "left": true}, "setup: both its walls are faded")
	kv.set_faded_surfaces(rv.faded_surfaces())
	assert_false(kv.node_for(trap).visible, "the trap goes with them")
	assert_eq(kv.node_for(trap).process_mode, Node.PROCESS_MODE_DISABLED, "and can't be picked")
	assert_true(kv.node_for(other).visible, "a trap in another corner stays")
	kv.set_faded_surfaces({"front": true})
	assert_true(kv.node_for(trap).visible, "one wall back: it shows")
	assert_eq(kv.node_for(trap).process_mode, Node.PROCESS_MODE_INHERIT)
	rv.free()
	kv.free()


func test_reflections_see_the_whole_room() -> void:
	var s := _store()
	s.set_setting("environment.room.materials.left", "glass")
	var env: Dictionary = s.doc["environment"]
	var r := ReflectionRig.new()
	r.set_surroundings("floor", [] as Array[Vector3], env)
	assert_eq(r.panel_count(), 8, "six surfaces and a glare disc at each ceiling light")
	var surfaces := 0
	for mi in r.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		assert_eq(m.layers, 1 << (ReflectionRig.PROBE_LAYER - 1), m.name + " only the probe sees it")
		assert_eq(m.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, m.name)
		assert_eq(m.gi_mode, GeometryInstance3D.GI_MODE_DISABLED, m.name)
		if m.mesh is QuadMesh:
			surfaces += 1
			assert_eq((m.material_override as BaseMaterial3D).transparency, BaseMaterial3D.TRANSPARENCY_DISABLED, m.name + " opaque, glass too")
			assert_eq(m.transparency, 0.0, m.name + " never faded")
	assert_eq(surfaces, 6)
	r.set_surroundings("stage", [Vector3(-3, 5, -4), Vector3(3, 5, -4), Vector3(0.6, 5.6, 3.5)] as Array[Vector3], _store("stage").doc["environment"])
	assert_eq(r.panel_count(), 9, "a hall keeps a glare disc at each spot")
	r.set_surroundings("floor", [] as Array[Vector3], KitDoc.new_doc()["environment"])
	assert_eq(r.panel_count(), 4, "walls off: today's light panels")
	r.free()


func test_start_arguments_go_through_the_kit_rules() -> void:
	var main: GDScript = load("res://src/main.gd")
	var s := KitStore.new(StarterKits.build("Rock 5-piece"))
	main.apply_start_args(s, {"stage": true, "walls": true})
	var env: Dictionary = s.doc["environment"]
	assert_eq(env["mode"], "stage")
	assert_true(RoomGeometry.enabled(env), "--walls turns the walls on")
	assert_vec_near(RoomGeometry.size(env), Vector3(RoomRules.HALL["width"], RoomRules.HALL["height"], RoomRules.HALL["length"]), 1e-6, "--stage brings its hall")
	assert_false(s.can_undo(), "the run starts there")
	var t := KitStore.new(StarterKits.build("Rock 5-piece"))
	main.apply_start_args(t, {"stage": true, "walls": "tips"})
	var tips: Array = RoomAnalysis.compute(s.doc, KitWorld.compute(s.doc))["tips"].filter(func(tip: Dictionary) -> bool: return not tip["add"].is_empty())
	assert_true(tips.size() >= 2, "setup: the hall has tips")
	var added: Array = t.doc["items"].filter(func(it: Dictionary) -> bool: return RoomPieces.is_room_piece(it))
	assert_eq(added.size(), 2, "--walls=tips adds the first two tips' pieces")
	for i in mini(2, added.size()):
		assert_eq(added[i]["type"], tips[i]["add"]["type"])
		assert_eq(added[i]["placement"], tips[i]["add"]["placement"])
	var plain := KitStore.new(StarterKits.build("Rock 5-piece"))
	var before := plain.doc.duplicate(true)
	main.apply_start_args(plain, {})
	assert_eq(plain.doc, before, "no arguments, no change")


## A panel belongs to its surface: when the surface fades away it goes too,
## and can't be picked, so it never stands between the camera and the kit.
func test_panels_go_with_their_faded_surface() -> void:
	var s := _store()
	var env: Dictionary = s.doc["environment"]
	var panel := s.add_item("wall_panel", KitDoc.surface_placement("front", 1.75, 1.2))
	var on_left := s.add_item("wall_panel", KitDoc.surface_placement("left", 1.0, 1.2))
	assert_true(panel != "" and on_left != "", "setup: panels hung")
	var kv := KitView.new()
	kv.bind(s)
	var rv := _view(env)
	var front := RoomGeometry.surface_frame(env, "front")
	rv.update_fade(RoomGeometry.surface_point(env, "front", 1.75, 1.5) - front.basis.z * 2.0)
	assert_eq(rv.faded_surfaces(), {"front": true}, "outside the front wall, only it is gone")
	kv.set_faded_surfaces(rv.faded_surfaces())
	assert_false(kv.node_for(panel).visible, "its panel goes with it")
	assert_eq(kv.node_for(panel).process_mode, Node.PROCESS_MODE_DISABLED, "and can't be picked")
	assert_true(kv.node_for(on_left).visible, "a panel on another wall stays")
	assert_eq(kv.node_for(on_left).process_mode, Node.PROCESS_MODE_INHERIT)
	var snare := ""
	for it in s.doc["items"]:
		if it["type"] == "snare_drum":
			snare = it["id"]
	assert_true(kv.node_for(snare).visible, "the kit stays")
	s.move_floor(PackedStringArray([snare]), 0.05, 0.0)
	assert_false(kv.node_for(panel).visible, "still gone after the kit changes")
	rv.update_fade(Vector3(0, 1.2, 0))
	kv.set_faded_surfaces(rv.faded_surfaces())
	assert_true(kv.node_for(panel).visible, "back inside, the panel is back")
	assert_eq(kv.node_for(panel).process_mode, Node.PROCESS_MODE_INHERIT)
	rv.free()
	kv.free()



## A box drag round the kit leaves a faded panel alone, as a click does: in
## the front view of the --walls=tips room the front wall's panel lies across
## the kit.
func test_box_select_skips_faded_panels() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(1600, 900)
	vp.own_world_3d = true
	_root().add_child(vp)
	var rig := CameraRig.new()
	vp.add_child(rig)
	var s := KitStore.new(StarterKits.build("Rock 5-piece"))
	(load("res://src/main.gd") as GDScript).apply_start_args(s, {"walls": "tips"})
	var env: Dictionary = s.doc["environment"]
	var panels := PackedStringArray()
	for it in s.doc["items"]:
		if RoomPieces.is_room_piece(it) and it["placement"].get("surface", "") == "front":
			panels.append(it["id"])
	assert_eq(panels.size(), 1, "setup: the tips hang a panel on the front wall")
	var kv := KitView.new()
	kv.bind(s)
	vp.add_child(kv)
	rig.apply_preset("front", kv.items_box(), BodyDims.for_kit(s.doc, KitWorld.compute(s.doc))["eye"], true)
	_orbit_to(rig, rig.yaw, rig.pitch, 6.0)  # stepped back, the panel is in front of the kit
	var cam := rig.camera()
	var rv := _view(env)
	rv.update_fade(cam.global_position)
	assert_true(rv.faded_surfaces().has("front"), "setup: the front view is outside the front wall")
	# A drag round the kit on screen: its bounds' corners, a little grown.
	var box := kv.items_box()
	var round_kit := Rect2(cam.unproject_position(box.position), Vector2.ZERO)
	for i in 8:
		round_kit = round_kit.expand(cam.unproject_position(box.get_endpoint(i)))
	round_kit = round_kit.grow(10.0)
	var kit := PackedStringArray()
	for it in s.doc["items"]:
		if not RoomPieces.is_room_piece(it):
			kit.append(it["id"])
	var inter := Interaction.new()
	inter.store = s
	inter.kit_view = kv
	inter.rig = rig
	inter.viewport = vp
	inter._box = Panel.new()
	var on_panel := cam.unproject_position(MeshKit.aabb_of_node(kv.node_for(panels[0])).get_center())
	assert_eq(inter.item_at(on_panel), panels[0], "setup: with the wall drawn, a click picks the panel")
	inter._box_select(round_kit)
	assert_true(inter.selection.has(panels[0]), "setup: and it is in the box")
	kv.set_faded_surfaces(rv.faded_surfaces())
	assert_true(inter.item_at(on_panel) != panels[0], "a click goes through a faded panel")
	inter.select(PackedStringArray())
	inter._box_select(round_kit)
	assert_false(inter.selection.has(panels[0]), "a faded panel is not box-selected")
	assert_eq(inter.selection, kit, "the kit is")
	inter._box.free()
	inter.free()
	rv.free()
	vp.free()
