extends TestCase
## Mic stands, the drum rim clip, the holders mics come on, and the overlap
## rule for mics held on a drum.

## id: [height min, max, default, boom min, max, default] in cm (boom 0 = none).
const STANDS := {
	"round_base_mic_stand": [85.0, 160.0, 150.0, 0.0, 0.0, 0.0],
	"boom_mic_stand": [90.0, 170.0, 120.0, 45.0, 80.0, 70.0],
	"short_boom_mic_stand": [25.0, 60.0, 40.0, 30.0, 50.0, 40.0],
	"overhead_boom_stand": [130.0, 250.0, 200.0, 60.0, 120.0, 100.0],
}


func before_each() -> void:
	Detail.set_level("normal")


func _socket(t: PartType, p: Dictionary, id: String) -> Socket:
	return t.socket(p, id)


func _of_type(doc: Dictionary, type: String) -> Dictionary:
	for it in doc["items"]:
		if it["type"] == type:
			return it
	return {}


func _add(doc: Dictionary, id: String, type: String, parent: String, socket: String, along: float = 0.5, over: Dictionary = {}) -> void:
	var p := PartRegistry.get_type(type).defaults().merged(over, true)
	doc["items"].append({"id": id, "type": type, "params": p, "placement": KitDoc.mount_placement(parent, socket, along), "locked": false})


func test_stand_types() -> void:
	for id in STANDS:
		var t := PartRegistry.get_type(id)
		assert_true(t is MicStand, id)
		if t == null:
			continue
		assert_eq([t.category, t.subcategory], ["sound", "Mic stands & clips"], id)
		assert_eq(Array(t.mounts_on), ["floor"], id)
	assert_eq(PartRegistry.get_type("round_base_mic_stand").name, "Mic stand, round base")
	assert_eq(PartRegistry.get_type("boom_mic_stand").name, "Boom mic stand")
	assert_eq(PartRegistry.get_type("short_boom_mic_stand").name, "Short boom mic stand")
	assert_eq(PartRegistry.get_type("overhead_boom_stand").name, "Overhead boom stand")


func test_stand_ranges_match_the_spec() -> void:
	for id in STANDS:
		var t := PartRegistry.get_type(id)
		var want: Array = STANDS[id]
		var h := t.param("height")
		assert_eq([h.unit, h.min_value, h.max_value, h.default_value], ["cm", want[0], want[1], want[2]], id)
		var boom: bool = want[5] > 0.0
		for key in ["boom_length", "boom_angle", "boom_direction", "leg_spread", "braced"]:
			assert_eq(t.param(key) != null, boom, "%s %s" % [id, key])
		assert_eq(t.param("counterweight") != null, id == "overhead_boom_stand", id)
		assert_true(t.param("hardware") != null, id + " finish")
		if not boom:
			continue
		var l := t.param("boom_length")
		assert_eq([l.unit, l.min_value, l.max_value, l.default_value], ["cm", want[3], want[4], want[5]], id)
		var a := t.param("boom_angle")
		assert_eq([a.min_value, a.max_value, a.default_value], [0.0, 135.0, 90.0], id)
		var d := t.param("boom_direction")
		assert_eq([d.min_value, d.max_value, d.default_value, d.mirror], [-180.0, 180.0, 0.0, "negate"], id)
	assert_eq(PartRegistry.get_type("overhead_boom_stand").param("counterweight").default_value, true)
	assert_eq(PartRegistry.get_type("boom_mic_stand").param("leg_spread").default_value, 60.0)
	assert_eq(PartRegistry.get_type("short_boom_mic_stand").param("leg_spread").default_value, 40.0)
	assert_eq(PartRegistry.get_type("overhead_boom_stand").param("leg_spread").default_value, 80.0)


func test_round_base_is_a_25_cm_disc_with_the_clip_on_top() -> void:
	var t := PartRegistry.get_type("round_base_mic_stand")
	var p := t.defaults()
	var root := t.build(p)
	var box := MeshKit.aabb_of(root)
	root.free()
	assert_near(box.size.x, 0.25, 0.005)
	assert_near(box.size.z, 0.25, 0.005)
	assert_near(box.position.y, 0.0, 0.002)
	var clip := _socket(t, p, "clip")
	assert_eq(clip.kind, Socket.MIC_CLIP)
	assert_vec_near(clip.pose(0.0).origin, Vector3(0, 1.50, 0), 1e-4)
	assert_vec_near(clip.pose(0.0).basis.y, Vector3.UP, 1e-4)


func test_boom_clip_is_at_the_boom_tip() -> void:
	var t := PartRegistry.get_type("boom_mic_stand")
	var p := t.defaults()
	var clip := _socket(t, p, "clip")
	assert_eq(clip.kind, Socket.MIC_CLIP)
	assert_vec_near(clip.pose(0.0).origin, Vector3(0, 1.20, 0) + HardwareCommon.arm_dir(90, 0) * 0.70, 1e-4)
	assert_vec_near(clip.pose(0.0).basis.y, HardwareCommon.arm_dir(90, 0), 1e-4)
	p = p.merged({"boom_angle": 30.0, "boom_direction": 90.0, "height": 100.0, "boom_length": 50.0}, true)
	clip = _socket(t, p, "clip")
	assert_vec_near(clip.pose(0.0).origin, Vector3(0, 1.0, 0) + HardwareCommon.arm_dir(30, 90) * 0.50, 1e-4)
	assert_vec_near(clip.pose(0.0).basis.y, HardwareCommon.arm_dir(30, 90), 1e-4)


func test_cable_path_runs_down_to_the_floor() -> void:
	for id in STANDS:
		var t := PartRegistry.get_type(id) as MicStand
		var p := t.defaults()
		var path := t.cable_path(p)
		assert_true(path.size() >= 2, id)
		assert_vec_near(path[0], _socket(t, p, "clip").pose(0.0).origin, 1e-5, id + " starts at the clip")
		assert_near(path[path.size() - 1].y, 0.0, 1e-6, id + " ends on the floor")
		for i in range(1, path.size()):
			assert_true(path[i].y <= path[i - 1].y + 1e-6, "%s point %d climbs" % [id, i])


func test_rim_clip_params() -> void:
	var t := PartRegistry.get_type("drum_rim_clip")
	assert_true(t is RimClip)
	assert_eq([t.name, t.category, t.subcategory], ["Drum rim clip", "sound", "Mic stands & clips"])
	assert_eq(Array(t.mounts_on), [Socket.HOOP])
	var l := t.param("arm_length")
	assert_eq([l.label, l.unit, l.min_value, l.max_value, l.default_value], ["Arm length", "cm", 8.0, 15.0, 10.0])
	var a := t.param("arm_lean")
	assert_eq([a.label, a.unit, a.min_value, a.max_value, a.default_value], ["Arm lean", "deg", 0.0, 90.0, 45.0])


func test_rim_clip_arm_goes_up_and_out() -> void:
	var t := PartRegistry.get_type("drum_rim_clip") as RimClip
	for spec in [[10.0, 45.0], [8.0, 0.0], [15.0, 90.0]]:
		var p := t.defaults().merged({"arm_length": spec[0], "arm_lean": spec[1]}, true)
		var lean := deg_to_rad(spec[1])
		var want: Vector3 = Vector3(0, 0.01, 0) + Vector3(0, cos(lean), sin(lean)) * (spec[0] / 100.0)
		var pose := _socket(t, p, "clip").pose(0.0)
		assert_vec_near(pose.origin, want, 1e-5, str(spec))
		assert_vec_near(pose.basis.y, Vector3(0, 0, -1), 1e-5, str(spec))
		assert_vec_near(pose.basis.z, Vector3(0, 1, 0), 1e-5, str(spec))
		assert_vec_near(pose.basis.x, pose.basis.y.cross(pose.basis.z), 1e-5, str(spec))
		var path := t.cable_path(p)
		assert_eq(path.size(), 2)
		assert_vec_near(path[0], want, 1e-5, "the clip")
		assert_vec_near(path[1], Vector3.ZERO, 1e-5, "then the clamp")


## Where the snare's rim clip holds, measured in the drum's own frame (the
## starter kit's snare is tilted); with the basket level, in the world too.
func test_rim_clip_on_a_snare_holds_the_mic_over_the_rim() -> void:
	for level in [false, true]:
		var doc := StarterKits.build("Rock 5-piece")
		var snare := _of_type(doc, "snare_drum")
		if level:
			KitDoc.find_item(doc, snare["placement"]["parent"])["params"]["tilt"] = 0.0
		_add(doc, "clip", "drum_rim_clip", snare["id"], "hoop", 0.5)
		var st := PartRegistry.get_type("snare_drum")
		var hoop := st.socket(snare["params"], "hoop")
		var radius := hoop.length() / TAU
		var at := hoop.pose(0.0)
		var centre := at.origin - at.basis.z * radius
		var xforms: Dictionary = KitWorld.compute(doc)["xforms"]
		var drum_xf: Transform3D = xforms[snare["id"]]
		var t := PartRegistry.get_type("drum_rim_clip")
		var world: Transform3D = (xforms["clip"] as Transform3D) * _socket(t, t.defaults(), "clip").pose(0.0)
		var pos: Vector3 = drum_xf.affine_inverse() * world.origin - centre
		var axis: Vector3 = drum_xf.basis.inverse() * world.basis.y
		assert_true(pos.y > 0.05, "above the hoop: %s" % pos.y)
		assert_true(Vector2(pos.x, pos.z).length() > radius + 0.03, "outside the hoop")
		assert_near(axis.y, 0.0, 1e-4, "level with the head")
		assert_vec_near(axis, -Vector3(pos.x, 0, pos.z).normalized(), 1e-4, "points at the drum's centre")
		if level:
			assert_near(world.basis.y.y, 0.0, 1e-4, "level")
			var to := drum_xf * centre - world.origin
			to.y = 0.0
			assert_vec_near(world.basis.y, to.normalized(), 1e-4, "at the centre")


func _touch(doc: Dictionary, a: String, b: String) -> bool:
	var world := KitWorld.compute(doc)
	var shapes := []
	for id in [a, b]:
		var it := KitDoc.find_item(doc, id)
		var xf: Transform3D = world["xforms"][id]
		shapes.append(ModelShapes.of(PartRegistry.get_type(it["type"]), it["params"]).map(func(s: Dictionary) -> Dictionary: return Overlap.to_world(s, xf)))
	for sa in shapes[0]:
		for sb in shapes[1]:
			if Overlap.shapes_overlap(sa, sb):
				return true
	return false


func test_mics_on_rim_clips_do_not_count_as_through_their_drum() -> void:
	var doc := StarterKits.build("Rock 5-piece")
	var snare: String = _of_type(doc, "snare_drum")["id"]
	# Flat and short, so that the mic's grille reaches down onto the rim.
	_add(doc, "clip", "drum_rim_clip", snare, "hoop", 0.5, {"arm_length": 8.0, "arm_lean": 90.0})
	_add(doc, "mic", "instrument_mic", "clip", "clip", 0.5)
	assert_true(_touch(doc, "mic", snare), "the mic's shapes reach the drum's")
	for w in Overlap.check(doc, KitWorld.compute(doc)):
		var ids: PackedStringArray = w["ids"]
		assert_false(ids.has(snare) and (ids.has("clip") or ids.has("mic")), w["message"])


func test_adding_a_mic_from_the_catalog_brings_its_stand() -> void:
	var r := PlanAdd.plan(KitDoc.new_doc(), "instrument_mic", "", Vector2.ZERO)
	assert_false(r.has("error"), str(r.get("error", "")))
	if r.has("error"):
		return
	var store := KitStore.new(KitDoc.new_doc())
	var ids := store.add_items(r["specs"], r.get("updates", {}), true)
	assert_eq(ids.size(), 2)
	if ids.size() != 2:
		return
	var stand := KitDoc.find_item(store.doc, ids[0])
	var mic := KitDoc.find_item(store.doc, ids[1])
	assert_eq([stand["type"], mic["type"]], ["boom_mic_stand", "instrument_mic"])
	assert_eq([mic["placement"]["parent"], mic["placement"]["socket"]], [ids[0], "clip"])


func test_default_holders() -> void:
	assert_eq(PartRegistry.get_type("kick_mic").default_holder, "short_boom_mic_stand")
	assert_eq(PartRegistry.get_type("vocal_mic").default_holder, "round_base_mic_stand")
	assert_eq(PartRegistry.get_type("instrument_mic").default_holder, "boom_mic_stand")
	assert_eq(PartRegistry.get_type("pencil_condenser").default_holder, "boom_mic_stand")
	assert_eq(PartRegistry.get_type("large_diaphragm_condenser").default_holder, "boom_mic_stand")
	assert_eq(PartRegistry.get_type("clip_on_drum_mic").default_holder, "")


func test_tilt_turns_the_front_about_the_clip() -> void:
	var t := PartRegistry.get_type("instrument_mic") as Microphone
	for tilt in [0.0, 30.0]:
		var b := KitBuilder.new()
		var stand := b.on_floor("boom_mic_stand", 20, -30, 35, {"boom_angle": 70.0})
		var mic := b.on(stand, "clip", "instrument_mic", {"tilt": tilt})
		var doc := b.doc("t")
		var xforms: Dictionary = KitWorld.compute(doc)["xforms"]
		var st := PartRegistry.get_type("boom_mic_stand")
		var axis: Vector3 = (xforms[stand] as Transform3D).basis * _socket(st, KitDoc.find_item(doc, stand)["params"], "clip").pose(0.0).basis.y
		var dir: Vector3 = (xforms[mic] as Transform3D).basis * (t.front(KitDoc.find_item(doc, mic)["params"])["dir"] as Vector3)
		assert_near(rad_to_deg(dir.angle_to(axis)), tilt, 0.5, "tilt %s" % tilt)
