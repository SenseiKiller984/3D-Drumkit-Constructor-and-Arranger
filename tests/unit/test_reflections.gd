extends TestCase
## High detail reflections: a probe around the kit that refreshes once the kit
## stops changing, surroundings only the probe sees, and a dark hall on stage.

const DAY_TOP := Color(0.36, 0.39, 0.45)


func _rig() -> ReflectionRig:
	var r := ReflectionRig.new()
	get_root().add_child(r)
	return r


func get_root() -> Node:
	return (Engine.get_main_loop() as SceneTree).root


func test_probe_fits_kit_with_margin() -> void:
	var r := _rig()
	r.fit(AABB(Vector3(-0.5, 0, -0.5), Vector3.ONE))
	assert_vec_near(r.probe.size, Vector3(4, 3, 4), 1e-5, "small kits get the minimum across, a metre over and under")
	r.fit(AABB(Vector3(-0.2, 0, -0.2), Vector3(0.4, 0.2, 0.4)))
	assert_vec_near(r.probe.size, Vector3(4, 2.5, 4), 1e-5, "and at least 2.5 m tall")
	r.fit(AABB(Vector3(-0.5, 0, -0.5), Vector3.ONE))
	assert_vec_near(r.probe.global_position, Vector3(0, 0.5, 0), 1e-5, "centred on the kit")
	r.fit(AABB(Vector3(-2, 0, -1.5), Vector3(4, 3, 3)))
	assert_vec_near(r.probe.size, Vector3(6, 5, 5), 1e-5, "a metre of margin on every side")
	r.free()


func test_refresh_is_debounced_and_pulses_once() -> void:
	var r := _rig()
	r.set_enabled(true)
	for i in 3:
		r.request_refresh()
		r._process(0.03)
	assert_true(r.is_refresh_pending(), "waits while the kit keeps changing")
	assert_eq(r.probe.update_mode, ReflectionProbe.UPDATE_ONCE)
	var always := 0
	for i in 8:
		r._process(0.05)
		if r.probe.update_mode == ReflectionProbe.UPDATE_ALWAYS:
			always += 1
	assert_eq(always, 1, "one frame of re-rendering")
	assert_eq(r.probe.update_mode, ReflectionProbe.UPDATE_ONCE)
	assert_false(r.is_refresh_pending())
	r.free()


func test_live_keeps_updating() -> void:
	var r := _rig()
	r.set_enabled(true)
	r.set_live(true)
	assert_eq(r.probe.update_mode, ReflectionProbe.UPDATE_ALWAYS)
	r.request_refresh()
	for i in 10:
		r._process(0.05)
		assert_eq(r.probe.update_mode, ReflectionProbe.UPDATE_ALWAYS, "live stays live")
	r.set_live(false)
	assert_eq(r.probe.update_mode, ReflectionProbe.UPDATE_ONCE)
	r.free()


func _probe_only(r: ReflectionRig) -> bool:
	var ok := true
	for mi in r.find_children("*", "MeshInstance3D", true, false):
		ok = ok and (mi as MeshInstance3D).layers == 1 << (ReflectionRig.PROBE_LAYER - 1)
		ok = ok and (mi as MeshInstance3D).cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ok = ok and (mi as MeshInstance3D).gi_mode == GeometryInstance3D.GI_MODE_DISABLED
	return ok


func test_surroundings_are_probe_only() -> void:
	var r := _rig()
	r.set_surroundings("floor", [] as Array[Vector3])
	assert_eq(r.panel_count(), 4, "studio light panels")
	assert_true(_probe_only(r), "panels on the probe layer only, no shadows, no bounced light")
	r.set_surroundings("stage", [Vector3(-3, 5, -4), Vector3(3, 5, -4), Vector3(0.6, 5.6, 3.5)] as Array[Vector3])
	assert_eq(r.panel_count(), 3, "one glare disc per spot")
	assert_true(_probe_only(r), "discs on the probe layer only")
	var cam := CameraRig.new()
	assert_false(cam.camera().get_cull_mask_value(ReflectionRig.PROBE_LAYER), "the camera never sees them")
	cam.free()
	r.free()


func test_stage_hall_sky_only_in_high() -> void:
	var sv := StageView.new()
	Detail.set_level("high")
	sv.apply({"mode": "stage"})
	var top := (sv.environment().sky.sky_material as ProceduralSkyMaterial).sky_top_color
	assert_true(top.r <= 0.03 and top.g <= 0.03 and top.b <= 0.03, "stage in High reflects a dark hall")
	sv.apply({"mode": "floor"})
	assert_true((sv.environment().sky.sky_material as ProceduralSkyMaterial).sky_top_color.is_equal_approx(DAY_TOP), "floor keeps today's sky")
	Detail.set_level("normal")
	sv.apply({"mode": "stage"})
	assert_true((sv.environment().sky.sky_material as ProceduralSkyMaterial).sky_top_color.is_equal_approx(DAY_TOP), "Normal stage keeps today's sky")
	assert_eq(sv.spot_positions().size(), 3)
	sv.free()


func test_disabled_in_normal() -> void:
	var r := _rig()
	r.set_surroundings("floor", [] as Array[Vector3])
	r.set_enabled(true)
	assert_true(r.probe.visible)
	r.set_enabled(false)
	assert_false(r.probe.visible, "no probe in Normal")
	for mi in r.find_children("*", "MeshInstance3D", true, false):
		assert_false((mi as MeshInstance3D).is_visible_in_tree(), "no surroundings in Normal")
	r.free()


func test_high_stage_surfaces() -> void:
	Detail.set_level("high")
	var sv := StageView.new()
	var env: Dictionary = KitDoc.new_doc("t")["environment"]
	env["mode"] = "stage"
	env["riser"]["enabled"] = true
	sv.apply(env)
	var mats := []
	for mi in sv.find_children("*", "MeshInstance3D", true, false):
		mats.append((mi as MeshInstance3D).material_override)
	assert_true(mats.has(Pbr.surface("deck")), "plank deck")
	assert_true(mats.has(Pbr.surface("cloth")), "cloth skirt")
	var carpet := false
	for m in mats:
		carpet = carpet or (m is StandardMaterial3D and (m as StandardMaterial3D).resource_name.begins_with("surface:carpet"))
	assert_true(carpet, "carpeted riser")
	sv.free()
