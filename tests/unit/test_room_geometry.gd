extends TestCase


## A walls-on practice room, or a stage hall round a stage 6 m deep.
func _env(mode: String = "floor") -> Dictionary:
	var doc := KitDoc.new_doc()
	var env: Dictionary = doc["environment"]
	env["mode"] = mode
	if mode == "stage":
		# The 8 x 6 m stage a metric kit's first visit gives, laid out: the
		# hall stands round its decks (environment.surface).
		env["deck_set"] = "metric"
		env["stage"] = StageRules.defaults("stage", "metric")
		StageRules.relay(doc)
		StageRules.sync(doc)
	env["room"].merge(RoomRules.defaults(mode), true)
	env["room"]["enabled"] = true
	return env


func test_enabled_and_size() -> void:
	assert_false(RoomGeometry.enabled(KitDoc.new_doc()["environment"]))
	assert_true(RoomGeometry.enabled(_env()))
	assert_vec_near(RoomGeometry.size(_env()), Vector3(3.5, 2.6, 4.5))


func test_practice_room_bounds() -> void:
	var b := RoomGeometry.bounds(_env())
	assert_vec_near(b.position, Vector3(-1.75, 0, -2.95))
	assert_vec_near(b.size, Vector3(3.5, 2.6, 4.5))


func test_stage_room_stands_round_the_stage() -> void:
	var b := RoomGeometry.bounds(_env("stage"))
	assert_vec_near(b.position, Vector3(-6, 0, -17))
	assert_vec_near(b.end, Vector3(6, 6, 3))


func test_surface_frames_face_into_the_room() -> void:
	for mode in ["floor", "stage"]:
		var env := _env(mode)
		var b := RoomGeometry.bounds(env)
		var c := b.get_center()
		var centres := {
			"floor": Vector3(c.x, b.position.y, c.z), "ceiling": Vector3(c.x, b.end.y, c.z),
			"front": Vector3(c.x, c.y, b.position.z), "back": Vector3(c.x, c.y, b.end.z),
			"left": Vector3(b.position.x, c.y, c.z), "right": Vector3(b.end.x, c.y, c.z),
		}
		var sizes := {
			"floor": Vector2(b.size.x, b.size.z), "ceiling": Vector2(b.size.x, b.size.z),
			"front": Vector2(b.size.x, b.size.y), "back": Vector2(b.size.x, b.size.y),
			"left": Vector2(b.size.z, b.size.y), "right": Vector2(b.size.z, b.size.y),
		}
		for s in RoomGeometry.SURFACES:
			var tag: String = "%s %s" % [mode, s]
			var f := RoomGeometry.surface_frame(env, s)
			assert_near(f.basis.determinant(), 1.0, 1e-6, tag)
			assert_true(b.has_point(f.origin + f.basis.z * 0.1 + f.basis.x * 0.1 + f.basis.y * 0.1), tag + " into the room")
			var size := RoomGeometry.surface_size(env, s)
			assert_true(size.is_equal_approx(sizes[s]), tag + " size")
			var p := RoomGeometry.surface_point(env, s, size.x / 2.0, size.y / 2.0)
			assert_vec_near(p, centres[s], 1e-4, tag)
			var uv := RoomGeometry.surface_uv(env, s, RoomGeometry.surface_point(env, s, 0.3, 0.7))
			assert_near(uv.x, 0.3, 1e-4, tag)
			assert_near(uv.y, 0.7, 1e-4, tag)
			assert_near(RoomGeometry.outside_distance(env, s, p - f.basis.z * 0.5), 0.5, 1e-4, tag)
			assert_near(RoomGeometry.outside_distance(env, s, p + f.basis.z * 0.5), -0.5, 1e-4, tag)


## u runs from the left edge as seen facing the wall, v from the floor; on the
## ceiling from the left and front walls.
func test_surface_origins() -> void:
	var env := _env()
	assert_vec_near(RoomGeometry.surface_point(env, "back", 0, 0), Vector3(1.75, 0, 1.55))
	assert_vec_near(RoomGeometry.surface_point(env, "front", 0, 0), Vector3(-1.75, 0, -2.95))
	assert_vec_near(RoomGeometry.surface_point(env, "left", 0, 0), Vector3(-1.75, 0, 1.55))
	assert_vec_near(RoomGeometry.surface_point(env, "right", 0, 0), Vector3(1.75, 0, -2.95))
	assert_vec_near(RoomGeometry.surface_point(env, "ceiling", 0, 0), Vector3(-1.75, 2.6, -2.95))
	assert_vec_near(RoomGeometry.surface_point(env, "floor", 0, 0), Vector3(-1.75, 0, 1.55))


func test_corner_frames_point_into_the_room() -> void:
	var env := _env()
	var b := RoomGeometry.bounds(env)
	var at := {
		"back_left": Vector3(-1.75, 0, 1.55), "back_right": Vector3(1.75, 0, 1.55),
		"front_left": Vector3(-1.75, 0, -2.95), "front_right": Vector3(1.75, 0, -2.95),
	}
	for c in RoomGeometry.CORNERS:
		var f := RoomGeometry.corner_frame(env, c)
		assert_vec_near(f.origin, at[c], 1e-4, c)
		assert_vec_near(f.basis.y, Vector3.UP, 1e-6, c)
		assert_near(f.basis.determinant(), 1.0, 1e-6, c)
		assert_true(b.has_point(f.origin + (f.basis.x + f.basis.y + f.basis.z) * 0.1), c)


func test_ray_hit_skips_walls_the_camera_is_outside() -> void:
	var env := _env()
	var b := RoomGeometry.bounds(env)
	var hit := RoomGeometry.ray_hit(env, Vector3(b.position.x - 1.0, 1.2, 0), Vector3.RIGHT)
	assert_eq(hit.get("surface", ""), "right")
	hit = RoomGeometry.ray_hit(env, Vector3(0, 1.2, 0), Vector3.LEFT)
	assert_eq(hit.get("surface", ""), "left")
	assert_near(hit.get("u", 0.0), b.end.z, 1e-4)
	assert_near(hit.get("v", 0.0), 1.2, 1e-4)
	assert_vec_near(hit.get("point", Vector3.ZERO), Vector3(b.position.x, 1.2, 0))
	assert_eq(RoomGeometry.ray_hit(env, Vector3(0, 1.2, 0), Vector3.LEFT, PackedStringArray(["ceiling"])), {})


func test_nearest_corner() -> void:
	var env := _env()
	var b := RoomGeometry.bounds(env)
	assert_eq(RoomGeometry.nearest_corner(env, Vector3(b.position.x + 0.2, 1.0, b.end.z - 0.3)), "back_left")
	assert_eq(RoomGeometry.nearest_corner(env, Vector3(b.end.x, 0.0, b.position.z)), "front_right")
