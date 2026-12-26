extends TestCase
## How the kit sounds outdoors (OutdoorSound): the free field from the kit's
## level at 1 m, the roof canopy's roof and its back wall's scrim bouncing
## sound back as image sources, at the drummer's ears and in the crowd in
## front of the stage; the mics verdict, hearing protection and the tip that
## swaps a solid back wall for a drape. And the Room page outdoors.

const NO_WALLS := "Outdoors: no walls to ring or boom"
const OPEN_AIR := "Open air: nothing bounces back."
const BOUNCES := "What the stage bounces back"
## The note outdoors, the plan's wording; indoors RoomAnalysis.ESTIMATES.
const OUTDOOR_NOTE := "Estimates from standard formulas, not a measurement."
const TODAYS_NOTE := "Estimates from standard room formulas, not a measurement. Dampeners change how the room sounds, not how much sound gets out."
## The share of the sound each surface sends back.
const SHARE := {"roof": 0.90, "mesh": 0.15, "solid": 0.95, "drape": 0.35}

var _made: Array[Node] = []


## The Rock 5-piece outdoors, on a first visit's 8 × 6 m metric stage, 0.6 m
## high, its front edge at z = -3.
func _outdoor() -> KitStore:
	var s := KitStore.new(StarterKits.build("Rock 5-piece"))
	s.set_setting("environment.deck_set", "metric")
	s.set_setting("environment.mode", "outdoor")
	return s


## The kit's own floor pieces, not the stage's.
func _kit_floor(s: KitStore) -> PackedStringArray:
	var setting := Setting.setting_pieces(s.doc)
	var out := PackedStringArray()
	for it: Dictionary in s.doc["items"]:
		if it["placement"]["kind"] == "floor" and not setting.has(it["id"]):
			out.append(it["id"])
	return out


## Deck by deck, the kit moved 2.2 m back on the stage, under a 10 × 6.6 m
## roof canopy (6 m clear) whose back wall is just behind the stage's back
## edge, with one scrim of `kind` hung on that wall: the drummer's back is
## about half a metre from it. [store, canopy id, scrim id].
func _close_wall(kind: String) -> Array:
	var s := _outdoor()
	assert_vec_near(Vector3(0.0, 0.0, s.move_floor(_kit_floor(s), 0.0, 2.2).y), Vector3(0.0, 0.0, 2.2), 1e-9, "setup: the kit 2.2 m back")
	s.set_setting("environment.stage.build", "decks")
	var canopy := s.add_item("roof_canopy", KitDoc.floor_placement(0.0, -0.29), {"depth": 6.6})
	assert_true(canopy != "", "setup: a canopy over the stage")
	var back := s.add_item("scrim_wall", KitDoc.mount_placement(canopy, "back_wall", 0.5), {"kind": kind})
	assert_true(back != "", "setup: a %s scrim on its back wall" % kind)
	return [s, canopy, back]


func _result(s: KitStore) -> Dictionary:
	return RoomAnalysis.compute(s.doc, KitWorld.compute(s.doc))


func _level(r: Dictionary, name: String) -> Dictionary:
	for l: Dictionary in r["levels"]:
		if l["name"] == name:
			return l
	return {}


## The bounce line whose text starts with `start`, or {}.
func _bounce(r: Dictionary, start: String) -> Dictionary:
	for b: Dictionary in r["bounces"]:
		if (b["text"] as String).begins_with(start):
			return b
	return {}


func _centroid(points: PackedVector3Array) -> Vector3:
	var sum := Vector3.ZERO
	for p in points:
		sum += p
	return sum / points.size()


func _log10(x: float) -> float:
	return log(x) / log(10.0)


## The dB the scrim `scrim_id` (sending back `share`) adds at each of the
## drummer's ears, mirrored in the plane of its world pose: [left, right].
func _wall_adds(s: KitStore, scrim_id: String, share: float) -> Array:
	var world := KitWorld.compute(s.doc)
	var src := _centroid(RoomModel.sources(s.doc, world))
	var xf: Transform3D = world["xforms"][scrim_id]
	var n := xf.basis.z.normalized()
	var image := src - 2.0 * n.dot(src - xf.origin) * n
	var out := []
	for ear in RoomModel.ears(s.doc, world):
		var direct := maxf(ear.distance_to(src), 1.0)
		var bounce := maxf(ear.distance_to(image), 1.0)
		out.append(10.0 * _log10(1.0 + share * direct * direct / (bounce * bounce)))
	return out


func _keep(n: Node) -> void:
	Engine.get_main_loop().root.add_child(n)
	_made.append(n)


func _free() -> void:
	for n in _made:
		n.queue_free()
	_made.clear()


func _panel(s: KitStore) -> RoomPanel:
	var p := RoomPanel.new()
	_keep(p)
	p.build(s)
	return p


func _labels(n: Node) -> Array:
	return n.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)


func _sections(p: RoomPanel) -> Array:
	var out := []
	for l: Label in p.find_children("*", "Label", true, false):
		if l.theme_type_variation == &"SectionLabel":
			out.append(l.text)
	return out


func test_level_falls_6_db_per_doubling() -> void:
	assert_near(OutdoorSound.level(100.0, 2.0) - OutdoorSound.level(100.0, 4.0), 6.0206, 0.001)
	assert_near(OutdoorSound.level(100.0, 0.5), 100.0)
	assert_near(OutdoorSound.level(110.0, 10.0), 90.0, 1e-9, "20 dB down at 10 m")


func test_no_ringing_outdoors() -> void:
	var s := _outdoor()
	for walls in [false, true]:
		s.set_setting("environment.room.enabled", walls)
		var r := _result(s)
		var what := "the Walls switch %s" % ("on" if walls else "off")
		assert_true(r.get("enabled", false), what + ": outdoors the sound is always worked out")
		assert_true(r.get("outdoor", false), what + ": as outdoor sound")
		assert_true(r.get("has_kit", false), what + ": of the kit")
		for key in ["rt", "ringing", "booms", "clusters", "gaps", "echoes", "spots"]:
			assert_false(r.has(key), "%s: no %s outdoors" % [what, key])
		assert_eq(r["levels"].map(func(l: Dictionary) -> String: return l["name"]), ["Left ear", "Right ear", "Front row", "Middle", "Back row"], what)
		var p := _panel(s)
		p.show_results(r)
		var labels := _labels(p)
		assert_has(labels, NO_WALLS)
		assert_false(labels.has("Ringing") or labels.has("Booms"), what + ": no ringing or booms on the page")
		assert_false(labels.any(func(t: String) -> bool: return t.contains(" Hz · ")), what + ": no boom rows")
		for l: Dictionary in r["levels"]:
			assert_has(labels, "%s · %d dB" % [l["name"], l["db"]])
		assert_has(labels, BOUNCES)
		assert_has(labels, OPEN_AIR)
		assert_has(labels, r["verdict"]["title"])
		_free()
	# Indoors the room is worked out as before.
	s.set_setting("environment.mode", "stage")
	s.set_setting("environment.room.enabled", true)
	var hall := _result(s)
	assert_true(hall.has("rt") and not hall.has("outdoor"), "back on the indoor stage the hall rings")


func test_back_wall_kinds_bounce_in_order() -> void:
	var setup := _close_wall("solid")
	var s: KitStore = setup[0]
	var back: String = setup[2]
	var adds := {}
	for kind in ["solid", "drape", "mesh"]:
		s.update_params(back, {"kind": kind})
		assert_eq(KitDoc.find_item(s.doc, back)["params"]["kind"], kind, "setup: a %s back wall" % kind)
		var r := _result(s)
		var b := _bounce(r, "The %s back wall adds " % kind)
		assert_false(b.is_empty(), "%s: the back wall bounces: %s" % [kind, r["bounces"]])
		if b.is_empty():
			continue
		adds[kind] = float(b["db"])
		assert_eq(b["text"], "The %s back wall adds %.1f dB at your ears." % [kind, b["db"]], kind)
		# Mirrored in the scrim's own plane, at one of the ears.
		var want := _wall_adds(s, back, SHARE[kind])
		assert_true(adds[kind] >= minf(want[0], want[1]) - 1e-6 and adds[kind] <= maxf(want[0], want[1]) + 1e-6,
			"%s: %.4f dB, as an image source at the ears (%.4f, %.4f)" % [kind, adds[kind], want[0], want[1]])
	if adds.size() == 3:
		assert_true(adds["solid"] > adds["drape"] and adds["drape"] > adds["mesh"] and adds["mesh"] > 0.0, "solid > drape > mesh > 0: %s" % adds)


func test_open_air_bounces_nothing() -> void:
	var s := _outdoor()
	var r := _result(s)
	assert_eq(r["bounces"], [{"text": OPEN_AIR, "db": 0.0}], "no canopy")
	# Free field: each level is the kit's level at 1 m, 6 dB down a doubling.
	var world := KitWorld.compute(s.doc)
	var src := _centroid(RoomModel.sources(s.doc, world))
	var ears := RoomModel.ears(s.doc, world)
	for i in 2:
		var l: Dictionary = r["levels"][i]
		assert_near(float(l["distance"]), ears[i].distance_to(src), 1e-6, l["name"])
		assert_eq(l["db"], roundi(OutdoorSound.level(100.0, ears[i].distance_to(src))), l["name"])
	for l: Dictionary in r["levels"]:
		assert_eq(l["db"], roundi(OutdoorSound.level(100.0, float(l["distance"]))), "%s in the open" % l["name"])
	# A canopy far from the kit bounces nothing back to it either.
	s.set_setting("environment.stage.build", "decks")
	assert_true(s.add_item("roof_canopy", KitDoc.floor_placement(0.0, 20.0)) != "", "setup: a canopy behind the stage")
	assert_eq(_result(s)["bounces"], [{"text": OPEN_AIR, "db": 0.0}], "a canopy not over the kit")


func _texts(r: Dictionary) -> Array:
	return r["bounces"].map(func(b: Dictionary) -> String: return b["text"])


## Under a roof each surface that bounces back to the drummer has its line,
## however little it sends: Built for you's canopy, 6 m clear with mesh
## walls, sends next to nothing to the ears, so both read "under 0.1 dB".
func test_a_canopy_overhead_never_reads_open_air() -> void:
	var s := _outdoor()
	s.set_setting("environment.stage.canopy", true)
	var canopies: Array = s.doc["items"].filter(func(it: Dictionary) -> bool: return it["type"] == "roof_canopy")
	assert_eq(canopies.size(), 1, "setup: one canopy")
	assert_eq([canopies[0]["params"]["width"], canopies[0]["params"]["depth"], canopies[0]["params"]["clear"]], [9.2, 7.2, 6.0], "setup: Built for you's canopy, 6 m clear")
	var back := ""
	for it: Dictionary in s.doc["items"]:
		if it["type"] == "scrim_wall":
			assert_eq(it["params"]["kind"], "mesh", "setup: mesh walls")
			if it["placement"]["socket"] == "back_wall":
				back = it["id"]
	var r := _result(s)
	assert_eq(_texts(r), ["The roof adds under 0.1 dB at your ears.", "The mesh back wall adds under 0.1 dB at your ears."], "the roof's line and the back wall's")
	for b: Dictionary in r["bounces"]:
		assert_true(float(b["db"]) > 0.0 and float(b["db"]) < 0.05, "%s: %s dB" % [b["text"], b["db"]])
	assert_false(_texts(r).has(OPEN_AIR), "no open air under a roof")
	var p := _panel(s)
	p.show_results(r)
	var labels := _labels(p)
	for text: String in _texts(r):
		assert_has(labels, text)
	assert_false(labels.has(OPEN_AIR), "the page doesn't say open air either")
	_free()
	# A bounce of 0.05 dB or more keeps its tenths.
	s.update_params(back, {"kind": "solid"})
	var solid := _result(s)
	var b := _bounce(solid, "The solid back wall adds ")
	assert_true(float(b.get("db", 0.0)) >= 0.05, "setup: the solid wall sends 0.05 dB or more: %s" % [solid["bounces"]])
	assert_eq(_texts(solid), ["The roof adds under 0.1 dB at your ears.", "The solid back wall adds %.1f dB at your ears." % b.get("db", 0.0)])


## Deck by deck, with the kit outside the canopy's footprint: when neither
## its roof nor its back wall reaches the drummer, it is open air. Behind
## the stage, its back wall faces the kit and still reaches.
func test_the_kit_outside_the_canopy_hears_open_air() -> void:
	var s := _outdoor()
	s.set_setting("environment.stage.build", "decks")
	var canopy := s.add_item("roof_canopy", KitDoc.floor_placement(30.0, 0.0))
	assert_true(canopy != "", "setup: a canopy beside the stage")
	var back := s.add_item("scrim_wall", KitDoc.mount_placement(canopy, "back_wall", 0.5))
	assert_true(back != "", "setup: with a back wall")
	var world := KitWorld.compute(s.doc)
	var it := KitDoc.find_item(s.doc, canopy)
	var src := _centroid(RoomModel.sources(s.doc, world))
	assert_false(RoofCanopy.covers(it, src.x, src.z), "setup: the kit outside its footprint")
	for ear in RoomModel.ears(s.doc, world):
		assert_false(RoofCanopy.covers(it, ear.x, ear.z), "setup: the drummer outside it")
	assert_eq(_result(s)["bounces"], [{"text": OPEN_AIR, "db": 0.0}], "the kit beside the canopy: open air")
	var p := _panel(s)
	p.show_results(_result(s))
	assert_has(_labels(p), OPEN_AIR)
	_free()
	assert_eq(s.set_placement(canopy, KitDoc.floor_placement(0.0, 20.0)), "", "setup: the canopy behind the stage")
	it = KitDoc.find_item(s.doc, canopy)
	assert_false(RoofCanopy.covers(it, src.x, src.z), "setup: still outside its footprint")
	assert_eq(_texts(_result(s)), ["The mesh back wall adds under 0.1 dB at your ears."], "its roof sends nothing, its back wall a little")


## The roof is the canopy's footprint, so it bounces down onto the stage and
## the front of the crowd, not to the back of it. A low bare canopy over the
## kit: the roof is all that bounces.
func test_the_roof_bounces_on_stage_not_far_out() -> void:
	var s := _outdoor()
	s.set_setting("environment.stage.build", "decks")
	var canopy := s.add_item("roof_canopy", KitDoc.floor_placement(0.0, 0.0), {"width": 10.0, "depth": 8.0, "clear": 4.0})
	assert_true(canopy != "", "setup: a low canopy")
	var r := _result(s)
	assert_eq(r["bounces"].size(), 1, "one bounce: %s" % [r["bounces"]])
	var b := _bounce(r, "The roof adds ")
	assert_false(b.is_empty(), "the roof bounces at the ears: %s" % [r["bounces"]])
	if b.is_empty():
		return
	assert_eq(b["text"], "The roof adds %.1f dB at your ears." % b["db"])
	# The roof plane is at the clear height plus the truss, 4.29 m.
	var world := KitWorld.compute(s.doc)
	var src := _centroid(RoomModel.sources(s.doc, world))
	var image := Vector3(src.x, 2.0 * 4.29 - src.y, src.z)
	var want := []
	for ear in RoomModel.ears(s.doc, world):
		var d := maxf(ear.distance_to(src), 1.0)
		var di := maxf(ear.distance_to(image), 1.0)
		want.append(10.0 * _log10(1.0 + 0.9 * d * d / (di * di)))
	assert_true(float(b["db"]) >= minf(want[0], want[1]) - 1e-6 and float(b["db"]) <= maxf(want[0], want[1]) + 1e-6, "%.4f dB, as an image above the roof (%s)" % [b["db"], want])
	# The middle and the back row are too far out for the roof: free field.
	for name in ["Middle", "Back row"]:
		var l := _level(r, name)
		assert_eq(l["db"], roundi(OutdoorSound.level(100.0, float(l["distance"]))), name + " hears no roof")
	# The front row's line from the image crosses the roof: it hears it.
	var front := _level(r, "Front row")
	var at := Vector3(src.x, RoomModel.STANDING_EARS, -3.0 - 1.0)
	var t := (image.y - 4.29) / (image.y - at.y)
	assert_true(absf(lerpf(image.z, at.z, t)) < 4.0, "setup: the front row's bounce is under the roof")
	var e := 1.0 / pow(maxf(at.distance_to(src), 1.0), 2.0) + 0.9 / pow(maxf(at.distance_to(image), 1.0), 2.0)
	assert_eq(front["db"], roundi(100.0 + 10.0 * _log10(e)), "the front row hears the roof too")


func test_tip_swaps_a_solid_back_wall_for_a_drape() -> void:
	var setup := _close_wall("solid")
	var s: KitStore = setup[0]
	var back: String = setup[2]
	var r := _result(s)
	assert_eq(r["tips"].size(), 1, "one tip: %s" % [r["tips"]])
	if r["tips"].size() != 1:
		return
	var tip: Dictionary = r["tips"][0]
	var b := _bounce(r, "The solid back wall adds ")
	assert_eq(tip["kind"], "outdoor_back_wall")
	assert_true((tip["text"] as String).begins_with("The solid back wall adds "), tip["text"])
	assert_eq(tip["text"], "The solid back wall adds %.1f dB at your ears. A drape or a mesh scrim there would soak most of it up." % b.get("db", -1.0))
	assert_eq([tip["spot"], tip["add"]], [{}, {}], "nothing to show or add")
	assert_eq(tip["changes"], [{"id": back, "params": {"kind": "drape"}}], "the fix swaps the scrim for a drape")
	assert_eq(s.check_changes(tip["changes"]), "", "the store takes it")
	assert_eq(s.apply_changes(tip["changes"]), "", "and makes it")
	assert_eq(KitDoc.find_item(s.doc, back)["params"]["kind"], "drape", "a drape now")
	var after := _result(s)
	assert_eq(after["tips"], [], "the tip is gone")
	assert_false(_bounce(after, "The drape back wall adds ").is_empty(), "the drape still sends a little back")
	assert_true(s.undo(), "the fix is one undo step")
	assert_eq(KitDoc.find_item(s.doc, back)["params"]["kind"], "solid", "solid again")
	# Mesh and drape walls, or a solid one far behind the kit, get no tip.
	for kind in ["mesh", "drape"]:
		s.update_params(back, {"kind": kind})
		assert_eq(_result(s)["tips"], [], "a %s back wall" % kind)
	var far := _outdoor()
	far.set_setting("environment.stage.canopy", true)
	var walls: Array = far.doc["items"].filter(func(it: Dictionary) -> bool: return it["type"] == "scrim_wall" and it["placement"]["socket"] == "back_wall")
	assert_eq(walls.size(), 1, "setup: Built for you hangs a back wall")
	far.update_params(walls[0]["id"], {"kind": "solid"})
	var rf := _result(far)
	assert_eq(rf["tips"], [], "a solid back wall 0.6 m behind the stage, the kit in its middle: %s" % [rf["bounces"]])


## The tip names both walls that soak the bounce up, as the design's tip
## does ("a drape or a mesh back wall"): mesh lets more through than a
## drape. Its Fix still hangs a drape.
func test_back_wall_tip_names_a_drape_or_a_mesh_scrim() -> void:
	var setup := _close_wall("solid")
	var tips: Array = _result(setup[0])["tips"]
	assert_eq(tips.size(), 1, "setup: one tip")
	if tips.is_empty():
		return
	var text: String = tips[0]["text"]
	assert_true(text.ends_with(" dB at your ears. A drape or a mesh scrim there would soak most of it up."), text)
	assert_eq(tips[0]["changes"], [{"id": setup[2], "params": {"kind": "drape"}}], "the Fix hangs a drape")


## The back wall's plane is the scrim's own, wherever its canopy stands: a
## canopy moved back takes the wall further from the drummer; turned round,
## the wall hangs in front of the stage and bounces nothing to the crowd.
func test_the_back_wall_follows_its_canopy() -> void:
	var setup := _close_wall("solid")
	var s: KitStore = setup[0]
	var canopy: String = setup[1]
	var back: String = setup[2]
	var near := float(_bounce(_result(s), "The solid back wall adds ").get("db", 0.0))
	assert_eq(s.set_placement(canopy, KitDoc.floor_placement(0.0, 0.21)), "", "setup: the canopy moved back 0.5 m")
	var r := _result(s)
	var b := _bounce(r, "The solid back wall adds ")
	assert_false(b.is_empty(), "the moved wall still bounces: %s" % [r["bounces"]])
	var want := _wall_adds(s, back, SHARE["solid"])
	assert_true(float(b.get("db", -1.0)) >= minf(want[0], want[1]) - 1e-6 and float(b.get("db", -1.0)) <= maxf(want[0], want[1]) + 1e-6, "from the scrim's new plane (%s, %s)" % [b, want])
	assert_true(float(b.get("db", 99.0)) < near, "less from further away")
	# The crowd hears the back wall behind the kit.
	var with_wall := _result(s)
	s.remove(PackedStringArray([back]))
	assert_true(_level(_result(s), "Back row")["db"] < _level(with_wall, "Back row")["db"], "the back row hears the back wall")
	assert_true(s.undo(), "setup: the wall back")
	# Turned round, the back wall hangs in front of the stage.
	assert_eq(s.set_placement(canopy, KitDoc.floor_placement(0.0, -0.29, 180.0)), "", "setup: the canopy turned round")
	var xf: Transform3D = KitWorld.compute(s.doc)["xforms"][back]
	assert_near(xf.origin.z, -0.29 - 3.305, 1e-6, "setup: its back wall in front of the stage")
	var turned := _result(s)
	s.remove(PackedStringArray([back]))
	var bare := _result(s)
	for name in ["Front row", "Middle", "Back row"]:
		assert_eq(_level(turned, name)["db"], _level(bare, name)["db"], name + ": a wall in front of the crowd sends nothing back to it")


func test_crowd_reaches_moves_the_back_row() -> void:
	var s := _outdoor()
	var world := KitWorld.compute(s.doc)
	var src := _centroid(RoomModel.sources(s.doc, world))
	var front := StageSurface.outline(s.doc["environment"], ["the stage"]).position.z
	assert_near(front, -3.0, 1e-9, "setup: the stage's front edge")
	var to_edge := src.z - front
	var r := _result(s)
	var back := _level(r, "Back row")
	assert_near(float(back["distance"]), 30.0 + to_edge, 0.01, "crowd 30: the back row 30 m out from the front edge")
	assert_near(float(back["distance"]), Vector3(src.x, RoomModel.STANDING_EARS, front - 30.0).distance_to(src), 1e-6, "standing, straight out in front of the kit")
	assert_near(float(_level(r, "Front row")["distance"]), Vector3(src.x, RoomModel.STANDING_EARS, front - 1.0).distance_to(src), 1e-6, "the front row 1 m out")
	assert_near(float(_level(r, "Middle")["distance"]), Vector3(src.x, RoomModel.STANDING_EARS, front - 15.5).distance_to(src), 1e-6, "the middle halfway")
	s.set_setting("environment.outdoor.crowd", 60.0)
	var far := _level(_result(s), "Back row")
	assert_near(float(far["distance"]), 60.0 + to_edge, 0.01, "crowd 60")
	assert_near(OutdoorSound.level(100.0, back["distance"]) - OutdoorSound.level(100.0, far["distance"]), 6.0, 0.6, "about 6 dB lower")
	assert_eq(far["db"], roundi(OutdoorSound.level(100.0, far["distance"])), "free field")
	# With no stage tops the front edge is at z = 0.
	var bare := _outdoor()
	bare.set_setting("environment.stage.build", "decks")
	var decks: Array = bare.doc["items"].filter(func(it: Dictionary) -> bool: return it["type"] == "stage_deck").map(func(it: Dictionary) -> String: return it["id"])
	bare.remove(PackedStringArray(decks))
	assert_eq(StageSurface.outline(bare.doc["environment"], ["the stage"]), AABB(), "setup: no stage tops")
	var bw := KitWorld.compute(bare.doc)
	var bsrc := _centroid(RoomModel.sources(bare.doc, bw))
	assert_near(float(_level(_result(bare), "Back row")["distance"]), Vector3(bsrc.x, RoomModel.STANDING_EARS, -30.0).distance_to(bsrc), 1e-6, "from z = 0")


func test_mics_verdict_and_hearing_protection_outdoors() -> void:
	var s := _outdoor()
	s.set_setting("environment.room.playing", "loud")
	var r := _result(s)
	var back := _level(r, "Back row")
	assert_eq(r["verdict"]["title"], "Mics needed")
	assert_eq(r["verdict"]["lines"], [
		"Back row: %d dB at %s, playing loud." % [back["db"], Units.format_distance(back["distance"], s.doc["units"])],
		"Wear hearing protection",
	])
	assert_true((r["verdict"]["lines"][0] as String).begins_with("Back row: "))
	assert_true(back["db"] < RoomAnalysis.LIVE_DB, "the back row under a live band's level")
	# The verdict's two ways, from the back row's level.
	var units := "cm"
	var at := {"name": "Back row", "db": 95, "distance": 6.0}
	assert_eq(OutdoorSound.verdict(at, 84, "medium", units), {"title": "Loud enough on its own", "lines": ["Back row: 95 dB at 6 m, playing medium."]})
	at["db"] = 94
	assert_eq(OutdoorSound.verdict(at, 85, "loud", units), {"title": "Mics needed", "lines": ["Back row: 94 dB at 6 m, playing loud.", "Wear hearing protection"]})


func test_no_kit_outdoors() -> void:
	var s := _outdoor()
	s.set_setting("environment.stage.canopy", true)
	var setting := Setting.setting_pieces(s.doc)
	s.doc["items"] = s.doc["items"].filter(func(it: Dictionary) -> bool: return setting.has(it["id"]))
	assert_false(s.doc["items"].is_empty(), "setup: the stage and the canopy stay")
	var r := _result(s)
	assert_eq(r, {"enabled": true, "outdoor": true, "has_kit": false, "levels": [], "bounces": [], "verdict": {}, "tips": []})
	var p := _panel(s)
	p.show_results(r)
	assert_eq(_labels(p).count(RoomAnalysis.NO_KIT), 4, "loudness, bounces, verdict and tips")
	assert_false(_labels(p).any(func(t: String) -> bool: return t.ends_with(" dB")), "no loudness row")
	_free()


func test_outdoor_room_page_hides_the_room() -> void:
	var s := _outdoor()
	for walls in [false, true]:
		s.set_setting("environment.room.enabled", walls)
		var p := _panel(s)
		var what := "the Walls switch %s" % ("on" if walls else "off")
		for key in ["length", "width", "height", "from_back", "from_left", "audience"]:
			assert_false(p.fields.has("environment.room." + key), "%s: no %s field outdoors" % [what, key])
		for surface in RoomGeometry.SURFACES:
			assert_false(p.fields.has("environment.room.materials." + surface), "%s: no %s material" % [what, surface])
		assert_true(p.fields.has("environment.room.playing"), what + ": how hard you play stays")
		assert_eq(_sections(p), ["How hard you play", "Results", "Tips"], what)
		var labels := _labels(p)
		assert_has(labels, NO_WALLS)
		assert_false(labels.has("Turn on Walls to work out the room's acoustics"), what + ": the sound is worked out without walls")
		assert_false(labels.has("Audience"), what + ": no Empty / Half / Full")
		assert_eq(labels[-1], OUTDOOR_NOTE, what + ": the outdoor note last")
		p.fields["environment.room.playing"].set_display_value("loud")
		assert_eq(s.doc["environment"]["room"]["playing"], "loud", what + ": the playing choice works")
		s.set_setting("environment.room.playing", "medium")
		_free()
	# Back on Floor with the walls off, the page says how to turn them on.
	s.set_setting("environment.room.enabled", false)
	var p := _panel(s)
	s.set_setting("environment.mode", "floor")
	p.refresh()
	assert_eq(_labels(p), ["Turn on Walls to work out the room's acoustics"], "indoors the walls are needed")
	_free()


## Outdoors the note is the plan's, with no room in it; indoors today's note
## stays word for word.
func test_outdoors_the_note_leaves_the_room_out() -> void:
	var p := _panel(_outdoor())
	var labels := _labels(p)
	assert_eq(labels[-1], OUTDOOR_NOTE, "the outdoor note")
	assert_false(labels.has(TODAYS_NOTE), "not today's")
	_free()
	assert_eq(RoomAnalysis.ESTIMATES, TODAYS_NOTE, "today's note as it was")
	for mode in ["floor", "stage"]:
		var indoor := KitStore.new(StarterKits.build("Rock 5-piece"))
		indoor.set_setting("environment.mode", mode)
		indoor.set_setting("environment.room.enabled", true)
		var q := _panel(indoor)
		var shown := _labels(q)
		assert_eq(shown[-1], TODAYS_NOTE, mode + ": today's note indoors")
		assert_false(shown.has(OUTDOOR_NOTE), mode + ": not the outdoor one")
		_free()


func test_a_tip_with_changes_has_a_fix_button() -> void:
	var setup := _close_wall("solid")
	var s: KitStore = setup[0]
	var back: String = setup[2]
	var p := _panel(s)
	var r := _result(s)
	p.show_results(r)
	assert_eq(r["tips"].size(), 1, "setup: one tip")
	if r["tips"].size() != 1:
		_free()
		return
	var row := p.tip_row(0)
	assert_eq((row["label"] as Label).text, r["tips"][0]["text"])
	assert_false((row["show"] as Button).visible, "nothing to show")
	assert_false((row["add"] as Button).visible, "nothing to add")
	var fix: Button = row["fix"]
	assert_true(fix != null and fix.visible, "a Fix button")
	assert_eq(fix.text, "Fix")
	var asked := []
	p.fix_requested.connect(func(changes: Array) -> void: asked.append(changes))
	fix.pressed.emit()
	assert_eq(asked, [[{"id": back, "params": {"kind": "drape"}}]], "Fix asks for the tip's changes")
	# The indoor tips have none.
	var indoor := KitStore.new(StarterKits.build("Rock 5-piece"))
	indoor.set_setting("environment.room.enabled", true)
	var q := _panel(indoor)
	var ri := _result(indoor)
	q.show_results(ri)
	assert_false(ri["tips"].is_empty(), "setup: the practice room has tips")
	for i in ri["tips"].size():
		assert_false((q.tip_row(i)["fix"] as Button).visible, "indoor tip %d has no Fix" % i)
	_free()
