extends TestCase
## The six microphones: true sizes, plug settings, where each picks up from
## and where its cable leaves; the sub-kick plugs in like one.

const MICS := ["kick_mic", "instrument_mic", "clip_on_drum_mic", "vocal_mic", "pencil_condenser", "large_diaphragm_condenser"]
const CLIP_HELD := ["kick_mic", "instrument_mic", "vocal_mic", "pencil_condenser", "large_diaphragm_condenser"]
const HOLDERS := {"kick_mic": "short_boom_mic_stand", "instrument_mic": "boom_mic_stand", "clip_on_drum_mic": "",
	"vocal_mic": "round_base_mic_stand", "pencil_condenser": "boom_mic_stand", "large_diaphragm_condenser": "boom_mic_stand"}


func before_each() -> void:
	Detail.set_level("normal")


func _t(id: String) -> Microphone:
	return PartRegistry.get_type(id) as Microphone


func _with(id: String, over: Dictionary) -> Dictionary:
	return _t(id).defaults().merged(over, true)


## Size of the named part of a mic built with `over`, in that part's own space.
func _size(id: String, part: String, over: Dictionary = {}) -> Vector3:
	var root := _t(id).build(_with(id, over))
	var n := root.find_child(part, true, false) as Node3D
	var out := MeshKit.aabb_of(n).size if n != null else Vector3.ZERO
	root.free()
	return out


## Length along the mic's axis and width across it, both ways.
func _assert_body(id: String, length: float, length_eps: float, across: float, across_eps: float, over: Dictionary = {}) -> void:
	var s := _size(id, "Body", over)
	assert_near(s.y, length, length_eps, id + " long")
	assert_near(s.x, across, across_eps, id + " across")
	assert_near(s.z, across, across_eps, id + " across")


func test_mic_sizes_are_true_to_scale() -> void:
	_assert_body("instrument_mic", 0.157, 0.005, 0.032, 0.003)
	_assert_body("vocal_mic", 0.162, 0.005, 0.051, 0.003)
	_assert_body("kick_mic", 0.150, 0.005, 0.095, 0.005)
	_assert_body("pencil_condenser", 0.160, 0.005, 0.021, 0.002, {"length": 16.0})
	_assert_body("pencil_condenser", 0.215, 0.005, 0.021, 0.002, {"length": 21.5})
	_assert_body("large_diaphragm_condenser", 0.200, 0.005, 0.056, 0.003)
	assert_near(_size("large_diaphragm_condenser", "Mount").x, 0.100, 0.008, "shock mount across")
	_assert_body("clip_on_drum_mic", 0.055, 0.004, 0.035, 0.003)


func test_clip_on_has_a_10_cm_arm_at_every_tilt() -> void:
	for tilt in [0.0, 45.0, 90.0]:
		var root := _t("clip_on_drum_mic").build(_with("clip_on_drum_mic", {"tilt": tilt}))
		var total := 0.0
		for seg in root.find_child("Arm", true, false).get_children():
			total += ((seg as MeshInstance3D).mesh as CylinderMesh).height
		assert_near(total, 0.10, 0.002, "tilt %s" % tilt)
		root.free()


func test_every_mic_is_in_the_sound_section_and_plugs_in() -> void:
	for id in MICS:
		var t := PartRegistry.get_type(id)
		assert_true(t != null, id)
		if t == null:
			continue
		assert_eq(t.category, "sound")
		assert_eq(t.subcategory, "Microphones")
		var keys := t.params.map(func(d: ParamDef) -> String: return d.key)
		assert_has(keys, "plug")
		assert_has(keys, "input")
		assert_true(Microphone.is_mic(id))
		assert_false(Importance.playable(id), "mics have no strike points, so no importance")
		assert_eq(Array(t.mounts_on), [Socket.HOOP] if id == "clip_on_drum_mic" else [Socket.MIC_CLIP], id)
		assert_eq(t.default_holder, HOLDERS[id], id)
	assert_true(Microphone.is_mic("sub_kick"))
	assert_false(Microphone.is_mic("snare_drum"))


func test_settings_match_the_plan() -> void:
	for id in MICS + ["sub_kick"]:
		var t := PartRegistry.get_type(id)
		var plug := t.param("plug")
		assert_eq([plug.kind, plug.label, plug.group, Array(plug.ref_types)], ["ref", "Plugged into", "Plugged in", ["stage_box", "mixing_console"]], id)
		var input := t.param("input")
		assert_eq([input.label, input.unit, input.group, input.min_value, input.max_value, input.default_value], ["Input", "count", "Plugged in", 1.0, 64.0, 1.0], id)
	for id in CLIP_HELD:
		var tilt := _t(id).param("tilt")
		assert_eq([tilt.unit, tilt.min_value, tilt.max_value, tilt.default_value], ["deg", -90.0, 90.0, 0.0], id)
	var on := _t("clip_on_drum_mic").param("tilt")
	assert_eq([on.unit, on.min_value, on.max_value, on.default_value], ["deg", 0.0, 90.0, 30.0])
	var length := _t("pencil_condenser").param("length")
	assert_eq([length.unit, length.min_value, length.max_value, length.default_value], ["cm", 12.0, 21.5, 16.0])


func test_front_is_a_unit_direction_at_the_grille() -> void:
	for id in MICS:
		var t := _t(id)
		var p := t.defaults()
		var front := t.front(p)
		var dir: Vector3 = front["dir"]
		assert_near(dir.length(), 1.0, 1e-5, id)
		# On the mic's own surface (not its holder), within 1 cm.
		var root := t.build(p)
		var body := root.find_child("Body", true, false) as Node3D
		var box := MeshKit.aabb_of(body)
		var at: Vector3 = body.transform.affine_inverse() * (front["pos"] as Vector3)
		var lo := at - box.position
		var hi := box.end - at
		var inside := minf(minf(minf(lo.x, lo.y), minf(lo.z, hi.x)), minf(hi.y, hi.z))
		assert_true(absf(inside) <= 0.01, "%s front is %s m inside its body" % [id, inside])
		root.free()
	for id in ["kick_mic", "instrument_mic", "vocal_mic", "pencil_condenser"]:
		assert_vec_near(_t(id).front(_t(id).defaults())["dir"], Vector3.UP, 1e-5, id)
	var ldc := _t("large_diaphragm_condenser")
	assert_vec_near(ldc.front(ldc.defaults())["dir"], Vector3.BACK, 1e-5, "side-address")
	assert_near((ldc.front(ldc.defaults())["pos"] as Vector3).y, 0.0, 1e-5, "at the body's middle")


func test_clip_held_mics_turn_about_the_clip() -> void:
	for id in CLIP_HELD:
		var t := _t(id)
		for tilt in [-90.0, 0.0, 30.0, 90.0]:
			var p := _with(id, {"tilt": tilt})
			var off := t.mount_offset(p)
			var front := t.front(p)
			assert_vec_near(off.origin, Vector3.ZERO, 1e-6, id + " turns about the clip point")
			assert_vec_near(off.basis.x, Vector3.RIGHT, 1e-5, id + " about local X")
			# In the clip's frame: tilt 0 along its axis (+Y), then over toward +Z.
			var want := Vector3(0, cos(deg_to_rad(tilt)), sin(deg_to_rad(tilt)))
			assert_vec_near(off.basis * (front["dir"] as Vector3), want, 1e-5, "%s tilt %s" % [id, tilt])
			# The front lies straight along its direction, so its length is its distance from the clip.
			var pos: Vector3 = front["pos"]
			assert_true(pos.length() > 0.05, id + " front is out from the clip")
			assert_vec_near(pos, (front["dir"] as Vector3) * pos.length(), 1e-5, id)
	var pencil := _t("pencil_condenser")
	assert_near((pencil.front(_with("pencil_condenser", {"length": 21.5}))["pos"] as Vector3).length(), 0.215 * 0.6, 1e-5)


func test_cables_leave_from_the_tail() -> void:
	for id in MICS:
		var t := _t(id)
		var p := t.defaults()
		var root := t.build(p)
		var body := root.find_child("Body", true, false) as Node3D
		var box := MeshKit.aabb_of(body)
		var at: Vector3 = body.transform.affine_inverse() * (t.cable_anchor(p) as Vector3)
		assert_vec_near(at, Vector3(0, box.position.y, 0), 0.002, id)
		root.free()


func test_the_sub_kick_plugs_in_at_the_back_of_its_shell() -> void:
	var t := PartRegistry.get_type("sub_kick") as SubKick
	var p := t.defaults()
	assert_vec_near(t.cable_anchor(p), Vector3(0, t.centre_y(p), -Units.to_m(7.0, "in") * 0.5), 1e-5)


func test_clip_on_at_its_default_tilt_aims_near_the_head_centre() -> void:
	var doc := StarterKits.build("Rock 5-piece")
	var drums := []
	for it in doc["items"]:
		if it["type"] in ["snare_drum", "rack_tom", "floor_tom"]:
			drums.append(it)
	assert_true(drums.size() >= 3, "snare, rack toms and floor tom")
	var t := _t("clip_on_drum_mic")
	var p := t.defaults()
	for i in drums.size():
		doc["items"].append({"id": "mic%d" % i, "type": t.id, "params": p, "placement": KitDoc.mount_placement(drums[i]["id"], "hoop", 0.5), "locked": false})
	var xforms: Dictionary = KitWorld.compute(doc)["xforms"]
	for i in drums.size():
		var drum: Dictionary = drums[i]
		var xf: Transform3D = xforms["mic%d" % i]
		var drum_xf: Transform3D = xforms[drum["id"]]
		var batter: Dictionary = PartRegistry.get_type(drum["type"]).strike_points(drum["params"])[0]
		var centre: Vector3 = drum_xf * (batter["pos"] as Vector3)
		var up: Vector3 = (drum_xf.basis * (batter["normal"] as Vector3)).normalized()
		var pos: Vector3 = xf * (t.front(p)["pos"] as Vector3)
		var dir: Vector3 = xf.basis * (t.front(p)["dir"] as Vector3)
		var off := rad_to_deg(dir.angle_to(centre - pos))
		assert_true(off < 25.0, "%s: %s° off the head centre" % [drum["type"], off])
		var height := (pos - centre).dot(up)
		assert_true(height > 0.0, drum["type"] + ": above the head")
		var hit := pos + dir * (height / -dir.dot(up))
		assert_true(hit.distance_to(centre) < float(batter["radius"]), "%s: its line lands on the head, %s m from the centre" % [drum["type"], hit.distance_to(centre)])


## Out past the stick zone (0.8 of the head's radius) even on a 6 in tom.
func test_clip_on_stays_outside_the_stick_zone() -> void:
	var zone := Units.to_m(6.0, "in") * 0.5 * 0.8
	var rim := Units.to_m(6.0, "in") * 0.5 + 0.0035
	var t := _t("clip_on_drum_mic")
	for tilt in [0.0, 45.0, 90.0]:
		var pos: Vector3 = t.front(_with(t.id, {"tilt": tilt}))["pos"]
		assert_true(rim + pos.z > zone, "tilt %s" % tilt)
