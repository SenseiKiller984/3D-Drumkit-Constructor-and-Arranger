extends TestCase


func test_frame_rule_vertical_axis() -> void:
	var t := Socket.frame(Vector3(1, 2, 3), Vector3.UP)
	assert_vec_near(t.origin, Vector3(1, 2, 3))
	assert_vec_near(t.basis.y, Vector3.UP)
	assert_vec_near(t.basis.z, Vector3(0, 0, 1))
	assert_vec_near(t.basis.x, Vector3(1, 0, 0))


func test_frame_rule_axis_along_z_uses_up_reference() -> void:
	var t := Socket.frame(Vector3.ZERO, Vector3(0, 0, 1))
	assert_vec_near(t.basis.y, Vector3(0, 0, 1))
	assert_vec_near(t.basis.z, Vector3(0, 1, 0))
	assert_vec_near(t.basis.x, Vector3(-1, 0, 0))
	assert_near(t.basis.determinant(), 1.0)


func test_frame_rule_tilted_axis_is_orthonormal() -> void:
	var t := Socket.frame(Vector3.ZERO, Vector3(0.3, 1, -0.4))
	assert_vec_near(t.basis.y, Vector3(0.3, 1, -0.4).normalized())
	assert_near(t.basis.x.dot(t.basis.y), 0.0)
	assert_near(t.basis.z.dot(t.basis.y), 0.0)
	assert_near(t.basis.determinant(), 1.0)


func test_point_socket_ignores_along() -> void:
	var s := Socket.at("top", Socket.CYMBAL_POST, "Tilter", Vector3(0, 1.4, 0), Vector3.UP)
	assert_vec_near(s.pose(0.0).origin, Vector3(0, 1.4, 0))
	assert_vec_near(s.pose(0.9).origin, Vector3(0, 1.4, 0))
	assert_eq(s.capacity, 1)
	assert_false(s.is_tube())


func test_tube_pose_by_arc_length() -> void:
	var s := Socket.tube("bar", "Bar", PackedVector3Array([Vector3(0, 1, 0), Vector3(1, 1, 0), Vector3(1, 1, 1)]), 0.02)
	assert_near(s.length(), 2.0)
	assert_vec_near(s.pose(0.25).origin, Vector3(0.5, 1, 0))
	assert_vec_near(s.pose(0.75).origin, Vector3(1, 1, 0.5))
	assert_vec_near(s.pose(0.75).basis.y, Vector3(0, 0, 1))
	assert_vec_near(s.pose(-1.0).origin, Vector3(0, 1, 0))
	assert_vec_near(s.pose(2.0).origin, Vector3(1, 1, 1))
	assert_eq(s.kind, Socket.TUBE)
	assert_eq(s.capacity, -1)
	assert_true(s.is_tube())


func test_with_mirror() -> void:
	var s := Socket.at("post_left", Socket.TOM_POST, "Left post", Vector3(-0.2, 0.8, 0), Vector3.UP).with_mirror("post_right")
	assert_eq(s.mirror_id, "post_right")
