extends TestCase
## Interaction helpers: where a point lies along a tube, and how far a screen
## drag moves something across the floor.


func test_nearest_along_on_polyline() -> void:
	var pts := PackedVector3Array([Vector3.ZERO, Vector3(1, 0, 0), Vector3(1, 0, 1)])
	assert_near(Interaction.nearest_along(pts, Vector3(0.5, 0.2, 0)), 0.25)
	assert_near(Interaction.nearest_along(pts, Vector3(2, 0, 0.5)), 0.75)


func test_nearest_along_clamps_to_the_ends() -> void:
	var pts := PackedVector3Array([Vector3.ZERO, Vector3(0, 1, 0)])
	assert_near(Interaction.nearest_along(pts, Vector3(0, -3, 0)), 0.0)
	assert_near(Interaction.nearest_along(pts, Vector3(0.1, 9, 0)), 1.0)
	assert_near(Interaction.nearest_along(PackedVector3Array([Vector3.ONE]), Vector3.ZERO), 0.0)


## Places `cam` looking straight down at the origin in a 400×400 viewport.
func _floor_delta_ortho(cam: Camera3D, from: Vector2, to: Vector2, plane_y: float = 0.0) -> Vector2:
	var vp := SubViewport.new()
	vp.size = Vector2i(400, 400)
	(Engine.get_main_loop() as SceneTree).root.add_child(vp)
	vp.add_child(cam)
	cam.look_at_from_position(Vector3(0, 5, 0), Vector3.ZERO, Vector3(0, 0, -1))
	var d := Interaction.floor_delta(cam, from, to, plane_y)
	vp.free()
	return d


func test_floor_delta_top_view() -> void:
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 4.0
	var d := _floor_delta_ortho(cam, Vector2(200, 200), Vector2(300, 200))
	assert_near(d.x, 1.0, 0.01)
	assert_near(d.y, 0.0, 0.01)
	var cam2 := Camera3D.new()
	cam2.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam2.size = 4.0
	var down := _floor_delta_ortho(cam2, Vector2(200, 200), Vector2(200, 250))
	assert_near(down.x, 0.0, 0.01)
	assert_near(down.y, 0.5, 0.01, "screen down is toward the drummer (+Z)")


func test_floor_delta_in_perspective_follows_the_floor_point() -> void:
	var cam := Camera3D.new()
	cam.fov = 60.0
	var d := _floor_delta_ortho(cam, Vector2(200, 200), Vector2(200, 200))
	assert_near(d.length(), 0.0, 1e-6, "no drag, no move")


func test_floor_delta_is_zero_when_a_ray_misses_the_floor() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(400, 400)
	(Engine.get_main_loop() as SceneTree).root.add_child(vp)
	var cam := Camera3D.new()
	vp.add_child(cam)
	cam.look_at_from_position(Vector3(0, 1, 0), Vector3(0, 1, -5), Vector3.UP)  # looking at the horizon
	var d := Interaction.floor_delta(cam, Vector2(200, 10), Vector2(220, 10), 0.0)
	assert_eq(d, Vector2.ZERO)
	vp.free()


func test_selection_add_toggle_and_clear() -> void:
	var it := Interaction.new()
	var seen: Array = []
	it.selection_changed.connect(func(ids): seen.append(ids))
	it.select(PackedStringArray(["a"]))
	it.toggle("b")
	assert_eq(it.selection, PackedStringArray(["a", "b"]))
	it.toggle("a")
	assert_eq(it.selection, PackedStringArray(["b"]))
	it.clear()
	assert_eq(it.selection.size(), 0)
	assert_eq(seen.size(), 4)
	it.free()
