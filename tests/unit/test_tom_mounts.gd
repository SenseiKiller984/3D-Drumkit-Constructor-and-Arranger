extends TestCase
## Toms sit on top of their arm with the rod running up into the bracket, at a
## playing height; on a bass drum they go on the shell mount or a hoop clamp.

const IN := 0.0254


func _t(id: String) -> PartType:
	return PartRegistry.get_type(id)


func _types_of(plan: Dictionary) -> Array:
	return plan["specs"].map(func(s: Dictionary) -> String: return s["type"])


## A throne and a 22" kick without a shell mount.
func _kick_store(tom_mount := false) -> KitStore:
	var b := KitBuilder.new()
	b.on_floor("throne", 0, 35)
	b.on_floor("kick_drum", 0, -50, 0, {"tom_mount": tom_mount})
	var s := KitStore.new(b.doc("Kick"))
	return s


func _kick_id(s: KitStore) -> String:
	for it in s.doc["items"]:
		if it["type"] == "kick_drum":
			return it["id"]
	return ""


## World height of each rack tom's batter head.
func _head_heights(doc: Dictionary) -> Array:
	var xf: Dictionary = KitWorld.compute(doc)["xforms"]
	var out := []
	for it in doc["items"]:
		if it["type"] == "rack_tom":
			var sp: Dictionary = _t("rack_tom").strike_points(it["params"])[0]
			out.append((xf[it["id"]] * (sp["pos"] as Vector3)).y)
	return out


func test_rack_tom_rod_end_is_the_mount_point() -> void:
	var t := _t("rack_tom")
	for depth in [5.0, 9.0, 16.0]:
		var p := t.defaults()
		p["depth"] = depth
		var r: float = float(p["diameter"]) * IN * 0.5
		var h: float = depth * IN
		var off := t.mount_offset(p)
		assert_vec_near(off * Vector3(0, -(h * 0.5 + RackTom.ROD_GAP), -(r + 0.03)), Vector3.ZERO, 0.0005, "depth %s" % depth)
		assert_true(off.origin.y - h * 0.5 >= 0.02, "the shell clears the arm at depth %s" % depth)


func test_rack_tom_rod_reaches_below_the_shell() -> void:
	var t := _t("rack_tom")
	var p := t.defaults()
	var h := float(p["depth"]) * IN
	var n := t.build(p)
	var b := MeshKit.aabb_of(n)
	n.free()
	assert_true(b.position.y <= -(h * 0.5 + RackTom.ROD_GAP) + 0.001, "rod bottom at %s" % b.position.y)


func test_rock_kit_rack_toms_are_at_playing_height() -> void:
	for y in _head_heights(StarterKits.build("Rock 5-piece")):
		assert_true(y > 0.84 and y < 0.97, "head at %s m" % y)


func test_tom_with_its_own_stand_is_at_playing_height() -> void:
	var s := KitStore.new(KitDoc.new_doc())
	s.add_items(PlanAdd.plan(s.doc, "rack_tom", "", Vector2(0, -0.5))["specs"])
	var heads := _head_heights(s.doc)
	assert_eq(heads.size(), 1)
	assert_true(heads[0] > 0.85 and heads[0] < 1.0, "head at %s m" % heads[0])


func test_tom_on_a_rack_is_at_playing_height() -> void:
	var b := KitBuilder.new()
	b.on_floor("throne", 0, 40)
	var rack := b.on_floor("drum_rack", 0, -60)
	var s := KitStore.new(b.doc("Rack"))
	s.add_items(PlanAdd.plan(s.doc, "rack_tom", rack, Vector2.ZERO)["specs"])
	var heads := _head_heights(s.doc)
	assert_true(heads[0] > 0.9 and heads[0] < 1.12, "head at %s m" % heads[0])


func test_kick_offers_the_shell_mount_or_a_hoop_clamp() -> void:
	var s := _kick_store()
	var ids: Array = PlanAdd.routes(s.doc, "rack_tom", _kick_id(s)).map(func(r: Dictionary) -> String: return r["id"])
	assert_eq(ids, ["shell", "hoop"])


func test_other_selections_have_a_single_way() -> void:
	var b := KitBuilder.new()
	var rack := b.on_floor("drum_rack", 0, -60)
	var stand := b.on_floor("boom_cymbal_stand", 50, -60)
	var d := b.doc("x")
	assert_true(PlanAdd.routes(d, "rack_tom", rack).size() <= 1)
	assert_true(PlanAdd.routes(d, "crash_cymbal", stand).size() <= 1)
	assert_true(PlanAdd.routes(d, "rack_tom", "").size() <= 1)


func test_shell_route_turns_on_the_mount_and_adds_a_holder() -> void:
	var s := _kick_store()
	var kick := _kick_id(s)
	var plan := PlanAdd.plan(s.doc, "rack_tom", kick, Vector2.ZERO, "multi_clamp", "shell")
	assert_eq(_types_of(plan), ["double_tom_holder", "rack_tom"])
	assert_eq(plan["updates"], {kick: {"tom_mount": true}})
	var ids := s.add_items(plan["specs"], plan["updates"])
	assert_eq(ids.size(), 2)
	assert_true(KitDoc.find_item(s.doc, kick)["params"]["tom_mount"])
	var holder := KitDoc.find_item(s.doc, ids[0])
	assert_eq(holder["placement"]["parent"], kick)
	assert_eq(holder["placement"]["socket"], "mount")
	assert_eq(KitDoc.find_item(s.doc, ids[1])["placement"]["socket"], "post_left", "the first tom goes on the left")
	assert_true(KitWorld.compute(s.doc)["orphans"].is_empty())
	s.undo()
	assert_false(KitDoc.find_item(s.doc, kick)["params"]["tom_mount"], "one undo turns the mount back off")
	assert_eq(s.doc["items"].size(), 2)


func test_second_tom_goes_on_the_free_holder_post() -> void:
	var s := _kick_store()
	var kick := _kick_id(s)
	var first := PlanAdd.plan(s.doc, "rack_tom", kick, Vector2.ZERO, "multi_clamp", "shell")
	s.add_items(first["specs"], first["updates"])
	var second := PlanAdd.plan(s.doc, "rack_tom", kick, Vector2.ZERO, "multi_clamp", "shell")
	assert_eq(_types_of(second), ["rack_tom"])
	assert_eq(second["specs"][0]["placement"]["socket"], "post_right")
	s.add_items(second["specs"], second.get("updates", {}))
	var ids: Array = PlanAdd.routes(s.doc, "rack_tom", kick).map(func(r: Dictionary) -> String: return r["id"])
	assert_eq(ids, ["hoop"], "a full holder leaves only the hoop")


## With every spot on the hoop taken, the hoop route is no longer offered,
## and asking for it says there is no room instead of clamping the tom
## somewhere it doesn't fit.
func test_a_full_hoop_says_there_is_no_room() -> void:
	var s := _kick_store()
	var kick := _kick_id(s)
	for sid in PlanAdd.HOOP_SOCKETS:
		for a in PlanAdd.HOOP_ALONG:
			assert_eq(s.add_items([{"ref": "c", "type": "hoop_clamp", "params": {}, "placement": KitDoc.mount_placement(kick, sid, a, 0.0)}]).size(), 1, "setup: clamp at %s %s" % [sid, a])
	var ids: Array = PlanAdd.routes(s.doc, "rack_tom", kick).map(func(r: Dictionary) -> String: return r["id"])
	assert_eq(ids, ["shell"], "only the shell mount is left")
	var plan := PlanAdd.plan(s.doc, "rack_tom", kick, Vector2.ZERO, "multi_clamp", "hoop")
	assert_eq(plan.get("error", ""), "There's no room on the bass drum hoop for the rack tom.")


func test_shell_mounted_toms_face_the_drummer() -> void:
	var s := _kick_store(true)
	var kick := _kick_id(s)
	for i in 2:
		var plan := PlanAdd.plan(s.doc, "rack_tom", kick, Vector2.ZERO, "multi_clamp", "shell")
		s.add_items(plan["specs"], plan.get("updates", {}))
	var world := KitWorld.compute(s.doc)
	var throne: Vector3 = world["xforms"][KitDoc.first_throne(s.doc)["id"]].origin
	for it in s.doc["items"]:
		if it["type"] == "rack_tom":
			var xf: Transform3D = world["xforms"][it["id"]]
			var to_throne := (throne - xf.origin) * Vector3(1, 0, 1)
			var hang := xf.basis.z * Vector3(1, 0, 1)
			assert_true(hang.normalized().dot(to_throne.normalized()) > 0.9, "tom hangs toward the throne")
			assert_true(xf.basis.y.normalized().dot(Vector3.UP) > 0.85, "tom is upright")
	for y in _head_heights(s.doc):
		assert_true(y > 0.84 and y < 0.97, "head at %s m" % y)


func test_hoop_route_clamps_an_arm_to_the_batter_hoop() -> void:
	var s := _kick_store()
	var kick := _kick_id(s)
	var plan := PlanAdd.plan(s.doc, "rack_tom", kick, Vector2.ZERO, "multi_clamp", "hoop")
	assert_eq(_types_of(plan), ["hoop_clamp", "tom_arm", "rack_tom"])
	assert_eq(plan["specs"][0]["placement"]["parent"], kick)
	assert_eq(plan["specs"][0]["placement"]["socket"], "hoop_left", "the first hoop tom goes on the left")
	assert_false(plan.has("updates") and not plan["updates"].is_empty(), "the shell is left alone")
	var ids := s.add_items(plan["specs"])
	var xf: Transform3D = KitWorld.compute(s.doc)["xforms"][ids[2]]
	assert_true(xf.basis.y.normalized().dot(Vector3.UP) > 0.85, "tom is upright")
	var second := PlanAdd.plan(s.doc, "rack_tom", kick, Vector2.ZERO, "multi_clamp", "hoop")
	assert_eq(second["specs"][0]["placement"]["socket"], "hoop_right")


func test_store_applies_param_updates_with_new_items() -> void:
	var s := _kick_store()
	var kick := _kick_id(s)
	var before: int = s.doc["items"].size()
	var bad := s.add_items([{"ref": "a", "type": "tom_arm", "params": {}, "placement": KitDoc.mount_placement(kick, "mount", 0.5, 0)}])
	assert_eq(bad.size(), 0, "no mount without the update")
	var ok := s.add_items([{"ref": "a", "type": "tom_arm", "params": {}, "placement": KitDoc.mount_placement(kick, "mount", 0.5, 0)}], {kick: {"tom_mount": true}})
	assert_eq(ok.size(), 1)
	assert_eq(s.doc["items"].size(), before + 1)


## Two toms (12" then 13") added to a kick by `route`; returns their world transforms.
func _two_kick_toms(route: String) -> Array:
	var s := _kick_store()
	var kick := _kick_id(s)
	var ids := []
	for i in 2:
		var plan := PlanAdd.plan(s.doc, "rack_tom", kick, Vector2.ZERO, "multi_clamp", route)
		var made := s.add_items(plan["specs"], plan.get("updates", {}))
		ids.append(made[-1])
	s.update_params(ids[1], {"diameter": 13.0, "depth": 10.0})
	var world := KitWorld.compute(s.doc)
	return [world["xforms"][ids[0]], world["xforms"][ids[1]], s.doc, world]


func test_kick_mounted_toms_sit_side_by_side() -> void:
	for route in ["shell", "hoop"]:
		var r := _two_kick_toms(route)
		var a: Transform3D = r[0]
		var b: Transform3D = r[1]
		var gap := Vector2(a.origin.x - b.origin.x, a.origin.z - b.origin.z).length()
		assert_true(gap >= (6.0 + 6.5) * IN + 0.01, "%s: tom centres %.3f m apart" % [route, gap])
		assert_true(a.origin.x < 0.0 and b.origin.x > 0.0, "%s: first tom on the left" % route)


func test_kick_mounted_toms_lean_toward_the_drummer() -> void:
	for route in ["shell", "hoop"]:
		var r := _two_kick_toms(route)
		for xf in [r[0], r[1]]:
			var up: Vector3 = (xf as Transform3D).basis.y.normalized()
			assert_true(up.dot(Vector3.UP) > 0.95, "%s: tom tilts %.1f°" % [route, rad_to_deg(acos(up.dot(Vector3.UP)))])
			var lean := Vector3(up.x, 0, up.z)
			assert_true(lean.length() > 0.05 and lean.normalized().z > 0.8, "%s: head faces the drummer (lean %s)" % [route, lean])


func test_hoop_clamp_holds_its_arm_upright() -> void:
	var r := _two_kick_toms("hoop")
	var doc: Dictionary = r[2]
	var world: Dictionary = r[3]
	for it in doc["items"]:
		if it["type"] == "hoop_clamp":
			var s := _t("hoop_clamp").socket(it["params"], "out")
			var axis: Vector3 = (world["xforms"][it["id"]] * s.pose(0.0)).basis.y.normalized()
			assert_true(axis.dot(Vector3.UP) > 0.99, "arm receiver points %s" % axis)
