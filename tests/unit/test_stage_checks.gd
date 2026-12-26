extends TestCase
## The stage's own warnings (StageChecks): a piece whose legs stand on two
## levels, a piece half off the top it stands on, and truss through a hall's
## lowered ceiling. The kit is never through its decks, the stage's gear is
## not in the kit's footprint, and Mirror flips the kit and its riser but
## leaves the stage and what is on it where they are.

const LEVEL_SLACK := 0.02


func before_each() -> void:
	Detail.set_level("normal")


## A metric kit on `mode` (a first visit's 8 × 6 m stage, 0.6 m high, in
## the Stage setting's 6 m hall with its walls off).
func _metric(mode := "stage") -> KitStore:
	var s := KitStore.new()
	s.set_setting("environment.deck_set", "metric")
	s.set_setting("environment.mode", mode)
	return s


## The Rock 5-piece, its floor pieces moved `dx` along X, on a metric
## `mode`.
func _rock(mode := "stage", dx := 0.0) -> KitStore:
	var doc := StarterKits.build("Rock 5-piece")
	for it: Dictionary in doc["items"]:
		if it["placement"]["kind"] == "floor":
			it["placement"]["x"] = float(it["placement"]["x"]) + dx
	var s := KitStore.new(doc)
	s.set_setting("environment.deck_set", "metric")
	s.set_setting("environment.mode", mode)
	return s


## StageChecks' warnings for `s`'s kit of `kind`.
func _checks(s: KitStore, kind: String) -> Array:
	return StageChecks.check(s.doc, KitWorld.compute(s.doc)).filter(func(w: Dictionary) -> bool: return w["kind"] == kind)


## The messages of `warnings` naming `id`.
func _about(warnings: Array, id: String) -> Array:
	return KitWarnings.for_item(warnings, id).map(func(w: Dictionary) -> String: return w["message"])


func _y(s: KitStore, id: String) -> float:
	return (KitWorld.compute(s.doc)["xforms"][id] as Transform3D).origin.y


## The XZ rectangle round piece `id`'s world shapes, from the points on
## their outsides (ModelShapes.extremes).
func _rect(s: KitStore, id: String) -> Rect2:
	var it := KitDoc.find_item(s.doc, id)
	var xf: Transform3D = KitWorld.compute(s.doc)["xforms"][id]
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for sh: Dictionary in Overlap.shapes_of(it, PartRegistry.get_type(it["type"]), xf):
		for p: Vector3 in ModelShapes.extremes(sh):
			lo = lo.min(Vector2(p.x, p.z))
			hi = hi.max(Vector2(p.x, p.z))
	return Rect2(lo, hi - lo)


## `r` shrunk 10% toward its centre.
func _shrunk(r: Rect2) -> Rect2:
	var c := r.get_center()
	var half := r.size * 0.45
	return Rect2(c - half, half * 2.0)


## The kit's own floor pieces in `s`: not the stage's, the room's or the rug.
func _kit_floor(s: KitStore) -> Array:
	return s.doc["items"].filter(func(it: Dictionary) -> bool:
		var t := PartRegistry.get_type(it["type"])
		return it["placement"]["kind"] == "floor" and not Setting.is_stage_type(it["type"]) \
			and not RoomPieces.is_room_piece(it) and not t.background)


func _name(s: KitStore, id: String) -> String:
	return PartRegistry.get_type(KitDoc.find_item(s.doc, id)["type"]).name.to_lower()


## A floor tom with its back legs on the riser and its front ones on the
## stage stands on two levels; moved onto the riser it doesn't; half over
## the riser's front edge from on it, it is half off the riser.
func test_floor_tom_on_two_levels() -> void:
	var s := _metric()
	s.set_setting("environment.riser.enabled", true)
	s.set_setting("environment.riser.width", 2.0)
	s.set_setting("environment.riser.depth", 2.0)
	s.set_setting("environment.riser.z", 1.0)
	var riser := StageSurface.outline(s.doc["environment"], ["the riser"])
	assert_near(riser.position.z, 0.0, 1e-6, "setup: the riser's front edge at z 0")
	assert_near(riser.end.y, 1.0, 1e-6, "setup: its top 1 m up, on the 0.6 m stage")
	var tom := s.add_item("floor_tom", KitDoc.floor_placement(0.0, -0.1))
	assert_true(tom != "", "setup: a floor tom")
	var legs := _shrunk(_rect(s, tom))
	assert_true(legs.position.y < -0.1 and legs.end.y > 0.05, "setup: its legs straddle the riser's front edge: %s" % legs)
	var warnings := KitWarnings.compute(s.doc, KitWorld.compute(s.doc))
	assert_eq(_about(warnings, tom), ["The floor tom's legs stand on two levels."], "in the kit's warnings")
	var level := _checks(s, "level")
	assert_eq(level.size(), 1, "one level warning: %s" % [level])
	if level.size() == 1:
		assert_eq(Array(level[0]["ids"]), [tom], "naming the floor tom")
	assert_eq(s.set_placement(tom, KitDoc.floor_placement(0.0, 1.0)), "", "setup: moved onto the riser")
	assert_eq(_checks(s, "level"), [], "all its legs on the riser")
	assert_eq(s.set_placement(tom, KitDoc.floor_placement(0.0, 0.1)), "", "setup: back to the riser's front edge, from on it")
	assert_eq(_about(_checks(s, "level"), tom), ["The floor tom is half off the riser."])


## A hi-hat stand by the stage's front edge (z -3) with its centre 0.1 m
## inside is half off the stage; with its centre 0.1 m outside, its back legs
## are up on the stage; well clear, on the ground, it stands on nothing but
## the ground.
func test_hihat_half_off_the_stage() -> void:
	var s := _metric()
	assert_near(StageSurface.outline(s.doc["environment"], ["the stage"]).position.z, -3.0, 1e-6, "setup: the front edge")
	var hh := s.add_item("hihat_stand", KitDoc.floor_placement(0.0, -2.9))
	assert_true(hh != "", "setup: a hi-hat stand")
	assert_near(_y(s, hh), 0.6, 1e-6, "setup: standing on the stage")
	assert_eq(_about(KitWarnings.compute(s.doc, KitWorld.compute(s.doc)), hh), ["The hi-hat stand is half off the stage."])
	assert_eq(s.set_placement(hh, KitDoc.floor_placement(0.0, -3.1)), "", "setup: just off it")
	assert_near(_y(s, hh), 0.0, 1e-6, "setup: standing on the ground")
	assert_eq(_about(_checks(s, "level"), hh), ["The hi-hat stand's legs stand on two levels."])
	assert_eq(s.set_placement(hh, KitDoc.floor_placement(0.0, -4.0)), "", "setup: clear of it")
	assert_eq(_checks(s, "level"), [], "on the ground: no warning")
	assert_eq(s.set_placement(hh, KitDoc.floor_placement(0.0, -1.0)), "", "setup: well on it")
	assert_eq(_checks(s, "level"), [], "on the stage: no warning")
	# A name with capitals of its own keeps them.
	var di := s.add_item("di_box", KitDoc.floor_placement(-3.98, 0.0))
	assert_true(di != "", "setup: a DI box at the left edge")
	assert_eq(_about(_checks(s, "level"), di), ["The DI box is half off the stage."])


## The Rock 5-piece in the middle of the stage, or anywhere on the Floor or
## outdoors, stands on one level.
func test_a_flat_kit_has_no_level_warning() -> void:
	assert_eq(_checks(_rock(), "level"), [], "on the stage")
	assert_eq(_checks(_rock("outdoor"), "level"), [], "outdoors")
	var floor := _rock("floor")
	floor.set_setting("environment.riser.enabled", true)
	assert_eq(_checks(floor, "level"), [], "on the Floor, even half on its riser: not a stage")
	assert_eq(StageChecks.check(floor.doc, KitWorld.compute(floor.doc)), [], "nothing at all off a stage")


## Review focus 4: the miked kit at the right of a 10 m stage, which then
## shrinks to 6 m and 4 m wide. Each piece on the stage stands on it; each
## past the new edge stands on the ground; each across it warns (half off
## the stage, or, standing on the ground, its legs on two levels); the mic
## cables come down off the stage with the kit; and nothing errors.
func test_shrinking_the_stage_under_the_kit() -> void:
	var s := _rock("stage", 3.5)
	s.set_setting("environment.stage.width", 10.0)
	var r := MicUp.run(s, KitWorld.compute(s.doc), MicUp.EVERY, false)
	assert_true(int(r["placed"]) > 0, "setup: the kit miked")
	var mics: Array = s.doc["items"].filter(func(it: Dictionary) -> bool: return Microphone.is_mic(it["type"]) and it["params"].get("plug", "") != "")
	assert_true(mics.size() > 0, "setup: mics plugged in")
	var halves := 0
	var stage := StageSurface.outline(s.doc["environment"], ["the stage"])
	for width: float in [10.0, 6.0, 4.0]:
		s.set_setting("environment.stage.width", width)
		var edge := width * 0.5
		assert_near(StageSurface.outline(s.doc["environment"], ["the stage"]).end.x, edge, 1e-6, "setup: %s m wide" % width)
		var world := KitWorld.compute(s.doc)
		var level: Array = StageChecks.check(s.doc, world).filter(func(w: Dictionary) -> bool: return w["kind"] == "level")
		for it: Dictionary in _kit_floor(s):
			var id: String = it["id"]
			var legs := _shrunk(_rect(s, id))
			if legs.position.y < stage.position.z + LEVEL_SLACK or legs.end.y > stage.end.z - LEVEL_SLACK:
				continue  # Out over the front or back edge (front of house): not this test's.
			var y: float = (world["xforms"][id] as Transform3D).origin.y
			var what := "%s m: the %s at x %.2f, legs %.2f..%.2f" % [width, _name(s, id), it["placement"]["x"], legs.position.x, legs.end.x]
			if legs.end.x < edge - LEVEL_SLACK:
				assert_near(y, 0.6, 1e-6, what + ": on the stage")
				assert_eq(_about(level, id), [], what + ": no warning")
			elif legs.position.x > edge + LEVEL_SLACK:
				assert_near(y, 0.0, 1e-6, what + ": past the edge, on the ground")
				assert_eq(_about(level, id), [], what + ": no warning")
			elif legs.position.x < edge - LEVEL_SLACK and legs.end.x > edge + LEVEL_SLACK:
				if float(it["placement"]["x"]) < edge:
					assert_near(y, 0.6, 1e-6, what + ": on the stage")
					assert_eq(_about(level, id), ["The %s is half off the stage." % _name(s, id)], what)
					halves += 1
				else:
					assert_near(y, 0.0, 1e-6, what + ": on the ground")
					assert_eq(_about(level, id), ["The %s's legs stand on two levels." % _name(s, id)], what)
		var from_mics := MicCables.runs(s.doc, world).filter(func(run: Dictionary) -> bool:
			return Microphone.is_mic(KitDoc.find_item(s.doc, run["from"]).get("type", "")))
		assert_eq(from_mics.size(), mics.size(), "%s m: a run per mic" % width)
		if width != 6.0:
			# The cables lie on the floor the kit stands on: the 10 m stage's
			# top (a cable's axis 1 cm up), then the ground.
			var floor_y := 0.61 if width == 10.0 else 0.01
			for run: Dictionary in from_mics:
				var low := INF
				for p: Vector3 in run["points"]:
					low = minf(low, p.y)
				assert_near(low, floor_y, 1e-5, "%s m: the %s's cable on the floor" % [width, _name(s, run["from"])])
	assert_true(halves > 0, "some piece was half off the stage as it shrank")


## The kit stands on its decks but never overlaps them: decks are background.
func test_kit_never_overlaps_its_deck() -> void:
	for build in ["auto", "decks"]:
		var s := _rock()
		s.set_setting("environment.riser.enabled", true)
		s.set_setting("environment.stage.build", build)
		var decks := {}
		for it: Dictionary in s.doc["items"]:
			if it["type"] == "stage_deck":
				decks[it["id"]] = true
		assert_true(decks.size() > 27, "setup: the stage's and the riser's decks, %s" % build)
		for w: Dictionary in Overlap.check(s.doc, KitWorld.compute(s.doc)):
			for id: String in w["ids"]:
				assert_false(decks.has(id), "%s: %s" % [build, w["message"]])


## The stage's gear, by the kit, is not in the kit's footprint.
func test_stage_gear_is_not_in_the_footprint() -> void:
	var s := _rock()
	var bare := Footprint.compute(s.doc, KitWorld.compute(s.doc))
	assert_true(bare.size.x > 1.0, "setup: the kit's footprint")
	var tower := s.add_item("truss_tower", KitDoc.floor_placement(4.6, 0.0), {"height": 4.0})
	var truss := s.add_item("box_truss", KitDoc.floor_placement(0.0, -3.6), {"trim": 3.0, "length": "3"})
	assert_true(tower != "" and truss != "", "setup: a tower by the stage and truss in front of it")
	assert_true(s.add_item("chain_hoist", KitDoc.mount_placement(truss, "top_pick", 0.5)) != "", "setup: a hoist on the truss")
	assert_eq(Footprint.compute(s.doc, KitWorld.compute(s.doc)), bare, "the same footprint")


## Mirror flips the kit and its riser across the throne's centre line, and
## each floor piece stands at the height of what is under it now. The
## stage's structure (an L laid Deck by deck), its truss, a tower, the hoist
## and the clamp on the truss stay exactly as they were.
func test_mirror_leaves_the_stage() -> void:
	var s := _rock()
	s.set_setting("environment.riser.enabled", true)
	s.set_setting("environment.riser.width", 2.0)
	s.set_setting("environment.riser.depth", 2.0)
	s.set_setting("environment.riser.x", 1.0)
	s.set_setting("environment.stage.build", "decks")
	for z in [-2.5, -1.5]:
		assert_true(s.add_item("stage_deck", KitDoc.floor_placement(5.0, z), {"size": "2x1", "height": 0.6}) != "", "setup: the L's foot at z %s" % z)
	var truss := s.add_item("box_truss", KitDoc.floor_placement(2.0, -4.5), {"trim": 3.0})
	var hoist := s.add_item("chain_hoist", KitDoc.mount_placement(truss, "top_pick", 0.3))
	var clamp := s.add_item("multi_clamp", KitDoc.mount_placement(truss, "bottom_front", 0.2))
	var tower := s.add_item("truss_tower", KitDoc.floor_placement(6.5, -5.0), {"height": 4.0})
	var stand := s.add_item("straight_cymbal_stand", KitDoc.floor_placement(5.0, -2.0))
	assert_true(truss != "" and hoist != "" and clamp != "" and tower != "" and stand != "", "setup: the rig, and a stand on the L")
	assert_near(_y(s, stand), 0.6, 1e-6, "setup: the stand on the L")
	var before := s.doc.duplicate(true)
	var kept := {}
	var kit := {}
	for it: Dictionary in before["items"]:
		if Setting.setting_pieces(before).has(it["id"]):
			if it.get("built", "") != "riser":
				kept[it["id"]] = it
		elif it["placement"]["kind"] == "floor":
			kit[it["id"]] = it
	for id in [truss, hoist, clamp, tower]:
		assert_true(kept.has(id), "setup: the %s is the stage's" % _name(s, id))
	s.mirror_kit()
	assert_false(s.doc == before, "mirrored")
	for id: String in kept:
		var now := KitDoc.find_item(s.doc, id)
		assert_eq(now, kept[id], "the %s stays exactly as it was" % _name(s, id))
	assert_eq(s.doc["environment"]["riser"]["x"], -1.0, "the riser's x flips")
	var risen := StageSurface.outline(s.doc["environment"], ["the riser"])
	assert_near(risen.get_center().x, -1.0, 1e-6, "its decks follow it")
	var world := KitWorld.compute(s.doc)
	for id: String in kit:
		var p: Dictionary = KitDoc.find_item(s.doc, id)["placement"]
		assert_near(float(p["x"]), -float(kit[id]["placement"]["x"]), 1e-9, "the %s flips" % _name(s, id))
		var y: float = (world["xforms"][id] as Transform3D).origin.y
		assert_near(y, KitWorld.surface_height(s.doc["environment"], p["x"], p["z"]), 1e-6, "the %s stands on what is under it now" % _name(s, id))
	assert_near(_y(s, stand), 0.0, 1e-6, "the stand, off the L's foot, on the ground")
	s.mirror_kit()
	assert_eq(s.doc["items"], before["items"], "mirrored twice: as it was")


## Lowering the hall under hung truss: the truss, the hoist on it and a tower
## each warn they go through the ceiling, walls on or off; raised again, the
## warnings go. Outdoors there is no ceiling.
func test_a_lowered_ceiling_warns_about_the_rig() -> void:
	var s := _metric()
	assert_near(float(s.doc["environment"]["room"]["height"]), 6.0, 1e-9, "setup: the Stage's 6 m hall")
	var truss := s.add_item("box_truss", KitDoc.floor_placement(0.0, -5.0), {"trim": 5.0})
	var hoist := s.add_item("chain_hoist", KitDoc.mount_placement(truss, "top_pick", 0.5))
	var tower := s.add_item("truss_tower", KitDoc.floor_placement(6.0, -5.0), {"height": 5.5})
	assert_true(truss != "" and hoist != "" and tower != "", "setup: hung truss and a tower")
	assert_eq(_checks(s, "rig"), [], "under the ceiling")
	s.set_setting("environment.room.height", 5.5)
	assert_near(float(s.doc["environment"]["room"]["height"]), 5.5, 1e-9, "setup: lowered, never refused")
	var rig := _checks(s, "rig")
	assert_eq(rig.map(func(w: Dictionary) -> Array: return Array(w["ids"])), [[hoist]], "5.5 m: only the hoist's 0.4 m body is through")
	assert_eq(_about(KitWarnings.compute(s.doc, KitWorld.compute(s.doc)), hoist), ["The chain hoist goes through the ceiling."], "in the kit's warnings")
	s.set_setting("environment.room.height", 5.0)
	rig = _checks(s, "rig")
	assert_eq(_about(rig, truss), ["The box truss goes through the ceiling."], "5 m: the truss too")
	assert_eq(_about(rig, hoist), ["The chain hoist goes through the ceiling."])
	assert_eq(_about(rig, tower), ["The truss tower goes through the ceiling."], "and the tower")
	assert_eq(rig.size(), 3)
	s.set_setting("environment.room.enabled", true)
	assert_eq(_checks(s, "rig").size(), 3, "walls on or off")
	s.set_setting("environment.room.height", 6.0)
	assert_eq(_checks(s, "rig"), [], "raised again: no warnings")
	var out := _metric("outdoor")
	var high := out.add_item("truss_tower", KitDoc.floor_placement(6.0, -8.0), {"height": 10.0})
	assert_true(high != "", "setup: a 10 m tower outdoors")
	assert_eq(_checks(out, "rig"), [], "outdoors there's no ceiling")


## The riser's decks of `s`'s kit past the edge of what stands under them:
## any of their corners over less than their base.
func _riser_off(s: KitStore) -> int:
	var env: Dictionary = s.doc["environment"]
	var n := 0
	for it: Dictionary in s.doc["items"]:
		if it.get("built", "") == "riser":
			var r := StageDecks.footprint_of(it).grow(-0.01)
			var base := float(it["params"]["base"])
			for c in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]:
				if StageSurface.under(env["surface"], c.x, c.y, float(it["params"]["height"])) < base - 1e-6:
					n += 1
					break
	return n


## Built for you keeps the whole riser on the stage: its left/right and
## front/back stop where its decks reach the stage's edge, and the Kit tab's
## rows read where they stopped. On a 6 m stage a 3 x 3 m riser asked 2.5 m
## right stops at 1.5 m, and one asked 5 m forward at the front edge; a
## narrower stage brings it in with it. A riser that can't fit, and one
## Deck by deck hung past a deck's edge, warn "The drum riser is half off
## the stage."
func test_the_riser_stays_on_the_stage() -> void:
	const HALF_OFF := "The drum riser is half off the stage."
	var s := _rock()
	s.set_setting("environment.stage.width", 6.0)
	s.set_setting("environment.riser.enabled", true)
	s.set_setting("environment.riser.width", 3.0)
	s.set_setting("environment.riser.depth", 3.0)
	var panel := KitSettingsPanel.new()
	panel.build(s)
	s.set_setting("environment.riser.x", 2.5)
	s.set_setting("environment.riser.z", -5.0)
	panel.refresh()
	var riser: Dictionary = s.doc["environment"]["riser"]
	assert_eq([riser["x"], riser["z"]], [1.5, -1.5], "stopped at the stage's right and front edges")
	assert_eq([panel.fields["environment.riser.x"].value, panel.fields["environment.riser.z"].value], [1.5, -1.5], "the rows read where it stopped")
	assert_eq(_riser_off(s), 0, "no riser deck past the stage's edge")
	assert_eq(_checks(s, "level").filter(func(w: Dictionary) -> bool: return w["message"] == HALF_OFF), [], "nothing to warn")
	s.set_setting("environment.stage.width", 4.0)
	assert_eq(s.doc["environment"]["riser"]["x"], 0.5, "a narrower stage brings it in")
	assert_eq(_riser_off(s), 0)
	s.set_setting("environment.stage.width", 2.0)
	assert_eq(s.doc["environment"]["riser"]["x"], 0.0, "a riser wider than the stage stands in its middle")
	var half: Array = _checks(s, "level").filter(func(w: Dictionary) -> bool: return w["message"] == HALF_OFF)
	assert_eq(half.size(), 1, "and warns once: %s" % [half])
	if half.size() == 1:
		assert_eq((half[0]["ids"] as PackedStringArray).size(), _riser_off(s), "naming its decks past the edge")
	# Deck by deck the riser goes where it is set, and warns past an edge.
	var d := _rock()
	d.set_setting("environment.stage.build", "decks")
	d.set_setting("environment.riser.enabled", true)
	d.set_setting("environment.riser.x", 3.8)
	assert_eq(d.doc["environment"]["riser"]["x"], 3.8, "Deck by deck: not stopped")
	assert_true(_riser_off(d) > 0, "setup: riser decks past the stage's edge")
	var msgs := _checks(d, "level").map(func(w: Dictionary) -> String: return w["message"])
	assert_has(msgs, HALF_OFF, "warned")
	panel.free()
