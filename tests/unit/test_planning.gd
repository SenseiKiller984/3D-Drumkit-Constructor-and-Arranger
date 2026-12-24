extends TestCase
## Planning checks: body sizes, reach, overlaps, out-of-range values and cable
## lengths, and the drummer figure that sits on the throne.


func _t(id: String) -> PartType:
	return PartRegistry.get_type(id)


func _first_of_type(doc: Dictionary, type_id: String) -> String:
	for it in doc["items"]:
		if it["type"] == type_id:
			return it["id"]
	return ""


## Moves the floor stand that holds the first `type_id` item whose `kind`
## param is `kind` to (x, z) in metres.
func _move_stand_of(doc: Dictionary, type_id: String, kind: String, x: float, z: float) -> void:
	for it in doc["items"]:
		if it["type"] == type_id and it["params"].get("kind", "") == kind:
			var stand := KitDoc.find_item(doc, it["placement"]["parent"])
			stand["placement"]["x"] = x
			stand["placement"]["z"] = z
			return
	fail("no %s of kind %s" % [type_id, kind])


func _two_floor_toms_at(x1: float, z1: float, x2: float, z2: float) -> Dictionary:
	var b := KitBuilder.new()
	b.on_floor("floor_tom", x1 * 100.0, z1 * 100.0)
	b.on_floor("floor_tom", x2 * 100.0, z2 * 100.0)
	return b.doc("Two toms")


func _world_strike(doc: Dictionary, world: Dictionary, type_id: String, strike_id: String) -> Vector3:
	var id := _first_of_type(doc, type_id)
	var it := KitDoc.find_item(doc, id)
	for sp in _t(type_id).strike_points(it["params"]):
		if sp["id"] == strike_id:
			return (world["xforms"][id] as Transform3D) * (sp["pos"] as Vector3)
	return Vector3.INF


# --- body ------------------------------------------------------------------

func test_body_dims_for_175cm() -> void:
	var b := BodyDims.compute(175, 0.56)
	assert_near(b["shoulder_r"].y, 0.56 + 0.5915, 0.001)
	assert_near(b["shoulder_r"].x, 0.2266, 0.001)
	assert_near(b["hand_reach"], 0.8742, 0.001)


func test_body_dims_are_symmetric_and_face_forward() -> void:
	var b := BodyDims.compute(180, 0.6)
	assert_near(b["hip_l"].x, -b["hip_r"].x, 1e-6)
	assert_near(b["shoulder_l"].x, -b["shoulder_r"].x, 1e-6)
	assert_true(b["eye"].z < 0.0, "eyes are in front of the hips")
	assert_near(b["seat_y"], 0.6, 1e-6)
	assert_near(b["min_hand_y"], 0.4, 1e-6)
	assert_near(b["foot_reach"], 0.95 * 0.53 * 1.8, 1e-6)


func test_mouth_is_below_and_in_front_of_the_eyes() -> void:
	var b := BodyDims.compute(175, 0.56)
	assert_vec_near(b["mouth"], Vector3(0, 0.56 + 0.405 * 1.75, -0.07 * 1.75), 1e-6)
	assert_true(b["mouth"].y < b["eye"].y and b["mouth"].z < b["eye"].z, "below and in front of the eyes")
	# Moved into the world with the throne, like the other points.
	var doc := KitDoc.new_doc()
	doc["items"].append({"id": "t", "type": "throne", "params": PartRegistry.get_type("throne").defaults(),
		"placement": KitDoc.floor_placement(0.5, 0.2, 90.0), "locked": false})
	var world := KitWorld.compute(doc)
	var body := BodyDims.for_kit(doc, world)
	var local := BodyDims.compute(175, Units.to_m(float(doc["items"][0]["params"]["seat_height"]), "cm"))
	assert_vec_near(body["mouth"], (world["xforms"]["t"] as Transform3D) * (local["mouth"] as Vector3), 1e-6)


# --- reach -----------------------------------------------------------------

func test_ride_far_away_is_out_of_reach() -> void:
	var d := StarterKits.build("Rock 5-piece")
	_move_stand_of(d, "ride_cymbal", "standard", 1.9, -0.2)
	var w := Reach.check(d, KitWorld.compute(d))
	assert_eq(w.size(), 1)
	assert_eq(w[0]["kind"], "reach")
	var ride_id := ""
	for it in d["items"]:
		if it["type"] == "ride_cymbal":
			ride_id = it["id"]
	assert_has(w[0]["ids"], ride_id)
	assert_true(w[0]["message"].ends_with("is out of comfortable reach for a 5 ft 8.9 in drummer."), w[0]["message"])


func test_reach_message_uses_display_units() -> void:
	var d := StarterKits.build("Rock 5-piece")
	d["units"] = "cm"
	_move_stand_of(d, "ride_cymbal", "standard", 1.9, -0.2)
	var w := Reach.check(d, KitWorld.compute(d))
	assert_true(w[0]["message"].ends_with("for a 175 cm drummer."), w[0]["message"])


func test_rock_kit_has_no_reach_warnings() -> void:
	var d := StarterKits.build("Rock 5-piece")
	d["drummer"]["visible"] = true
	assert_eq(Reach.check(d, KitWorld.compute(d)).size(), 0)


func test_reach_runs_with_the_figure_hidden_and_needs_a_throne() -> void:
	var d := StarterKits.build("Rock 5-piece")
	d["drummer"]["visible"] = false
	_move_stand_of(d, "ride_cymbal", "standard", 1.9, -0.2)
	assert_eq(Reach.check(d, KitWorld.compute(d)).size(), 1)
	d["items"] = d["items"].filter(func(it: Dictionary) -> bool: return it["type"] != "throne")
	assert_eq(Reach.check(d, KitWorld.compute(d)).size(), 0)


func test_a_smaller_drummer_reaches_less() -> void:
	var d := StarterKits.build("Rock 5-piece")
	_move_stand_of(d, "ride_cymbal", "standard", 1.05, -0.2)
	d["drummer"]["height_cm"] = 200.0
	var tall := Reach.check(d, KitWorld.compute(d)).size()
	d["drummer"]["height_cm"] = 150.0
	var short := Reach.check(d, KitWorld.compute(d)).size()
	assert_true(short > tall, "150 cm: %d warnings, 200 cm: %d" % [short, tall])


func test_a_pedal_under_the_throne_is_too_close() -> void:
	var b := KitBuilder.new()
	b.on_floor("throne", 0, 0)
	b.on_floor("kick_pedal", 10, -5)
	var d := b.doc("Cramped")
	var w := Reach.check(d, KitWorld.compute(d))
	assert_eq(w.size(), 1)
	assert_eq(w[0]["kind"], "reach")


func test_a_ring_within_reach_counts_even_if_its_centre_is_not() -> void:
	# A 24" ride whose centre is just out of reach is still playable on its near side.
	var b := KitBuilder.new()
	b.on_floor("throne", 0, 0)
	var stand := b.on_floor("straight_cymbal_stand", 23, -100, 0, {"height": 100.0})
	b.on(stand, "top", "ride_cymbal", {"size": 24.0})
	var d := b.doc("Ride")
	var world := KitWorld.compute(d)
	var bd := BodyDims.compute(175, 0.56)
	var bow := _world_strike(d, world, "ride_cymbal", "bow")
	var ring := Units.to_m(24.0, "in") * 0.5 * 0.75
	var dist := bow.distance_to(bd["shoulder_r"])
	assert_true(dist > bd["hand_reach"] and dist - ring < bd["hand_reach"], "setup: centre %.3f, reach %.3f" % [dist, bd["hand_reach"]])
	assert_eq(Reach.check(d, world).size(), 0)


## A splash on its own stand, moved sideways until the nearest point of it is
## `stretch` × hand_reach from the nearer shoulder.
func _splash_at(stretch: float) -> Dictionary:
	var b := KitBuilder.new()
	b.on_floor("throne", 0, 0)
	var stand := b.on_floor("straight_cymbal_stand", 90, -10, 0, {"height": 100.0, "tilt": 0.0})
	b.on(stand, "top", "splash_cymbal")
	var d := b.doc("Splash")
	var body := BodyDims.compute(175, 0.56)
	var target: float = stretch * float(body["hand_reach"])
	var dist := 0.0
	for i in 20:
		var world := KitWorld.compute(d)
		var it: Dictionary = d["items"][2]
		var xf: Transform3D = world["xforms"][it["id"]]
		var sp: Dictionary = _t("splash_cymbal").strike_points(it["params"])[0]
		var p := Reach.nearest_on_disc(xf * (sp["pos"] as Vector3), (xf.basis * (sp["normal"] as Vector3)).normalized(), sp["ring"], body["shoulder_r"])
		dist = p.distance_to(body["shoulder_r"])
		d["items"][1]["placement"]["x"] += target - dist
	assert_near(dist, target, 0.005, "setup")
	return d


func test_rarely_pieces_warn_only_past_a_stretch() -> void:
	var d := _splash_at(1.10)
	assert_eq(Importance.of(d, d["items"][2]), "rarely")
	assert_eq(Reach.check(d, KitWorld.compute(d)).size(), 0)
	d["items"][2]["importance"] = "sometimes"
	assert_eq(Reach.check(d, KitWorld.compute(d)).size(), 1)
	d = _splash_at(1.20)
	assert_eq(Reach.check(d, KitWorld.compute(d)).size(), 1)


# --- overlap ---------------------------------------------------------------

func test_two_toms_in_the_same_place_overlap() -> void:
	var d := _two_floor_toms_at(0.0, 0.0, 0.1, 0.0)
	var w := Overlap.check(d, KitWorld.compute(d))
	assert_eq(w.size(), 1)
	assert_eq(w[0]["kind"], "overlap")
	assert_eq(w[0]["ids"].size(), 2)
	assert_true(w[0]["message"].ends_with("."), w[0]["message"])
	d = _two_floor_toms_at(0.0, 0.0, 0.6, 0.0)
	assert_eq(Overlap.check(d, KitWorld.compute(d)).size(), 0)


func test_cymbal_resting_inside_its_stand_is_not_an_overlap() -> void:
	var d := StarterKits.build("Rock 5-piece")
	assert_eq(Overlap.check(d, KitWorld.compute(d)).size(), 0, str(Overlap.check(d, KitWorld.compute(d)).map(func(w: Dictionary) -> String: return w["message"])))


func test_a_stand_pole_through_a_drum_overlaps() -> void:
	var b := KitBuilder.new()
	b.on_floor("floor_tom", 0, 0)
	b.on_floor("straight_cymbal_stand", 0, 0, 0, {"height": 120.0})
	var d := b.doc("Pole")
	assert_eq(Overlap.check(d, KitWorld.compute(d)).size(), 1)


## Arms and clamps on a rack collide like any other piece: here a ride on
## its own stand sits level with a cymbal arm's bar, 10 cm off its middle.
func test_a_cymbal_arm_through_a_ride_overlaps() -> void:
	var b := KitBuilder.new()
	var rack := b.on_floor("drum_rack", 0, -65, 0, {"height": 100.0})
	var clamp := b.on(rack, "front_left", "multi_clamp", {}, 0.5)
	var arm := b.on(clamp, "out", "cymbal_arm")
	var d := b.doc("Arm")
	var world := KitWorld.compute(d)
	assert_true((world["xforms"] as Dictionary).has(arm), "the arm is on its clamp")
	var base: Vector3 = (world["xforms"][arm] as Transform3D).origin
	var top := KitWorld.socket_world(d, world, arm, "top", 0.5).origin
	var mid := (base + top) * 0.5
	var stand := b.on_floor("straight_cymbal_stand", mid.x * 100.0 + 10.0, mid.z * 100.0, 0, {"height": mid.y * 100.0, "tilt": 0.0})
	var ride := b.on(stand, "top", "ride_cymbal", {"size": 22.0})
	d = b.doc("Arm through a ride")
	var idx := KitDoc.index_of(d, stand)
	var y: float = (KitWorld.compute(d)["xforms"][ride] as Transform3D).origin.y
	d["items"][idx]["params"]["height"] = float(d["items"][idx]["params"]["height"]) + (mid.y - y) * 100.0
	world = KitWorld.compute(d)
	y = (world["xforms"][ride] as Transform3D).origin.y
	assert_true(absf(y - mid.y) < 0.01, "setup: the ride (%.3f m) is level with the bar (%.3f m)" % [y, mid.y])
	var w := Overlap.check(d, world)
	assert_true(w.any(func(x: Dictionary) -> bool: return x["ids"].has(arm) and x["ids"].has(ride)),
		"the ride cuts through the arm: %s" % str(w.map(func(x: Dictionary) -> String: return x["message"])))


## Whatever a clamp holds, set up as adding it to a rack does, clears the
## bar the clamp is on: it may touch its clamp, never the tube two steps up.
func test_clamped_pieces_clear_the_bar() -> void:
	for t in PartRegistry.all():
		if not t.mounts_on.has(Socket.CLAMP_OUT):
			continue
		var b := KitBuilder.new()
		var rack := b.on_floor("drum_rack", 0, -65, 0)
		var ids := {}
		for sp in PlanAdd.clamp_chain(b.doc(""), t.id, rack, "front_left", 0.5):
			var pl: Dictionary = sp["placement"]
			var on: String = ids[pl["parent_ref"]] if pl.has("parent_ref") else pl["parent"]
			ids[sp["ref"]] = b.on(on, pl["socket"], sp["type"], sp["params"], pl.get("along", 0.5), pl.get("spin", 0.0))
		assert_eq(ids.size(), 2, "%s goes on a clamp" % t.id)
		var d := b.doc(t.id)
		var w := Overlap.check(d, KitWorld.compute(d))
		assert_eq(w.size(), 0, "%s: %s" % [t.id, str(w.map(func(x: Dictionary) -> String: return x["message"]))])


## Adding a piece with the bass drum selected and the hoop route chosen, the
## way the app does it, twice over: each one goes on, clear of the drum and of
## what is already on the hoop (toms rise on their arm to clear the shell).
## Tube toms are too big for a hoop, so they get no hoop route.
func test_pieces_on_a_kick_hoop_clear_the_drum() -> void:
	var placed := {}
	for t in PartRegistry.all():
		if t.is_floor() or t.background or t.id.begins_with("fx_"):
			continue
		var b := KitBuilder.new()
		b.on_floor("throne", 0, 35)
		var kick := b.on_floor("kick_drum", 0, -40)
		var store := KitStore.new(b.doc(t.id))
		for i in 2:
			var plan := PlanAdd.plan(store.doc, t.id, kick, Vector2.ZERO, "multi_clamp", "hoop")
			var specs: Array = plan.get("specs", [])
			if specs.is_empty() or specs[0]["type"] != "hoop_clamp":
				break
			if store.add_items(specs, plan.get("updates", {}), true).is_empty():
				break
			placed[t.id] = i + 1
		var w := Overlap.check(store.doc, KitWorld.compute(store.doc))
		assert_eq(w.size(), 0, "%s: %s" % [t.id, str(w.map(func(x: Dictionary) -> String: return x["message"]))])
	for id in ["rack_tom", "frame_drum", "crash_cymbal", "cowbell", "hoop_clamp"]:
		assert_eq(placed.get(id, 0), 2, "two of %s go on the hoop" % id)
	var b := KitBuilder.new()
	var kick := b.on_floor("kick_drum", 0, -40)
	var d := b.doc("Kick")
	assert_false(placed.has("tube_toms"), "tube toms are too big for a hoop")
	assert_false(PlanAdd.routes(d, "tube_toms", kick).any(func(r: Dictionary) -> bool: return r["id"] == "hoop"), "no hoop route for tube toms")
	assert_true(PlanAdd.routes(d, "rack_tom", kick).any(func(r: Dictionary) -> bool: return r["id"] == "hoop"), "setup: rack toms have one")


func test_tilted_cylinders_that_cross_overlap() -> void:
	# A kick lies on its side; a floor tom pushed into its shell overlaps it.
	var b := KitBuilder.new()
	b.on_floor("kick_drum", 0, 0)
	b.on_floor("floor_tom", 0, 0)
	var d := b.doc("Crossed")
	assert_eq(Overlap.check(d, KitWorld.compute(d)).size(), 1)


func test_a_stand_pole_through_a_ride_overlaps() -> void:
	var b := KitBuilder.new()
	var ride := b.on_floor("straight_cymbal_stand", 0, -60, 0, {"tilt": 0.0})
	b.on(ride, "top", "ride_cymbal", {"size": 20.0})
	b.on_floor("straight_cymbal_stand", 18, -60, 0, {"height": 185.0})
	var d := b.doc("Pole through ride")
	var ride_id: String = d["items"][1]["id"]
	var second: String = d["items"][2]["id"]
	var w := Overlap.check(d, KitWorld.compute(d))
	assert_true(w.any(func(x: Dictionary) -> bool: return x["ids"].has(ride_id) and x["ids"].has(second)), "the second stand's upright passes through the ride")


func test_crossing_booms_overlap() -> void:
	var b := KitBuilder.new()
	b.on_floor("boom_cymbal_stand", 30, -60, 0, {"height": 120.0, "boom_length": 60.0, "boom_angle": 90.0, "boom_direction": 60.0})
	b.on_floor("boom_cymbal_stand", -30, -60, 0, {"height": 120.0, "boom_length": 60.0, "boom_angle": 90.0, "boom_direction": -60.0})
	var d := b.doc("Crossed booms")
	assert_eq(Overlap.check(d, KitWorld.compute(d)).size(), 1, "level booms at one height cross")


func _disc() -> Dictionary:
	return {"type": "cylinder", "center": Vector3(0, 1, 0), "axis": Vector3.UP, "radius": 0.25, "half_height": 0.005}


func _tube(a: Vector3, b: Vector3) -> Dictionary:
	return {"type": "capsule", "a": a, "b": b, "radius": 0.0125}


## Placed so that no sample point lands on the crossing.
func test_thin_shapes_overlap_exactly() -> void:
	assert_true(Overlap.shapes_overlap(_disc(), _tube(Vector3(0.18, 0.1, 0), Vector3(0.18, 2, 0))), "pole through a disc")
	assert_false(Overlap.shapes_overlap(_disc(), _tube(Vector3(0.28, 0, 0), Vector3(0.28, 2, 0))), "pole just outside the rim")
	assert_true(Overlap.shapes_overlap(_disc(), _tube(Vector3(-1, 1.015, 0), Vector3(1, 1.015, 0))), "tube resting on the disc")
	assert_false(Overlap.shapes_overlap(_disc(), _tube(Vector3(-1, 1.03, 0), Vector3(1, 1.03, 0))), "tube 1 cm above the disc")
	assert_true(Overlap.shapes_overlap(_tube(Vector3(-0.3, 1, 0), Vector3(0.7, 1, 0)), _tube(Vector3(0, 1, -0.3), Vector3(0, 1, 0.7))), "tubes crossing")
	assert_false(Overlap.shapes_overlap(_tube(Vector3(-0.5, 1, 0), Vector3(0.5, 1, 0)), _tube(Vector3(0, 1.05, -0.5), Vector3(0, 1.05, 0.5))), "tubes 5 cm apart")


func test_background_pieces_never_overlap() -> void:
	var b := KitBuilder.new()
	b.on_floor("drum_rug", 0, 0)
	b.on_floor("floor_tom", 0, 0)
	var d := b.doc("Rug")
	assert_eq(Overlap.check(d, KitWorld.compute(d)).size(), 0)


# --- range and cables ------------------------------------------------------

func test_free_mode_range_warning() -> void:
	var s := KitStore.new(StarterKits.build("Rock 5-piece"))
	s.set_setting("free_mode", true)
	s.update_params(_first_of_type(s.doc, "throne"), {"seat_height": 120.0})
	var w := KitWarnings.compute(s.doc, KitWorld.compute(s.doc))
	var range_w := w.filter(func(x: Dictionary) -> bool: return x["kind"] == "range")
	assert_eq(range_w.size(), 1)
	assert_eq(range_w[0]["message"], "Throne: Seat height is beyond what real hardware offers.")


func test_rock_kit_has_no_warnings_at_all() -> void:
	var d := StarterKits.build("Rock 5-piece")
	assert_eq(KitWarnings.compute(d, KitWorld.compute(d)).size(), 0)


func test_short_remote_hihat_cable_warns() -> void:
	var b := KitBuilder.new()
	var pedal := b.on_floor("remote_hihat_pedal", 60, 60, 0, {"cable_length": 100.0})
	b.on_floor("remote_hihat_top", -60, -40, 0, {"pedal": pedal})
	var d := b.doc("Remote")
	var w := KitWarnings.compute(d, KitWorld.compute(d)).filter(func(x: Dictionary) -> bool: return x["kind"] == "cable")
	assert_eq(w.size(), 1)
	assert_true(w[0]["message"].begins_with("Remote hi-hat cable is too short (needs "), w[0]["message"])
	assert_true(w[0]["message"].ends_with("has 3 ft 3.4 in)."), w[0]["message"])
	assert_eq(w[0]["ids"].size(), 2)


func test_long_enough_cable_is_fine() -> void:
	var b := KitBuilder.new()
	var pedal := b.on_floor("remote_hihat_pedal", 60, 60, 0, {"cable_length": 300.0})
	b.on_floor("remote_hihat_top", -60, -40, 0, {"pedal": pedal})
	var d := b.doc("Remote")
	var w := KitWarnings.compute(d, KitWorld.compute(d)).filter(func(x: Dictionary) -> bool: return x["kind"] == "cable")
	assert_eq(w.size(), 0)


# --- drummer figure --------------------------------------------------------

func test_drummer_feet_rest_on_the_pedals() -> void:
	var d := StarterKits.build("Rock 5-piece")
	d["drummer"]["visible"] = true
	var world := KitWorld.compute(d)
	var v := DrummerView.new()
	v.update_from(d, world)
	assert_true(v.visible)
	assert_vec_near(v.targets["foot_r"], _world_strike(d, world, "kick_pedal", "foot"), 0.001)
	assert_vec_near(v.targets["foot_l"], _world_strike(d, world, "hihat_stand", "foot"), 0.001)
	# The two-bone legs actually get there.
	assert_vec_near(v.ends["foot_r"], v.targets["foot_r"], 0.02)
	assert_vec_near(v.ends["foot_l"], v.targets["foot_l"], 0.02)
	v.free()


func test_left_foot_takes_the_slave_pedal_without_a_hihat_stand() -> void:
	var b := KitBuilder.new()
	b.on_floor("throne", 0, 35)
	var kick := b.on_floor("kick_drum", 8, -51)
	b.on(kick, "pedal", "kick_pedal", {"style": "double"})
	var d := b.doc("Double")
	d["drummer"]["visible"] = true
	var world := KitWorld.compute(d)
	var v := DrummerView.new()
	v.update_from(d, world)
	assert_vec_near(v.targets["foot_l"], _world_strike(d, world, "kick_pedal", "slave_foot"), 0.001)
	v.free()


func test_hands_rest_above_the_snare_and_reach_spheres_follow_the_setting() -> void:
	var d := StarterKits.build("Rock 5-piece")
	d["drummer"]["visible"] = true
	var world := KitWorld.compute(d)
	var snare := _world_strike(d, world, "snare_drum", "batter")
	var v := DrummerView.new()
	v.update_from(d, world)
	for hand in ["hand_l", "hand_r"]:
		var h: Vector3 = v.targets[hand]
		assert_true(h.y > snare.y, "%s above the snare" % hand)
		assert_true(Vector2(h.x - snare.x, h.z - snare.z).length() < 0.2, "%s over the snare" % hand)
	assert_false(v.reach_visible())
	d["drummer"]["show_reach"] = true
	v.update_from(d, world)
	assert_true(v.reach_visible())
	d["drummer"]["visible"] = false
	v.update_from(d, world)
	assert_false(v.visible)
	v.free()


func test_drummer_hides_without_a_throne() -> void:
	var d := KitDoc.new_doc()
	d["drummer"]["visible"] = true
	var v := DrummerView.new()
	v.update_from(d, KitWorld.compute(d))
	assert_false(v.visible)
	v.free()


## Overlap keeps each piece's world shapes between checks; they follow the
## piece when it moves or changes size under the same id.
func test_overlap_follows_a_piece_between_checks() -> void:
	var b := KitBuilder.new()
	b.on_floor("floor_tom", 0, 0, 0, {"diameter": 14.0})
	b.on_floor("floor_tom", 60, 0, 0, {"diameter": 14.0})
	var d := b.doc("Two toms")
	assert_eq(Overlap.check(d, KitWorld.compute(d)).size(), 0, "apart")
	d["items"][1]["placement"]["x"] = 0.3
	assert_eq(Overlap.check(d, KitWorld.compute(d)).size(), 1, "moved into the other")
	d["items"][1]["placement"]["x"] = 0.6
	assert_eq(Overlap.check(d, KitWorld.compute(d)).size(), 0, "moved back")
	d["items"][1]["params"]["diameter"] = 18.0
	d["items"][1]["placement"]["x"] = 0.42
	d["items"][0]["params"]["diameter"] = 18.0
	assert_eq(Overlap.check(d, KitWorld.compute(d)).size(), 1, "both grown, in place")
