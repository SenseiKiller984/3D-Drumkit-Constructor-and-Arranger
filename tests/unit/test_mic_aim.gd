extends TestCase
## Solving a stand or a rim clip so that a mic's front sits where it is wanted
## and points the way it should.


func before_each() -> void:
	Detail.set_level("normal")


## The world front {"pos", "dir"} of mic `id`.
func _front(doc: Dictionary, id: String) -> Dictionary:
	var it := KitDoc.find_item(doc, id)
	var front: Dictionary = PartRegistry.get_type(it["type"]).front(it["params"])
	var t: Transform3D = KitWorld.compute(doc)["xforms"][id]
	return {"pos": t * (front["pos"] as Vector3), "dir": (t.basis * (front["dir"] as Vector3)).normalized()}


func _degrees_between(a: Vector3, b: Vector3) -> float:
	return rad_to_deg(a.normalized().angle_to(b.normalized()))


## `kit` with the on_boom answer's stand and mic added, checked as the app
## adds them. Returns {"doc", "mic"}.
func _add_boom(kit: Dictionary, stand_type: String, mic_type: String, r: Dictionary) -> Dictionary:
	var s := KitStore.new(kit)
	var added := s.try_add([
		{"ref": "s", "type": stand_type, "params": r["stand"]["params"], "placement": r["stand"]["placement"]},
		{"type": mic_type, "params": r["mic"]["params"], "placement": {"kind": "mount", "parent_ref": "s", "socket": "clip", "spin": r["mic"]["spin"]}},
	])
	assert_eq(added["reason"], "")
	return {"doc": added["work"], "mic": added["ids"][1] if added["ids"].size() > 1 else ""}


## Rock and its snare: {"doc", "world", "snare", "centre" (batter, world),
## "up", "radius"}.
func _rock_snare() -> Dictionary:
	var doc := StarterKits.build("Rock 5-piece")
	var world := KitWorld.compute(doc)
	var snare: Dictionary = doc["items"].filter(func(it: Dictionary) -> bool: return it["type"] == "snare_drum")[0]
	var strike: Dictionary = PartRegistry.get_type("snare_drum").strike_points(snare["params"])[0]
	var t: Transform3D = world["xforms"][snare["id"]]
	return {"doc": doc, "world": world, "snare": snare["id"], "centre": t * (strike["pos"] as Vector3),
		"up": t.basis.y.normalized(), "radius": strike["radius"]}


## The spot `height` above the head, `share` of its radius out toward the
## hoop's point at `along`.
func _over_head(k: Dictionary, along: float, share: float, height: float) -> Vector3:
	var hoop := KitWorld.socket_world(k["doc"], k["world"], k["snare"], "hoop", along)
	return k["centre"] + hoop.basis.z.normalized() * (k["radius"] * share) + k["up"] * height


func test_spin_tilt_points_the_front_along_dir() -> void:
	var bases := [Basis.IDENTITY, Basis(Vector3.UP, 1.1), Basis(Vector3(1, 0, 1).normalized(), 2.0),
		Socket.frame(Vector3.ZERO, Vector3(0.3, -0.2, 0.9)).basis]
	# Directions in the socket's own space, up to 90° from its Y.
	var locals := [Vector3.UP, Vector3(1, 1, 0), Vector3(0, 0.2, -1), Vector3(-0.7, 0.1, 0.3), Vector3(0, 0, 1)]
	for basis: Basis in bases:
		for local: Vector3 in locals:
			var dir := basis * local.normalized()
			var st := MicAim.spin_tilt(basis, dir)
			assert_true(st.y >= 0.0 and st.y <= 90.0, "tilt %s" % st.y)
			var got := basis * Basis(Vector3.UP, deg_to_rad(st.x)) * Basis(Vector3.RIGHT, deg_to_rad(st.y)) * Vector3.UP
			assert_vec_near(got, dir, 1e-4)


func test_spin_tilt_past_90_degrees_is_nan() -> void:
	var st := MicAim.spin_tilt(Basis.IDENTITY, Vector3(1, -0.1, 0))
	assert_true(is_nan(st.x) and is_nan(st.y), str(st))


func test_on_boom_puts_the_front_on_target() -> void:
	var target := Vector3(0.2, 0.75, -0.1)
	var dir := (Vector3(0, 0.62, -0.1) - target).normalized()
	var kit := KitDoc.new_doc()
	var foot := Vector2(0.8, 0.2)
	var r := MicAim.on_boom("boom_mic_stand", foot, "instrument_mic", target, dir, kit["environment"])
	assert_false(r.is_empty())
	if r.is_empty():
		return
	assert_eq(r["stand"]["placement"], KitDoc.floor_placement(foot.x, foot.y))
	var added := _add_boom(kit, "boom_mic_stand", "instrument_mic", r)
	var front := _front(added["doc"], added["mic"])
	assert_vec_near(front["pos"], target, 0.005)
	assert_true(_degrees_between(front["dir"], dir) < 1.0, "dir %s" % front["dir"])


func test_on_boom_measures_the_pivot_from_the_floor_under_the_foot() -> void:
	var kit := KitDoc.new_doc()
	var riser: Dictionary = kit["environment"]["riser"]
	riser.merge({"enabled": true, "x": 0.8, "z": 0.2, "width": 1.0, "depth": 1.0, "height": 0.4}, true)
	StageRules.sync(kit)
	var target := Vector3(0.2, 1.15, -0.1)
	var dir := (Vector3(0, 1.02, -0.1) - target).normalized()
	var r := MicAim.on_boom("boom_mic_stand", Vector2(0.8, 0.2), "instrument_mic", target, dir, kit["environment"])
	assert_false(r.is_empty())
	if r.is_empty():
		return
	var added := _add_boom(kit, "boom_mic_stand", "instrument_mic", r)
	assert_vec_near(_front(added["doc"], added["mic"])["pos"], target, 0.005)


func test_on_boom_out_of_reach_is_empty() -> void:
	var env: Dictionary = KitDoc.new_doc()["environment"]
	assert_eq(MicAim.on_boom("boom_mic_stand", Vector2(0, 0), "instrument_mic", Vector3(3, 1.0, 0), Vector3.DOWN, env), {})
	# Within the boom's reach, but it would have to aim back past square to it.
	assert_eq(MicAim.on_boom("boom_mic_stand", Vector2(0, 0), "instrument_mic", Vector3(0.6, 1.2, 0), Vector3.LEFT, env), {})


func test_on_rim_aims_at_the_head_centre() -> void:
	var k := _rock_snare()
	var front_at := _over_head(k, 0.5, 0.9, 0.04)
	var r := MicAim.on_rim(k["doc"], k["world"], k["snare"], "hoop", 0.5, "instrument_mic", k["centre"], front_at)
	assert_false(r.is_empty())
	if r.is_empty():
		return
	assert_eq(r["clip"]["placement"], KitDoc.mount_placement(k["snare"], "hoop", 0.5))
	assert_near(absf(r["mic"]["spin"]), 180.0, 0.1, "turned back down at the head")
	assert_true(r["mic"]["params"]["tilt"] > 0.0)
	var added := KitStore.new(k["doc"]).try_add([
		{"ref": "c", "type": "drum_rim_clip", "params": r["clip"]["params"], "placement": r["clip"]["placement"]},
		{"type": "instrument_mic", "params": r["mic"]["params"], "placement": {"kind": "mount", "parent_ref": "c", "socket": "clip", "spin": r["mic"]["spin"]}},
	])
	assert_eq(added["reason"], "")
	if added["ids"].size() < 2:
		return
	var front := _front(added["work"], added["ids"][1])
	assert_vec_near(front["pos"], front_at, 0.005)
	assert_true(_degrees_between(front["dir"], k["centre"] - front["pos"]) < 2.0, "dir %s" % front["dir"])


func test_on_rim_out_of_reach_is_empty() -> void:
	var k := _rock_snare()
	# Over the middle of the head: the arm only leans outward.
	assert_eq(MicAim.on_rim(k["doc"], k["world"], k["snare"], "hoop", 0.5, "instrument_mic", k["centre"], _over_head(k, 0.5, 0.1, 0.04)), {})
	# Past the longest arm.
	assert_eq(MicAim.on_rim(k["doc"], k["world"], k["snare"], "hoop", 0.5, "instrument_mic", k["centre"], _over_head(k, 0.5, 0.9, 0.4)), {})
	# Round the hoop from the clip, where its arm can't go.
	assert_eq(MicAim.on_rim(k["doc"], k["world"], k["snare"], "hoop", 0.5, "instrument_mic", k["centre"], _over_head(k, 0.6, 0.9, 0.04)), {})


func test_on_rim_tilts_a_clip_on_at_the_head_centre() -> void:
	var k := _rock_snare()
	var r := MicAim.on_rim(k["doc"], k["world"], k["snare"], "hoop", 0.5, "clip_on_drum_mic", k["centre"])
	assert_eq(r.keys(), ["mic"])
	assert_eq(r["mic"]["placement"], KitDoc.mount_placement(k["snare"], "hoop", 0.5))
	var added := KitStore.new(k["doc"]).try_add([{"type": "clip_on_drum_mic", "params": r["mic"]["params"], "placement": r["mic"]["placement"]}])
	assert_eq(added["reason"], "")
	if added["ids"].is_empty():
		return
	var front := _front(added["work"], added["ids"][0])
	assert_true(_degrees_between(front["dir"], k["centre"] - front["pos"]) < 0.1, "dir %s" % front["dir"])
	# Nothing above the drum is within its tilt: it stops at the nearest end.
	var up := MicAim.on_rim(k["doc"], k["world"], k["snare"], "hoop", 0.5, "clip_on_drum_mic", k["centre"] + k["up"])
	assert_eq(up["mic"]["params"]["tilt"], 0.0)
