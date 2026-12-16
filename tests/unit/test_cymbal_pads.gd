extends TestCase
## The ride pad and the hi-hat pad.

const IN := 0.0254


func _t(id: String) -> PartType:
	return PartRegistry.get_type(id)


func _with(id: String, over: Dictionary) -> Dictionary:
	return _t(id).defaults().merged(over, true)


func _strike(t: PartType, p: Dictionary, sid: String) -> Dictionary:
	for sp in t.strike_points(p):
		if sp["id"] == sid:
			return sp
	return {}


func test_ride_pad_has_a_raised_bell() -> void:
	var t := _t("ride_pad")
	var p := t.defaults()
	var r := 9 * IN
	assert_eq(t.strike_points(p).map(func(s): return s["id"]), ["bow", "bell"])
	var bow := _strike(t, p, "bow")
	var bell := _strike(t, p, "bell")
	assert_near(bow["ring"], 0.7 * r, 1e-6)
	assert_true(bell["ring"] <= 0.3 * r, "the bell zone is about 0.3 of the diameter across")
	assert_true((bell["pos"] as Vector3).y - (bow["pos"] as Vector3).y >= 0.01, "raised: %s vs %s" % [bell["pos"], bow["pos"]])
	for level in ["normal", "high"]:
		Detail.set_level(level)
		var n := t.build(p)
		var box := MeshKit.aabb_of(n)
		assert_near(box.size.x, 2 * r, 0.006, level)
		assert_true(box.end.y >= (bell["pos"] as Vector3).y - 0.002, "%s: the bell is drawn where it is struck" % level)
		assert_eq(n.find_children("EdgeZone", "MeshInstance3D", true, false).size(), 1, level)
		n.free()


func test_hihat_pad_top_sits_gap_above_the_sensor() -> void:
	var t := _t("hihat_pad")
	for level in ["normal", "high"]:
		Detail.set_level(level)
		for gap in [0.0, 1.0, 3.0]:
			var p := _with("hihat_pad", {"gap": gap})
			var n := t.build(p)
			var sensor := n.find_children("Sensor", "Node3D", true, false)
			var pad := n.find_children("TopPad", "Node3D", true, false)
			assert_eq([sensor.size(), pad.size()], [1, 1], level)
			var sensor_box := MeshKit.aabb_of_node(sensor[0] as Node3D)
			assert_near(sensor_box.size.x, 4 * IN, 0.003, "%s: sensor 4 in across" % level)
			assert_near((pad[0] as Node3D).position.y - sensor_box.end.y, gap / 100.0, 0.001, "%s gap %s" % [level, gap])
			var pad_box := MeshKit.aabb_of_node(pad[0] as Node3D)
			assert_near(pad_box.size.x, 12 * IN, 0.006, level)
			var top := _strike(t, p, "top")
			assert_true((top["pos"] as Vector3).y > (pad[0] as Node3D).position.y, level)
			n.free()
	var a := _strike(t, _with("hihat_pad", {"gap": 0.0}), "top")
	var b := _strike(t, _with("hihat_pad", {"gap": 2.0}), "top")
	assert_near((b["pos"] as Vector3).y - (a["pos"] as Vector3).y, 0.02, 1e-6)


func test_pads_mount_and_come_with_their_stands() -> void:
	var rp := _t("ride_pad")
	assert_eq(Array(rp.mounts_on), [Socket.CYMBAL_POST])
	assert_eq(rp.default_holder, "boom_cymbal_stand")
	assert_eq([rp.param("size").min_value, rp.param("size").max_value, rp.param("size").default_value], [13.0, 20.0, 18.0])
	var hp := _t("hihat_pad")
	assert_eq(Array(hp.mounts_on), [Socket.HIHAT])
	assert_eq(hp.default_holder, "hihat_stand")
	assert_eq([hp.param("size").min_value, hp.param("size").max_value, hp.param("size").default_value], [12.0, 14.0, 12.0])
	assert_eq([hp.param("gap").min_value, hp.param("gap").max_value, hp.param("gap").default_value, hp.param("gap").unit], [0.0, 3.0, 1.0, "cm"])
	for t in [rp, hp]:
		assert_eq(t.category, "electronic", t.id)
		assert_eq(t.subcategory, "Pads", t.id)
		var types: Array = PlanAdd.plan(KitDoc.new_doc(), t.id, "", Vector2(1.0, 0.0))["specs"].map(func(s): return s["type"])
		assert_eq(types, [t.default_holder, t.id], t.id)


func test_labels() -> void:
	assert_eq(_t("ride_pad").parts_label(_t("ride_pad").defaults(), "in"), "Ride pad 18 in")
	assert_eq(_t("hihat_pad").parts_label(_t("hihat_pad").defaults(), "in"), "Hi-hat pad 12 in")
