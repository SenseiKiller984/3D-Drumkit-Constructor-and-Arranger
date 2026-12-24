extends TestCase
## The gear the mics plug into: consoles, stage boxes and DI boxes.

const IDS := ["mixing_console", "stage_box", "di_box"]


func before_each() -> void:
	Detail.set_level("normal")


func _type(id: String) -> PartType:
	return PartRegistry.get_type(id)


func _params(id: String, over: Dictionary) -> Dictionary:
	return _type(id).defaults().merged(over, true)


func _bounds(id: String, over: Dictionary) -> AABB:
	var root := _type(id).build(_params(id, over))
	var box := MeshKit.aabb_of(root)
	root.free()
	return box


func test_types_and_choices() -> void:
	for id in IDS:
		var t := _type(id)
		assert_true(t != null, id)
		assert_eq([t.category, t.subcategory], ["sound", "Consoles, stage boxes & DI"], id)
		assert_eq(Array(t.mounts_on), ["floor"], id)
	assert_eq(_type("mixing_console").name, "Mixing console")
	assert_eq(_type("stage_box").name, "Stage box")
	assert_eq(_type("di_box").name, "DI box")
	assert_true(_type("mixing_console").description.contains("channels (tracks)"))
	var channels := _type("mixing_console").param("channels")
	assert_eq(channels.option_values(), ["6", "8", "12", "16", "24", "32", "48", "64"])
	assert_eq([channels.options[0][1], channels.default_value], ["6 channels", "16"])
	var height := _type("mixing_console").param("height")
	assert_eq([height.unit, height.min_value, height.max_value, height.default_value], ["cm", 70.0, 100.0, 80.0])
	var inputs := _type("stage_box").param("inputs")
	assert_eq(inputs.option_values(), ["8", "16", "32", "48"])
	assert_eq([inputs.options[0][1], inputs.default_value], ["8 inputs", "16"])
	var console := _type("stage_box").param("console")
	assert_eq([console.kind, console.label, Array(console.ref_types)], ["ref", "Console", ["mixing_console"]])
	var style := _type("di_box").param("style")
	assert_eq([style.option_values(), style.default_value], [["mono", "stereo"], "mono"])
	var source := _type("di_box").param("source")
	assert_eq([source.kind, source.label, Array(source.ref_types)], ["ref", "Source", ["drum_module", "multi_pad"]])
	for key in ["plug", "input"]:
		assert_true(_type("di_box").param(key) != null, key)


func test_console_sizes_follow_the_channels() -> void:
	var sizes := {6: Vector2(0.25, 0.30), 8: Vector2(0.30, 0.35), 12: Vector2(0.40, 0.45), 16: Vector2(0.55, 0.45),
		24: Vector2(0.70, 0.55), 32: Vector2(0.90, 0.60), 48: Vector2(1.20, 0.70), 64: Vector2(1.50, 0.80)}
	assert_eq(MixingConsole.CHANNELS, sizes.keys())
	assert_eq(MixingConsole.SIZES, sizes)
	for c in MixingConsole.CHANNELS:
		for h in [70.0, 100.0]:
			var label := "%d channels at %d cm" % [c, h]
			var root := _type("mixing_console").build(_params("mixing_console", {"channels": str(c), "height": h}))
			var desk := root.find_child("Desk", false, false) as Node3D
			assert_true(desk != null, label)
			if desk != null:
				var top := desk.transform * MeshKit.aabb_of(desk)
				assert_near(top.size.x, sizes[c].x, 0.02, label)
				assert_near(top.size.z, sizes[c].y, 0.02, label)
				assert_near(top.end.y, h / 100.0, 0.02, label)
			var all := MeshKit.aabb_of(root)
			assert_near(all.position.y, 0.0, 0.005, label + " on the floor")
			assert_near(all.size.x, sizes[c].x, 0.02, label)
			assert_near(all.size.z, sizes[c].y, 0.02, label)
			assert_eq(root.find_child("Screen", true, false) != null, c >= 24, label + " screen")
			assert_eq(root.find_child("XStand", true, false) != null, c <= 16, label + " X-stand")
			assert_eq(root.find_child("RoadCase", true, false) != null, c >= 24, label + " road case")
			root.free()


func test_stage_box_sizes() -> void:
	var sizes := {8: Vector3(0.30, 0.10, 0.20), 16: Vector3(0.48, 0.13, 0.30), 32: Vector3(0.48, 0.27, 0.35), 48: Vector3(0.48, 0.40, 0.40)}
	for n in sizes:
		var box := _bounds("stage_box", {"inputs": str(n)})
		for axis in 3:
			assert_near(box.size[axis], sizes[n][axis], 0.01, "%d inputs, axis %d" % [n, axis])
		assert_near(box.position.y, 0.0, 0.005, "%d inputs on the floor" % n)


func test_di_box_sizes_and_width() -> void:
	var sizes := {"mono": Vector3(0.11, 0.05, 0.09), "stereo": Vector3(0.20, 0.05, 0.09)}
	for style in sizes:
		var box := _bounds("di_box", {"style": style})
		for axis in 3:
			assert_near(box.size[axis], sizes[style][axis], 0.005, "%s axis %d" % [style, axis])
		assert_near(box.position.y, 0.0, 0.005, style + " on the floor")
	assert_eq(DiBox.width({"style": "mono"}), 1)
	assert_eq(DiBox.width({"style": "stereo"}), 2)


func test_high_shows_a_fader_per_channel_and_a_socket_per_input() -> void:
	Detail.set_level("high")
	for c in MixingConsole.CHANNELS:
		var root := _type("mixing_console").build(_params("mixing_console", {"channels": str(c)}))
		assert_eq(Detail.count(root, "fader"), c, "%d faders" % c)
		assert_true(Detail.count(root, "console_knob") >= c, "%d knob columns" % c)
		assert_eq(Detail.count(root, "console_screen"), 1 if c >= 24 else 0, "%d screen" % c)
		root.free()
	for n in StageBox.INPUTS:
		var root := _type("stage_box").build(_params("stage_box", {"inputs": str(n)}))
		assert_eq(Detail.count(root, "xlr"), n, "%d sockets" % n)
		root.free()


func test_channels_and_inputs_read_the_choice() -> void:
	assert_eq(MixingConsole.channels({"channels": "24"}), 24)
	assert_eq(StageBox.inputs({"inputs": "48"}), 48)


func test_gear_is_off_the_footprint_and_labelled() -> void:
	for id in IDS:
		assert_eq(_type(id).in_footprint, false, id)
	assert_eq(_type("mixing_console").parts_label(_params("mixing_console", {}), "cm"), "Mixing console, 16 channels")
	assert_eq(_type("stage_box").parts_label(_params("stage_box", {}), "cm"), "Stage box, 16 inputs")
	assert_eq(_type("di_box").parts_label(_params("di_box", {}), "cm"), "DI box, mono")
	assert_eq(_type("di_box").parts_label(_params("di_box", {"style": "stereo"}), "cm"), "DI box, stereo")


func test_cable_anchors() -> void:
	var console: Vector3 = _type("mixing_console").cable_anchor(_params("mixing_console", {"height": 90.0}))
	assert_true(console.is_equal_approx(Vector3(0, 0.9, -0.225)), str(console))
	var box: Vector3 = _type("stage_box").cable_anchor(_params("stage_box", {}))
	assert_true(box.is_equal_approx(Vector3(0, 0.065, 0.15)), str(box))
	# The electronics: in the middle of the back panel.
	for id in ["drum_module", "multi_pad"]:
		var a: Variant = _type(id).cable_anchor(_params(id, {}))
		assert_true(a is Vector3, id)
		if a is Vector3:
			var back := _bounds(id, {})
			assert_near(a.x, 0.0, 0.001, id)
			assert_true(a.z < 0.0 and back.grow(0.005).has_point(a), "%s anchor %s on its back" % [id, a])
	assert_eq(_type("mesh_pad").cable_anchor(_params("mesh_pad", {})), null)


func test_a_di_box_gets_a_cable_from_its_source() -> void:
	var doc := StarterKits.build("Hybrid")
	var module := ""
	for it in doc["items"]:
		if it["type"] == "drum_module":
			module = it["id"]
	assert_true(module != "", "Hybrid has a drum module")
	doc["items"].append({"id": "di", "type": "di_box", "params": _params("di_box", {"source": module}),
		"placement": KitDoc.floor_placement(1.2, 0.0), "locked": false})
	var links := Cables.links(doc, KitWorld.compute(doc)["xforms"]).filter(func(l: Dictionary) -> bool: return l["from"] == "di")
	assert_eq(links.size(), 1)
	if links.size() == 1:
		assert_eq(links[0]["to"], module)
