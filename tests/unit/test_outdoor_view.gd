extends TestCase
## The stage in 3D, indoors and out. The decks are the stage, so StageView
## draws no stage box: it hangs the skirt down the decks' exposed edges and
## the gold marker along the stage's front edge, both from environment.surface.
## Outdoors it lays a grass field with a tarmac pad under the stage, under a
## night sky with a little moonlight, or today's day sky and sun.


func _stage(mode := "stage") -> KitStore:
	var s := KitStore.new()
	s.set_setting("environment.deck_set", "metric")
	s.set_setting("environment.mode", mode)
	return s


func _view(s: KitStore) -> StageView:
	var sv := StageView.new()
	sv.apply(s.doc["environment"])
	return sv


## A top of "the stage" standing on the ground.
func _top(x0: float, z0: float, x1: float, z1: float, y: float, stand := true) -> Dictionary:
	return StageSurface._top(x0, z0, x1, z1, y, 0.0, "the stage", "", stand)


func _length(runs: Array) -> float:
	var total := 0.0
	for r: Dictionary in runs:
		total += (r["a"] as Vector2).distance_to(r["b"])
	return total


func _mesh(sv: StageView, node: String) -> MeshInstance3D:
	return sv.get_node_or_null(node) as MeshInstance3D


## `mi`'s box in StageView's space (it is StageView's own child).
func _box(mi: MeshInstance3D) -> AABB:
	return mi.transform * mi.get_aabb()


func _sun_state(sv: StageView) -> Array:
	var l := sv.sun()
	return [l.visible, l.light_energy, l.light_color, l.rotation_degrees, l.shadow_enabled]


## The colours of the sky `sv` shows and reflects (each view has its own).
func _sky(sv: StageView) -> Array:
	var m := sv.environment().sky.sky_material as ProceduralSkyMaterial
	return [m.sky_top_color, m.sky_horizon_color, m.ground_horizon_color, m.ground_bottom_color, m.sun_angle_max]


func test_built_stage_draws_no_box() -> void:
	var s := _stage()
	var sv := _view(s)
	for mi in sv.find_children("*", "MeshInstance3D", true, false):
		var size := (mi as MeshInstance3D).get_aabb().size
		assert_false(size.is_equal_approx(Vector3(8, 0.04, 6)), "no deck box: %s" % mi.name)
		assert_false(size.is_equal_approx(Vector3(7.98, 0.56, 5.98)), "no cloth body: %s" % mi.name)
	assert_eq(sv.get_node("Stage").get_child_count(), 0, "no riser box on a stage")
	var edge := _mesh(sv, "StageFrontEdge")
	assert_true(edge != null and edge.visible and edge.mesh != null, "the front edge's marker")
	if edge == null or edge.mesh == null:
		sv.free()
		return
	var runs: Array = sv.front_edge_runs()
	assert_near(_length(runs), 8.0, 1e-6, "along the whole front edge")
	for r: Dictionary in runs:
		assert_near((r["a"] as Vector2).y, -3.0, 1e-6, "at z -3")
		assert_near((r["b"] as Vector2).y, -3.0, 1e-6)
	var box := _box(edge)
	assert_near(box.size.x, 8.0, 1e-4, "8 m of marker")
	assert_near(box.position.x, -4.0, 1e-4)
	assert_near(box.position.z, -3.0 + 0.005, 1e-4, "just inside the front edge, as today's")
	assert_near(box.end.z, -3.0 + 0.035, 1e-4)
	assert_near(box.end.y, 0.6 + 0.008, 1e-4, "standing proud of the top, as today's")
	assert_eq(sv.get_node("OutdoorGround").visible, false, "no grass indoors")
	assert_eq(sv.get_node("OutdoorPad").visible, false)
	sv.free()


func test_skirt_runs_round_the_exposed_edges() -> void:
	var s := _stage()
	var sv := _view(s)
	var skirt := _mesh(sv, "StageSkirt")
	assert_true(skirt != null and skirt.visible and skirt.mesh != null, "a skirt indoors")
	assert_near(_length(sv.skirt_runs()), 28.0, 1e-6, "round the 8 x 6 m stage")
	if skirt != null and skirt.mesh != null:
		var box := _box(skirt)
		assert_near(box.position.y, 0.0, 1e-6, "from the ground")
		assert_near(box.end.y, 0.6, 1e-6, "to the top")
		assert_true(box.position.x < -4.0 and box.position.x > -4.01, "just outside the edge: %s" % box)
	for r: Dictionary in sv.skirt_runs():
		assert_near(float(r["y0"]), 0.0, 1e-6)
		assert_near(float(r["y1"]), 0.6, 1e-6)
	s.set_setting("environment.riser.enabled", true)
	s.set_setting("environment.riser.width", 2.0)
	s.set_setting("environment.riser.depth", 2.0)
	sv.apply(s.doc["environment"])
	assert_near(_length(sv.skirt_runs()), 36.0, 1e-6, "and round the 2 x 2 m riser")
	var on_riser: Array = sv.skirt_runs().filter(func(r: Dictionary) -> bool: return float(r["y0"]) > 0.5)
	assert_near(_length(on_riser), 8.0, 1e-6, "the riser's skirt stands on the stage")
	for r: Dictionary in on_riser:
		assert_near(float(r["y0"]), 0.6, 1e-6, "from the stage's top")
		assert_near(float(r["y1"]), 1.0, 1e-6, "to the riser's")
	assert_near(_length(sv.front_edge_runs()), 8.0, 1e-6, "the riser has no front-edge marker")
	s.set_setting("environment.riser.enabled", false)
	s.set_setting("environment.stage.wings", true)
	sv.apply(s.doc["environment"])
	# Each 2 x 2 m wing is flush with 2 m of the stage's side: those 4 m of
	# the stage's edge go, and each wing has 6 m of its own.
	assert_near(_length(sv.skirt_runs()), 28.0 - 4.0 + 12.0, 1e-6, "a flush wing hides the stage's edge behind it")
	assert_near(_length(sv.front_edge_runs()), 8.0, 1e-6, "the marker stays on the stage's own front")
	s.set_setting("environment.stage.skirt", false)
	sv.apply(s.doc["environment"])
	skirt = _mesh(sv, "StageSkirt")
	assert_true(skirt == null or (not skirt.visible and skirt.mesh == null), "no skirt with the switch off")
	assert_eq(sv.skirt_runs(), [], "nothing drawn")
	assert_near(_length(sv.front_edge_runs()), 8.0, 1e-6, "the marker stays")
	sv.free()


## An edge is exposed unless another standing top within 1 mm of its height
## covers that stretch of it flush (or runs under it): only the stretch it
## covers goes. A top meeting another only at a corner covers none of it.
func test_exposed_edges_by_the_rule() -> void:
	var a := _top(0, 0, 2, 1, 0.6)
	var length := func(tops: Array) -> float: return _length(StageEdges.merged(StageEdges.exposed_edges(tops)))
	assert_near(length.call([a]), 6.0, 1e-9, "a lone 2 x 1 m top")
	assert_near(length.call([a, _top(2, 0, 3, 1, 0.6)]), 8.0, 1e-9, "flush beside it at its height: their shared metre goes")
	assert_near(length.call([a, _top(2, 0, 3, 1, 0.6005)]), 8.0, 1e-9, "half a millimetre higher is the same level")
	assert_near(length.call([a, _top(2, 0, 3, 1, 0.602)]), 10.0, 1e-9, "2 mm higher is not")
	assert_near(length.call([a, _top(2, 0, 3, 1, 0.6, false)]), 6.0, 1e-9, "what nothing stands on has no skirt and hides none")
	assert_near(length.call([a, _top(1, 1, 3, 2, 0.6)]), 6.0 + 6.0 - 2.0, 1e-9, "half of its back edge covered: only that half goes")
	assert_near(length.call([a, _top(2, 1, 3, 2, 0.6)]), 6.0 + 4.0, 1e-9, "meeting at a corner covers nothing")
	var runs := StageEdges.merged(StageEdges.exposed_edges([a, _top(2, 0, 3, 1, 0.6)]))
	var front: Array = runs.filter(func(r: Dictionary) -> bool: return r["out"] == Vector2(0, -1))
	assert_eq(front.size(), 1, "the front runs on as one")
	assert_near(_length(front), 3.0, 1e-9)


## An imperial deck's size is single precision (an 8 ft edge is 2.43840003 m):
## its decks still meet flush.
func test_imperial_decks_meet_flush() -> void:
	var s := KitStore.new()
	s.set_setting("environment.mode", "stage")
	assert_eq(s.doc["environment"]["deck_set"], "imperial", "setup: a kit in inches")
	var sv := _view(s)
	assert_near(_length(sv.skirt_runs()), 2.0 * (7.3152 + 6.096), 1e-5, "round the 24 x 20 ft stage")
	assert_eq(sv.skirt_runs().size(), 4, "one run a side")
	assert_near(_length(sv.front_edge_runs()), 7.3152, 1e-5, "and its front")
	sv.free()


## Deck by deck, the marker runs only along the stage's front: with the
## front-left deck taken away, the deck behind it is not the front.
func test_front_edge_follows_the_decks() -> void:
	var s := _stage()
	s.set_setting("environment.stage.build", "decks")
	var corner := ""
	for it: Dictionary in s.doc["items"]:
		var p: Dictionary = it["placement"]
		if it["type"] == "stage_deck" and is_equal_approx(p["x"], -3.0) and is_equal_approx(p["z"], -2.5):
			corner = it["id"]
	assert_true(corner != "", "setup: a 2 x 1 m deck in the front-left corner")
	s.remove(PackedStringArray([corner]))
	var sv := _view(s)
	assert_near(_length(sv.front_edge_runs()), 6.0, 1e-6, "the front is 6 m now")
	for r: Dictionary in sv.front_edge_runs():
		assert_true((r["a"] as Vector2).x >= -2.0 - 1e-6 and (r["b"] as Vector2).x >= -2.0 - 1e-6, "not along the notch")
	assert_near(_length(sv.skirt_runs()), 28.0, 1e-6, "the skirt goes round the notch")
	sv.free()


## The skirt and the marker are made again only for a new surface: a drum
## added leaves them be, a deck moved (Deck by deck) moves them.
func test_edges_rebuild_only_when_the_surface_changes() -> void:
	var s := _stage()
	s.set_setting("environment.stage.build", "decks")
	var sv := _view(s)
	var skirt := (sv.get_node("StageSkirt") as MeshInstance3D).mesh
	var edge := (sv.get_node("StageFrontEdge") as MeshInstance3D).mesh
	sv.apply(s.doc["environment"])
	s.add_item("throne", KitDoc.floor_placement(0, 1.0))
	sv.follow_surface(s.doc["environment"])
	sv.apply(s.doc["environment"])
	assert_true(is_same((sv.get_node("StageSkirt") as MeshInstance3D).mesh, skirt), "the same skirt")
	assert_true(is_same((sv.get_node("StageFrontEdge") as MeshInstance3D).mesh, edge), "the same marker")
	var front := ""
	for it: Dictionary in s.doc["items"]:
		var p: Dictionary = it["placement"]
		if it["type"] == "stage_deck" and is_equal_approx(p["x"], 3.0) and is_equal_approx(p["z"], -2.5):
			front = it["id"]
	assert_true(front != "", "setup: the front-right deck")
	s.move_floor(PackedStringArray([front]), 0.0, -1.0)
	sv.follow_surface(s.doc["environment"])
	assert_false(is_same((sv.get_node("StageSkirt") as MeshInstance3D).mesh, skirt), "a deck moved: the skirt follows")
	assert_near(_length(sv.front_edge_runs()), 2.0, 1e-6, "the marker runs along the deck out in front")
	# The notch it left keeps the stage's 28 m; the deck has 6 m of its own.
	assert_near(_length(sv.skirt_runs()), 28.0 + 6.0, 1e-6, "and the skirt round it")
	sv.free()


func test_outdoor_has_grass_and_a_night_sky() -> void:
	var s := _stage("outdoor")
	var env: Dictionary = s.doc["environment"]
	assert_eq(env["outdoor"]["time"], "night", "setup: Night to start")
	var sv := _view(s)
	var ground := _mesh(sv, "OutdoorGround")
	var pad := _mesh(sv, "OutdoorPad")
	assert_true(ground.visible and pad.visible, "grass and a pad outdoors")
	assert_eq((ground.mesh as PlaneMesh).size, Vector2(400, 400), "a 400 x 400 m field")
	var outline := StageSurface.outline(env)
	var box := _box(pad)
	assert_near(box.position.x, outline.position.x - 2.0, 1e-4, "the pad reaches 2 m past the stage's outline")
	assert_near(box.position.z, outline.position.z - 2.0, 1e-4)
	assert_near(box.end.x, outline.end.x + 2.0, 1e-4)
	assert_near(box.end.z, outline.end.z + 2.0, 1e-4)
	assert_near(box.position.y, 0.0, 1e-6, "where the decks stand")
	assert_true(ground.position.y < 0.0 and ground.position.y > -0.01, "the grass a hair under it: %s" % ground.position.y)
	assert_false(sv.get_node("Floor").visible, "no studio floor")
	assert_false(sv.get_node("ScaleMarker").visible)
	assert_false(_mesh(sv, "StageSkirt").visible, "no skirt outdoors to start")
	assert_near(_length(sv.front_edge_runs()), 8.0, 1e-6, "the front edge's marker")
	var moon := sv.sun()
	assert_true(moon.visible, "moonlight")
	assert_true(moon.light_energy <= 0.1, "a little: %s" % moon.light_energy)
	assert_true(moon.light_color.b > moon.light_color.r, "cool: %s" % moon.light_color)
	var e := sv.environment()
	assert_eq(e.background_mode, Environment.BG_SKY, "the sky shows")
	var night := e.sky.sky_material as ProceduralSkyMaterial
	assert_true(night.sky_top_color.get_luminance() < 0.03, "a dark sky: %s" % night.sky_top_color)
	assert_true(e.ambient_light_energy <= 0.3, "low ambient light: %s" % e.ambient_light_energy)
	# The Walls switch changes nothing outdoors.
	var lit := [_sun_state(sv), e.ambient_light_energy, e.ambient_light_color, e.sky.sky_material, ground.visible, (sv.get_node("Floor") as Node3D).position.y]
	sv.set_walls(true, "outdoor")
	assert_eq([_sun_state(sv), e.ambient_light_energy, e.ambient_light_color, e.sky.sky_material, ground.visible, (sv.get_node("Floor") as Node3D).position.y], lit, "the walls switch has no effect outdoors")
	sv.set_walls(false, "outdoor")
	# Day: today's day sky and sun, as the Floor has them.
	s.set_setting("environment.outdoor.time", "day")
	sv.apply(s.doc["environment"])
	var floor_view := StageView.new()
	floor_view.apply(KitDoc.new_doc()["environment"])
	assert_eq(_sun_state(sv), _sun_state(floor_view), "the Floor's day sun")
	assert_eq(_sky(sv), _sky(floor_view), "and its day sky")
	assert_eq(e.background_mode, Environment.BG_SKY)
	assert_true(ground.visible and pad.visible, "the field by day")
	floor_view.free()
	s.set_setting("environment.mode", "floor")
	sv.apply(s.doc["environment"])
	assert_false(ground.visible or pad.visible, "no field on the Floor")
	assert_true(sv.get_node("Floor").visible, "the Floor is back")
	sv.free()


## With no stage tops outdoors there is no pad.
func test_no_pad_without_a_stage() -> void:
	var s := _stage("outdoor")
	s.set_setting("environment.stage.build", "decks")
	var stage := PackedStringArray()
	for it: Dictionary in s.doc["items"]:
		if Setting.is_stage_type(it["type"]):
			stage.append(it["id"])
	s.remove(stage)
	assert_eq(s.doc["environment"]["surface"], [], "setup: nothing of the stage left")
	var sv := _view(s)
	assert_true(sv.get_node("OutdoorGround").visible, "the field")
	assert_false(sv.get_node("OutdoorPad").visible, "and no pad")
	assert_eq(sv.front_edge_runs(), [], "nor a front edge")
	sv.free()


func test_grass_and_tarmac_in_high_detail() -> void:
	var s := _stage("outdoor")
	var sv := _view(s)
	var grass := _mesh(sv, "OutdoorGround").material_override as StandardMaterial3D
	var tarmac := _mesh(sv, "OutdoorPad").material_override as StandardMaterial3D
	assert_true(grass != null and tarmac != null, "plain colours in Normal")
	assert_false(grass.normal_enabled or tarmac.normal_enabled, "no maps in Normal")
	assert_true(grass.albedo_color.g > grass.albedo_color.r and grass.albedo_color.g > grass.albedo_color.b, "green grass: %s" % grass.albedo_color)
	Detail.set_level("high")
	sv.apply(s.doc["environment"])
	assert_true(_mesh(sv, "OutdoorGround").material_override == Pbr.surface("grass"), "grass in High")
	assert_true(_mesh(sv, "OutdoorPad").material_override == Pbr.surface("tarmac"), "tarmac in High")
	assert_true(Pbr.surface("grass").normal_enabled and Pbr.surface("tarmac").normal_enabled, "with their maps")
	Detail.set_level("normal")
	sv.free()


## Outdoors metal reflects the sky as on the Floor, not the dark hall, and
## the reflections keep the stage's glare disc at each spot.
func test_outdoors_reflects_its_sky() -> void:
	Detail.set_level("high")
	var s := _stage("outdoor")
	var sv := _view(s)
	var e := sv.environment()
	assert_eq(e.reflected_light_source, Environment.REFLECTION_SOURCE_SKY)
	var night := _sky(sv)
	var hall := StageView.new()
	hall.apply({"mode": "stage"})
	var floor_view := StageView.new()
	floor_view.apply({"mode": "floor"})
	assert_false(night == _sky(hall), "the night sky, not the hall")
	assert_false(night == _sky(floor_view), "nor the day's")
	s.set_setting("environment.outdoor.time", "day")
	sv.apply(s.doc["environment"])
	assert_eq(_sky(sv), _sky(floor_view), "by day the Floor's sky")
	hall.free()
	floor_view.free()
	var r := ReflectionRig.new()
	r.set_surroundings("outdoor", sv.spot_positions(), s.doc["environment"])
	assert_eq(r.panel_count(), 3, "a glare disc at each spot, as on the Stage")
	r.set_surroundings("stage", sv.spot_positions(), _stage().doc["environment"])
	assert_eq(r.panel_count(), 3)
	r.free()
	Detail.set_level("normal")
	sv.free()


func test_spotlights_stay_until_there_are_lights() -> void:
	var sv := StageView.new()
	for mode in ["stage", "outdoor"]:
		var s := _stage(mode)
		for time in ["night", "day"]:
			s.set_setting("environment.outdoor.time", time)
			sv.apply(s.doc["environment"])
			sv.set_walls(Setting.walls(s.doc["environment"]), mode)
			assert_eq(sv.spots().size(), 3)
			assert_true(sv.spots().all(func(l: SpotLight3D) -> bool: return l.visible), "the three spotlights on the %s by %s" % [mode, time])
	sv.apply(KitDoc.new_doc()["environment"])
	sv.set_walls(false, "floor")
	assert_true(sv.spots().all(func(l: SpotLight3D) -> bool: return not l.visible), "none on the Floor")
	sv.free()


## The shot flags set the kit up through its rules, so sync lays the stage
## out, and the run starts there.
func test_shot_flags_set_the_stage_up() -> void:
	var main: GDScript = load("res://src/main.gd")
	var s := KitStore.new(StarterKits.build("Rock 5-piece"))
	main.apply_start_args(s, {"outdoor": true, "day": true, "canopy": true, "wings": true})
	var env: Dictionary = s.doc["environment"]
	assert_eq(env["mode"], "outdoor")
	assert_eq(env["outdoor"]["time"], "day")
	assert_true(env["stage"]["canopy"] and env["stage"]["wings"], "canopy and wings")
	var types := {}
	for it: Dictionary in s.doc["items"]:
		types[it["type"]] = true
	assert_true(types.has("roof_canopy") and types.has("pa_wing") and types.has("stage_deck"), "laid out: %s" % [types.keys()])
	assert_eq(env["surface"], StageSurface.tops(s.doc), "the surface in step")
	assert_false(s.can_undo(), "the run starts there")
	var t := KitStore.new(StarterKits.build("Rock 5-piece"))
	main.apply_start_args(t, {"stage": true, "build": "decks"})
	assert_eq(t.doc["environment"]["mode"], "stage")
	assert_eq(t.doc["environment"]["stage"]["build"], "decks", "Deck by deck")
	assert_true(t.doc["items"].any(func(it: Dictionary) -> bool: return it["type"] == "stage_deck"), "with the stage's decks")
	assert_false(t.can_undo())
