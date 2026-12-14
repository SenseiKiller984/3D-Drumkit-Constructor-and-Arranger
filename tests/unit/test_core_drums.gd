extends TestCase
## Kick, snare, rack tom and floor tom: sizes, sockets, strike points, labels.

const IN := 0.0254


func test_kick_proportions_and_pedal_socket() -> void:
	var t := PartRegistry.get_type("kick_drum")
	var p := t.defaults()
	var n := t.build(p)
	var b := MeshKit.aabb_of(n)
	assert_near(b.size.z, 18 * IN, 0.03)
	assert_near(b.end.y, 22 * IN, 0.03)
	assert_near(b.position.y, 0.0, 0.005)
	assert_vec_near(t.socket(p, "pedal").pose(0).origin, Vector3(0, 0, 9 * IN + 0.01), 0.005)
	assert_eq(t.socket(p, "mount"), null)
	p["tom_mount"] = true
	assert_true(t.socket(p, "mount") != null)
	n.free()


func test_kick_mount_sits_on_the_shell_top() -> void:
	var t := PartRegistry.get_type("kick_drum")
	var p := t.defaults()
	p["tom_mount"] = true
	var s := t.socket(p, "mount")
	assert_eq(s.kind, Socket.BASS_DRUM_MOUNT)
	assert_vec_near(s.pose(0).origin, Vector3(0, 22 * IN + 0.01, 0), 0.005)


func test_kick_hoop_tubes_are_a_mirror_pair_on_the_batter_hoop() -> void:
	var t := PartRegistry.get_type("kick_drum")
	var p := t.defaults()
	var right := t.socket(p, "hoop_right")
	var left := t.socket(p, "hoop_left")
	assert_eq(right.mirror_id, "hoop_left")
	assert_eq(left.mirror_id, "hoop_right")
	assert_true(right.pose(1).origin.x > 0.2, "hoop_right runs to the drummer's right")
	assert_true(left.pose(1).origin.x < -0.2, "hoop_left runs to the drummer's left")
	assert_near(right.pose(0).origin.x, 0.0, 0.001)
	assert_true(right.pose(0).origin.y > 22 * IN - 0.02, "starts at the top of the hoop")
	assert_true(right.pose(0.5).origin.z > 9 * IN - 0.02, "lies on the batter side")


func test_kick_has_no_strike_point() -> void:
	var t := PartRegistry.get_type("kick_drum")
	assert_eq(t.strike_points(t.defaults()).size(), 0)


func test_snare_sits_on_the_basket_by_its_bottom_hoop() -> void:
	var t := PartRegistry.get_type("snare_drum")
	var p := t.defaults()
	assert_true(t.mounts_on.has(Socket.SNARE_BASKET))
	assert_near(t.mount_offset(p).origin.y, 5.5 * IN / 2 + 0.005, 0.0005)
	var sp: Dictionary = t.strike_points(p)[0]
	assert_eq(sp["limb"], "hand")
	assert_near((sp["pos"] as Vector3).y, 5.5 * IN / 2, 0.003)


func test_rack_tom_hangs_toward_the_drummer_from_its_bracket() -> void:
	var t := PartRegistry.get_type("rack_tom")
	var p := t.defaults()
	assert_true(t.mounts_on.has(Socket.TOM_POST))
	var off := t.mount_offset(p)
	assert_vec_near(off * Vector3(0, -(4.5 * IN + RackTom.ROD_GAP), -(6 * IN + 0.03)), Vector3.ZERO, 0.0005, "the arm's rod ends under the bracket")
	assert_true(off.origin.z > 0.0)


func test_floor_tom_batter_height() -> void:
	var t := PartRegistry.get_type("floor_tom")
	var p := t.defaults()
	assert_near(t.strike_points(p)[0]["pos"].y, 0.58, 0.005)


func test_floor_tom_never_sinks_below_the_floor() -> void:
	var t := PartRegistry.get_type("floor_tom")
	var p := t.defaults()
	p["depth"] = 20.0
	p["batter_height"] = 40.0
	var n := t.build(p)
	assert_true(MeshKit.aabb_of(n).position.y > -0.001)
	n.free()


func test_parts_labels() -> void:
	assert_eq(PartRegistry.get_type("rack_tom").parts_label({"diameter": 10.0, "depth": 8.0, "single_headed": false}, "in"), "Rack tom 10 × 8 in")
	assert_eq(PartRegistry.get_type("rack_tom").parts_label({"diameter": 10.0, "depth": 8.0, "single_headed": true}, "in"), "Concert tom 10 × 8 in")
	var kick := PartRegistry.get_type("kick_drum")
	assert_eq(kick.parts_label(kick.defaults(), "in"), "Bass drum 22 × 18 in")
	var snare := PartRegistry.get_type("snare_drum")
	assert_eq(snare.parts_label(snare.defaults(), "in"), "Snare 14 × 5.5 in")
	var ft := PartRegistry.get_type("floor_tom")
	assert_eq(ft.parts_label(ft.defaults(), "in"), "Floor tom 16 × 16 in")


func test_shared_drum_params() -> void:
	for id in ["kick_drum", "snare_drum", "rack_tom", "floor_tom"]:
		var t := PartRegistry.get_type(id)
		var p := t.defaults()
		assert_eq(p["finish"], "lacquer", id)
		assert_eq(p["color"], "#8c1c1c", id)
		assert_eq(p["hardware"], "chrome", id)
		assert_eq(t.param("top_head").group, "Heads", id)
		assert_eq(t.param("bottom_head").option_values(), ["coated", "clear", "black"], id)
