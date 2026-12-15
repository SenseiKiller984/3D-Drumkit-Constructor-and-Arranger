class_name VisualBoard
extends RefCounted
## Helpers for visual-check scripts: a lit studio scene and a screenshot.


static func studio(root: Node, cam_pos: Vector3, look_at: Vector3) -> Camera3D:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.35, 0.38, 0.45)
	sm.sky_horizon_color = Color(0.7, 0.7, 0.72)
	sm.ground_bottom_color = Color(0.12, 0.12, 0.13)
	sm.ground_horizon_color = Color(0.5, 0.5, 0.5)
	sky.sky_material = sm
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	e.ssao_enabled = true
	env.environment = e
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 35, 0)
	sun.shadow_enabled = true
	sun.light_energy = 1.4
	root.add_child(sun)
	var floor_mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(10, 10)
	floor_mi.mesh = pm
	floor_mi.material_override = Materials.plastic(Color(0.32, 0.3, 0.29), 0.8)
	root.add_child(floor_mi)
	var cam := Camera3D.new()
	cam.fov = 40
	root.add_child(cam)
	cam.look_at_from_position(cam_pos, look_at)
	return cam


static func capture(tree: SceneTree, path: String) -> void:
	for i in 4:
		await tree.process_frame
	await RenderingServer.frame_post_draw
	tree.root.get_viewport().get_texture().get_image().save_png(path)
	print("saved ", path)
