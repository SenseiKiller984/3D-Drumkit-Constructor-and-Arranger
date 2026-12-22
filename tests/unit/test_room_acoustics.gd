extends TestCase


func test_axial_modes_of_a_4_by_3_by_2_5_room() -> void:
	var m := RoomAcoustics.modes(Vector3(3, 2.5, 4), 100)
	var expected := [[42.875, "length"], [57.167, "width"], [68.6, "height"]]
	for i in 3:
		assert_eq(m[i]["kind"], "axial")
		assert_near(m[i]["freq"], expected[i][0], 0.05)
		assert_eq(RoomAcoustics.axis_name(m[i]["n"]), expected[i][1])


func test_modes_are_listed_axial_first() -> void:
	var rank := {"axial": 0, "tangential": 1, "oblique": 2}
	var last := 0
	var seen := {}
	for mode in RoomAcoustics.modes(Vector3(3, 2.5, 4), 150):
		var r: int = rank[mode["kind"]]
		assert_true(r >= last, "%s out of order" % str(mode))
		last = r
		seen[r] = true
	assert_eq(seen.size(), 3)


func test_modes_stop_at_the_limit() -> void:
	var out := []
	var ms := KitStats.timed(func() -> void: out.append(RoomAcoustics.modes(Vector3(100, 30, 100), 300)))
	assert_eq(out[0].size(), RoomAcoustics.MODE_LIMIT)
	assert_true(ms < 500.0, "took %s ms" % ms)


func test_eyring_uniform_room() -> void:
	assert_near(RoomAcoustics.eyring(30, 59, 0.2), 0.36687, 0.001)


func test_arau_puchades_equals_eyring_when_uniform() -> void:
	var pairs := [{"area": 15.0, "absorption": 3.0}, {"area": 20.0, "absorption": 4.0},
			{"area": 24.0, "absorption": 4.8}]
	assert_near(RoomAcoustics.arau_puchades(30, pairs), RoomAcoustics.eyring(30, 59, 0.2), 1e-4)


func test_arau_puchades_worked_example() -> void:
	var pairs := [{"area": 80.0, "absorption": 4.0}, {"area": 160.0, "absorption": 80.0},
			{"area": 64.0, "absorption": 3.2}]
	assert_near(RoomAcoustics.arau_puchades(320, pairs), 0.83927, 0.001)
	assert_near(RoomAcoustics.eyring(320, 304, 0.286842), 0.50132, 0.001)


func test_air_absorption_from_iso_9613() -> void:
	assert_near(AcousticMaterials.air_m(4), 0.002277, 2e-5)
	assert_near(AcousticMaterials.air_m(5), 0.006831, 5e-5)
	for band in 4:
		assert_eq(AcousticMaterials.air_m(band), 0.0)
	var volume := 20.0 * 12.0 * 6.0
	var area := 2.0 * (20.0 * 12.0 + 20.0 * 6.0 + 12.0 * 6.0)
	assert_true(RoomAcoustics.eyring(volume, area, 0.1, AcousticMaterials.air_m(5))
			< RoomAcoustics.eyring(volume, area, 0.1))


func test_absorption_never_reaches_one() -> void:
	var pairs := [{"area": 15.0, "absorption": 15.0}, {"area": 20.0, "absorption": 30.0},
			{"area": 24.0, "absorption": 24.0}]
	for v in [RoomAcoustics.arau_puchades(30, pairs), RoomAcoustics.eyring(30, 59, 1.0),
			RoomAcoustics.room_constant(100, 100), RoomAcoustics.level_at(100, 0.0, 1e-6)]:
		assert_true(is_finite(v) and v > 0.0, "got %s" % v)


func test_schroeder_frequency() -> void:
	assert_near(RoomAcoustics.schroeder(0.5, 40.95), 221.0, 0.1)
	assert_eq(RoomAcoustics.schroeder(2.0, 4.5), 300.0)


func test_clusters_and_gaps() -> void:
	var freqs := PackedFloat64Array([42.875, 57.167, 68.6, 85.75, 86.0])
	assert_eq(RoomAcoustics.clusters(freqs), [[85.75, 86.0]])
	var gaps := RoomAcoustics.gaps(freqs)
	assert_has(gaps, [42.875, 57.167])
	assert_false(gaps.has([57.167, 68.6]))


func test_bounce_point_on_the_floor_is_midway() -> void:
	var p: Variant = RoomAcoustics.bounce_point(Vector3(0, 1, 0), Vector3(2, 1, 0),
			Vector3.ZERO, Vector3.UP)
	assert_vec_near(p, Vector3(1, 0, 0))


func test_bounce_point_on_a_wall() -> void:
	var source := Vector3(1, 1.2, 0)
	var p: Variant = RoomAcoustics.bounce_point(source, Vector3(3, 1.2, 0), Vector3.ZERO, Vector3.RIGHT)
	assert_vec_near(p, Vector3(0, 1.2, 0))
	assert_eq(RoomAcoustics.bounce_point(source, Vector3(-1, 1.2, 0), Vector3.ZERO, Vector3.RIGHT), null)


func test_level_and_critical_distance() -> void:
	assert_near(RoomAcoustics.level_at(100, 2, 50), 100.9875, 0.01)
	assert_near(RoomAcoustics.critical_distance(50), 0.99736, 1e-3)
	assert_near(RoomAcoustics.room_constant(20, 100), 25.0)


func test_material_lists() -> void:
	var ids := func(kind: String) -> Array:
		return AcousticMaterials.options(kind).map(func(o: Array) -> String: return o[0])
	assert_eq(ids.call("floor"), ["concrete", "wood_floor", "tiles", "carpet"])
	assert_has(ids.call("ceiling"), "acoustic_tiles")
	assert_false(ids.call("wall").has("acoustic_tiles"))
	for id in AcousticMaterials.MATERIALS:
		var a := AcousticMaterials.alpha(id)
		assert_eq(a.size(), 6, id)
		for v in a:
			assert_true(v >= 0.0 and v <= 1.0, id)
	assert_true(AcousticMaterials.alpha("nope").is_empty())
