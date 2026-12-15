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


# --- reach -----------------------------------------------------------------

func test_ride_far_away_is_out_of_reach() -> void:
	var d := StarterKits.build("Rock 5-piece")
	_move_stand_of(d, "cymbal", "ride", 1.9, -0.2)
	var w := Reach.check(d, KitWorld.compute(d))
	assert_eq(w.size(), 1)
	assert_eq(w[0]["kind"], "reach")
	var ride_id := ""
	for it in d["items"]:
		if it["type"] == "cymbal" and it["params"]["kind"] == "ride":
			ride_id = it["id"]
	assert_has(w[0]["ids"], ride_id)
	assert_true(w[0]["message"].ends_with("is out of comfortable reach for a 5 ft 8.9 in drummer."), w[0]["message"])


func test_reach_message_uses_display_units() -> void:
	var d := StarterKits.build("Rock 5-piece")
	d["units"] = "cm"
	_move_stand_of(d, "cymbal", "ride", 1.9, -0.2)
	var w := Reach.check(d, KitWorld.compute(d))
	assert_true(w[0]["message"].ends_with("for a 175 cm drummer."), w[0]["message"])


func test_rock_kit_has_no_reach_warnings() -> void:
	var d := StarterKits.build("Rock 5-piece")
	d["drummer"]["visible"] = true
	assert_eq(Reach.check(d, KitWorld.compute(d)).size(), 0)


func test_reach_runs_with_the_figure_hidden_and_needs_a_throne() -> void:
	var d := StarterKits.build("Rock 5-piece")
	d["drummer"]["visible"] = false
	_move_stand_of(d, "cymbal", "ride", 1.9, -0.2)
	assert_eq(Reach.check(d, KitWorld.compute(d)).size(), 1)
	d["items"] = d["items"].filter(func(it: Dictionary) -> bool: return it["type"] != "throne")
	assert_eq(Reach.check(d, KitWorld.compute(d)).size(), 0)


func test_a_smaller_drummer_reaches_less() -> void:
	var d := StarterKits.build("Rock 5-piece")
	_move_stand_of(d, "cymbal", "ride", 1.05, -0.2)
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
	b.on(stand, "top", "cymbal", {"kind": "ride", "size": 24.0})
	var d := b.doc("Ride")
	var world := KitWorld.compute(d)
	var bd := BodyDims.compute(175, 0.56)
	var bow := _world_strike(d, world, "cymbal", "bow")
	var ring := Units.to_m(24.0, "in") * 0.5 * 0.75
	var dist := bow.distance_to(bd["shoulder_r"])
	assert_true(dist > bd["hand_reach"] and dist - ring < bd["hand_reach"], "setup: centre %.3f, reach %.3f" % [dist, bd["hand_reach"]])
	assert_eq(Reach.check(d, world).size(), 0)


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
	b.on(ride, "top", "cymbal", {"kind": "ride", "size": 20.0})
	b.on_floor("straight_cymbal_stand", 18, -60, 0, {"height": 185.0})
	var d := b.doc("Pole through ride")
	assert_eq(Overlap.check(d, KitWorld.compute(d)).size(), 1, "the second stand's upright passes through the ride")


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
