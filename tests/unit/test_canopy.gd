extends TestCase
## The roof canopy and scrim walls, outdoors: four towers inside the corners
## of a grid of 29 cm truss whose bottom is at the clear height, under a PVC
## roof pitched 10° each way to a ridge along X. Built for you sizes it round
## the stage and the PA wings with 0.6 m to spare, and hangs a black mesh
## scrim on its back and side walls; Deck by deck it keeps its size. Hoists
## hang from its grid, and truss can't go through its roof. Indoors a scrim
## or drape hangs from a truss as a backdrop.

const ROOF := "The truss would go through the roof."
const OUTDOORS := "The roof canopy is for the Outdoor setting."
const SIZES_ITSELF := "The roof canopy sizes itself round the stage in Built for you. Choose Deck by deck on the Kit tab to size it by hand."
const NO_ANCHOR := "Outdoors a chain hoist hangs from the roof canopy's grid or a tower's sleeve block."
const ONE_CANOPY := "The kit already has a roof canopy."
const WALLS := ["back_wall", "left_wall", "right_wall"]
## Metres: the roof's thickness as drawn, and its pitch.
const ROOF_THICK := 0.02
const PITCH := 10.0


## A metric kit outdoors (a first visit's 8 × 6 m stage, 0.6 m high, its
## stairs on the left edge), with the roof canopy on unless `canopy` is
## false.
func _outdoor(canopy := true) -> KitStore:
	var s := KitStore.new()
	s.set_setting("environment.deck_set", "metric")
	s.set_setting("environment.mode", "outdoor")
	if canopy:
		s.set_setting("environment.stage.canopy", true)
	return s


## The walls of the kit's canopy with a scrim on, in WALLS order.
func _hung(s: KitStore) -> Array:
	var walls := _walls(s, _canopy(s).get("id", ""))
	return WALLS.filter(func(w: String) -> bool: return walls.has(w))


func _ids(items: Array) -> Array:
	var out := items.map(func(it: Dictionary) -> String: return it["id"])
	out.sort()
	return out


func _of(s: KitStore, type_id: String) -> Array:
	return s.doc["items"].filter(func(it: Dictionary) -> bool: return it["type"] == type_id)


## The kit's one roof canopy ({} when there is none, or more than one).
func _canopy(s: KitStore) -> Dictionary:
	var all := _of(s, "roof_canopy")
	return all[0] if all.size() == 1 else {}


## The scrims on the canopy `canopy_id`, by the wall they hang on.
func _walls(s: KitStore, canopy_id: String) -> Dictionary:
	var out := {}
	for it: Dictionary in _of(s, "scrim_wall"):
		var p: Dictionary = it["placement"]
		if p["kind"] == "mount" and p["parent"] == canopy_id:
			out[p["socket"]] = it
	return out


func _params(s: KitStore, id: String) -> Dictionary:
	return KitDoc.find_item(s.doc, id)["params"]


func _add(s: KitStore, type_id: String, x: float, z: float, p: Dictionary = {}, rot := 0.0) -> String:
	var id := s.add_item(type_id, KitDoc.floor_placement(x, z, rot), p)
	assert_true(id != "", "setup: a %s at (%s, %s)" % [type_id, x, z])
	return id


func _model(type_id: String, p: Dictionary = {}) -> Node3D:
	var t := PartRegistry.get_type(type_id)
	return t.build(t.defaults().merged(p, true))


## The bounds of `type_id`'s model with settings `p`, in its own space.
func _bounds(type_id: String, p: Dictionary) -> AABB:
	var n := _model(type_id, p)
	var b := MeshKit.aabb_of(n)
	n.free()
	return b


## The canopy's width, depth, clear height and spot: [w, d, clear, x, z, rot_y].
func _size(it: Dictionary) -> Array:
	var p: Dictionary = it["params"]
	var at: Dictionary = it["placement"]
	return [p["width"], p["depth"], p["clear"], at["x"], at["z"], at["rot_y"]]


func _assert_size(it: Dictionary, want: Array, what: String) -> void:
	assert_false(it.is_empty(), what + ": one roof canopy")
	if it.is_empty():
		return
	var got := _size(it)
	for i in want.size():
		assert_near(float(got[i]), float(want[i]), 1e-6, "%s: %s of %s, want %s" % [what, ["width", "depth", "clear", "x", "z", "rot_y"][i], got, want])


## Scrims hang on `canopy`'s walls `want` (its back and both sides unless
## said), as long as each wall and dropping its clear height, centred on it.
func _assert_walls(s: KitStore, canopy: Dictionary, what: String, want: Array = WALLS) -> void:
	var walls := _walls(s, canopy["id"])
	assert_eq(WALLS.filter(func(w: String) -> bool: return walls.has(w)), want, what + ": a scrim on each of " + str(want))
	assert_eq(walls.size(), want.size(), what + ": one scrim a wall")
	var cp: Dictionary = canopy["params"]
	for wall: String in walls:
		var it: Dictionary = walls[wall]
		var want_w := float(cp["width"]) if wall == "back_wall" else float(cp["depth"])
		assert_near(float(it["params"]["width"]), want_w, 1e-6, "%s: the %s scrim is as long as its wall" % [what, wall])
		assert_near(float(it["params"]["drop"]), float(cp["clear"]), 1e-6, "%s: the %s scrim drops the clear height" % [what, wall])
		assert_near(float(it["placement"]["along"]), 0.5, 1e-9, "%s: the %s scrim centred on its wall" % [what, wall])


func test_the_two_pieces_and_their_settings() -> void:
	var canopy := PartRegistry.get_type("roof_canopy")
	var scrim := PartRegistry.get_type("scrim_wall")
	assert_true(canopy != null and scrim != null, "both registered")
	if canopy == null or scrim == null:
		return
	for t: PartType in [canopy, scrim]:
		assert_eq([t.category, t.subcategory], ["stage", "Canopy & scrim"], t.id)
		assert_false(t.background, t.id + ": a real piece, checked for overlaps")
		assert_false(t.in_footprint, t.id + ": out of the kit's footprint")
		assert_near(t.overlap_inset, 0.01, 1e-9, t.id + ": taken in 1 cm for overlaps")
	assert_eq([canopy.name, scrim.name], ["Roof canopy", "Scrim wall"])
	assert_true(canopy.on_ground and canopy.is_floor(), "a canopy stands on the ground")
	assert_eq(scrim.mounts_on, PackedStringArray([Socket.SCRIM]), "a scrim hangs from a scrim socket")
	assert_eq(scrim.default_holder, "box_truss", "from the catalog on a truss of its own")
	var want := {
		"roof_canopy": {"width": [4.0, 24.0, 10.0, "Width"], "depth": [3.0, 18.0, 8.0, "Depth"], "clear": [4.0, 10.0, 6.0, "Clear height"]},
		"scrim_wall": {"width": [1.0, 24.0, 6.0, "Width"], "drop": [1.0, 10.0, 4.0, "Drop"]},
	}
	for id: String in want:
		var t := PartRegistry.get_type(id)
		for key: String in want[id]:
			var d := t.param(key)
			var r: Array = want[id][key]
			assert_true(d != null and d.unit == "m", "%s.%s in metres" % [id, key])
			if d != null:
				assert_eq([d.min_value, d.max_value, d.default_value, d.label], r, "%s.%s" % [id, key])
	var kind := scrim.param("kind")
	assert_eq(kind.options, [["mesh", "Mesh (windwall)"], ["solid", "Solid (vinyl)"], ["drape", "Drape (heavy cloth)"]], "the scrim's kinds")
	assert_eq([kind.default_value, kind.label], ["mesh", "Kind"])
	var colour := scrim.param("colour")
	assert_eq(colour.options, [["#141414", "Black"], ["#4a4a4a", "Dark grey"], ["#e6e6e6", "White"], ["#1b2640", "Navy"]], "its colours")
	assert_eq([colour.default_value, colour.label], ["#141414", "Colour"])


func test_canopy_model_is_true_to_scale() -> void:
	var w := 10.0
	var d := 8.0
	var clear := 6.0
	var n := _model("roof_canopy", {"width": w, "depth": d, "clear": clear})
	var b := MeshKit.aabb_of(n)
	var rise := d * 0.5 * tan(deg_to_rad(PITCH))
	assert_near(b.size.x, w, 1e-4, "its width along X")
	assert_near(b.position.x, -w * 0.5, 1e-4, "centred on its spot")
	assert_near(b.position.y, 0.0, 1e-4, "standing on the ground")
	assert_near(b.end.y, clear + 0.29 + rise + ROOF_THICK * cos(deg_to_rad(PITCH)), 1e-4, "up to its ridge: %s" % b)
	assert_near(b.size.z, d + 2.0 * ROOF_THICK * sin(deg_to_rad(PITCH)), 1e-4, "its depth along Z")
	# A 29 cm tower inside each corner, from the ground to the grid's top.
	var towers := n.find_children("Tower*", "", false, false)
	assert_eq(towers.size(), 4, "four towers")
	for tower: Node3D in towers:
		var tb := MeshKit.aabb_of_node(tower)
		assert_near(tb.size.x, 0.29, 0.003, tower.name + ": 29 cm truss")
		assert_near(tb.size.z, 0.29, 0.003)
		assert_near(tb.position.y, 0.0, 1e-4, tower.name + " on the ground")
		assert_near(tb.end.y, clear + 0.29, 1e-4, tower.name + " up to the grid's top")
		var c := tb.get_center()
		assert_near(absf(c.x), w * 0.5 - 0.145, 0.003, tower.name + " inside a corner")
		assert_near(absf(c.z), d * 0.5 - 0.145, 0.003)
	# The grid: the perimeter and one beam across the middle, under the ridge.
	var beams := {}
	for beam: Node3D in n.find_children("*Beam", "", false, false):
		beams[beam.name] = MeshKit.aabb_of_node(beam)
	assert_eq(beams.keys().size(), 5, "the perimeter and one beam across the middle: %s" % [beams.keys()])
	for name: String in beams:
		var bb: AABB = beams[name]
		assert_near(bb.position.y, clear, 1e-4, name + ": its bottom at the clear height")
		assert_near(bb.size.y, 0.29, 0.003, name + ": 29 cm truss")
	var along_x := {"FrontBeam": -(d * 0.5 - 0.145), "MiddleBeam": 0.0, "BackBeam": d * 0.5 - 0.145}
	for name: String in along_x:
		var bb: AABB = beams.get(name, AABB())
		assert_near(bb.size.x, w - 0.58, 0.003, name + " runs between the towers along X")
		assert_near(bb.get_center().z, along_x[name], 0.003, name)
	for name: String in ["LeftBeam", "RightBeam"]:
		var bb: AABB = beams.get(name, AABB())
		assert_near(bb.size.z, d - 0.58, 0.003, name + " runs between the towers along Z")
		assert_near(absf(bb.get_center().x), w * 0.5 - 0.145, 0.003, name)
	# The roof: two halves pitched 10° from the eaves to a ridge along X.
	for name: String in ["RoofFront", "RoofBack"]:
		var roof := n.get_node_or_null(name) as MeshInstance3D
		assert_true(roof != null, name)
		if roof == null:
			continue
		var rb := MeshKit.aabb_of_node(roof)
		assert_near(rb.size.x, w, 1e-4, name + " spans the width")
		assert_near(rb.position.y, clear + 0.29, 1e-4, name + ": its eave on the grid's top")
		assert_near(rb.end.y, clear + 0.29 + rise + ROOF_THICK * cos(deg_to_rad(PITCH)), 1e-4, name + " up to the ridge")
		var slope := roof.transform.basis.y.normalized()
		assert_near(rad_to_deg(slope.angle_to(Vector3.UP)), PITCH, 1e-3, name + " pitched 10°")
		assert_near(slope.x, 0.0, 1e-6, name + ": the ridge along X")
	var front: AABB = MeshKit.aabb_of_node(n.get_node("RoofFront"))
	assert_true(front.end.z < 0.01 and front.position.z < -d * 0.5 + 0.01, "the front half from the front eave to the ridge: %s" % front)
	n.free()


## The canopy's shapes for overlaps: four tower boxes, the grid's beams and
## two thin roof boxes, each the size of what it is.
func test_canopy_and_scrim_shapes() -> void:
	var t := PartRegistry.get_type("roof_canopy")
	var p := t.defaults()
	var shapes := ModelShapes.of(t, p)
	assert_eq(shapes.size(), 11, "four towers, five beams and two roof halves")
	assert_true(shapes.all(func(sh: Dictionary) -> bool: return sh["type"] == "box"), "all boxes")
	var halves := shapes.map(func(sh: Dictionary) -> Vector3: return (sh["half"] as Vector3).abs())
	var towers := halves.filter(func(h: Vector3) -> bool: return absf(h.y - (6.0 + 0.29) * 0.5) < 0.003 and absf(h.x - 0.145) < 0.003)
	assert_eq(towers.size(), 4, "a box round each tower: %s" % [halves])
	var roof := halves.filter(func(h: Vector3) -> bool: return absf(h.x - 5.0) < 1e-4 and h.y < 0.011)
	assert_eq(roof.size(), 2, "two thin roof boxes")
	var s := PartRegistry.get_type("scrim_wall")
	var scrim := ModelShapes.of(s, s.defaults().merged({"width": 6.0, "drop": 4.0}, true))
	assert_eq(scrim.size(), 1, "a scrim is one thin box")
	if scrim.size() == 1:
		assert_vec_near((scrim[0]["half"] as Vector3).abs(), Vector3(3.0, 2.0, 0.005), 1e-4, "6 × 4 m, 1 cm thick")
		assert_vec_near(scrim[0]["center"], Vector3(0.0, -2.0, 0.0), 1e-4, "hanging from its top")


func test_canopy_sockets() -> void:
	var t := PartRegistry.get_type("roof_canopy")
	var p := t.defaults().merged({"width": 10.0, "depth": 8.0, "clear": 6.0}, true)
	var c := TrussCommon.CHORD_AT
	var beams := {"front_beam": -(4.0 - 0.145) + c, "back_beam": 4.0 - 0.145 - c}
	for sid: String in beams:
		var s := t.socket(p, sid)
		assert_true(s != null and s.kind == Socket.TUBE, sid + ": a tube")
		if s == null:
			continue
		assert_near(s.radius, 0.024, 1e-9, sid + ": a 48 mm chord")
		assert_vec_near(s.pose(0.0).origin, Vector3(-(5.0 - 0.29), 6.024, beams[sid]), 1e-6, sid + ": the beam's bottom chord toward the stage")
		assert_vec_near(s.pose(1.0).origin, Vector3(5.0 - 0.29, 6.024, beams[sid]), 1e-6, sid + " to the far tower")
		assert_eq(s.mirror_id, sid, sid + " mirrors onto itself")
	var walls := {
		"back_wall": [Vector3(-5.0, 6.0, 4.005), Vector3(5.0, 6.0, 4.005), "back_wall"],
		"left_wall": [Vector3(-5.005, 6.0, -4.0), Vector3(-5.005, 6.0, 4.0), "right_wall"],
		"right_wall": [Vector3(5.005, 6.0, -4.0), Vector3(5.005, 6.0, 4.0), "left_wall"],
	}
	for sid: String in walls:
		var s := t.socket(p, sid)
		assert_true(s != null and s.kind == Socket.SCRIM and s.capacity == 1, sid + ": one scrim hangs on it")
		if s == null:
			continue
		var want: Array = walls[sid]
		assert_vec_near(s.pose(0.0).origin, want[0], 1e-6, sid + ": along the grid's bottom edge, a scrim's half-thickness out")
		assert_vec_near(s.pose(1.0).origin, want[1], 1e-6, sid + " to its other end")
		assert_vec_near(s.pose(0.5).basis.y, Vector3.UP, 1e-6, sid + ": a scrim hangs straight down")
		assert_eq(s.mirror_id, want[2], sid + " mirrors")


func test_scrim_model_and_finishes() -> void:
	var n := _model("scrim_wall", {"width": 6.0, "drop": 4.0})
	var b := MeshKit.aabb_of(n)
	assert_vec_near(b.size, Vector3(6.0, 4.0, 0.01), 1e-4, "6 m wide, 4 m drop, 1 cm thick")
	assert_vec_near(b.position, Vector3(-3.0, -4.0, -0.005), 1e-4, "hanging from its top's middle")
	n.free()
	var looks := {}
	for level in ["normal", "high"]:
		Detail.set_level(level)
		for kind in ["mesh", "solid", "drape"]:
			var m := _model("scrim_wall", {"kind": kind, "colour": "#1b2640"})
			var mi := m.find_children("*", "MeshInstance3D", true, false)
			assert_eq(mi.size(), 1, "%s %s: one thin box" % [level, kind])
			var mat := (mi[0] as MeshInstance3D).material_override as StandardMaterial3D
			looks["%s %s" % [level, kind]] = mat
			m.free()
	Detail.set_level("normal")
	for level in ["normal", "high"]:
		var mesh: StandardMaterial3D = looks[level + " mesh"]
		assert_eq(mesh.transparency, BaseMaterial3D.TRANSPARENCY_ALPHA, level + ": mesh is see-through")
		assert_near(mesh.albedo_color.a, 0.55, 1e-6, level + ": at alpha 0.55")
		assert_near(mesh.albedo_color.b, Color.html("#1b2640").b, 0.01, level + ": in its colour")
		for kind in ["solid", "drape"]:
			var m: StandardMaterial3D = looks["%s %s" % [level, kind]]
			assert_eq(m.transparency, BaseMaterial3D.TRANSPARENCY_DISABLED, "%s: %s is opaque" % [level, kind])
			assert_near(m.albedo_color.a, 1.0, 1e-6)
			assert_near(m.albedo_color.b, Color.html("#1b2640").b, 0.01, "%s: %s in its colour" % [level, kind])
	var solid: StandardMaterial3D = looks["normal solid"]
	assert_true(solid.roughness >= 0.4 and solid.roughness <= 0.65, "solid vinyl is satin: %s" % solid.roughness)
	assert_true((looks["normal drape"] as StandardMaterial3D).roughness >= 0.9, "a drape is matte cloth")
	assert_true(looks["high mesh"].normal_enabled and looks["high mesh"].normal_texture != null, "High: the mesh's fine grid")
	assert_true(looks["high drape"].normal_enabled and looks["high drape"].normal_texture != null, "High: the drape's pleats")
	assert_true(looks["high mesh"].normal_texture != looks["high drape"].normal_texture, "a grid is no pleat")
	assert_false(looks["normal mesh"].normal_enabled, "Normal: plain")


func test_high_roof_is_vinyl_with_seams() -> void:
	Detail.set_level("high")
	var n := _model("roof_canopy", {"width": 10.0, "depth": 8.0})
	var roof := n.get_node("RoofFront") as MeshInstance3D
	var mat := roof.material_override as StandardMaterial3D
	assert_true(mat.normal_enabled and mat.normal_texture != null, "a vinyl surface")
	var seams := n.find_children("Seam*", "", false, false)
	assert_eq(seams.size(), 8, "a welded seam every 2 m across each half")
	for seam: MeshInstance3D in seams:
		assert_true(seam.material_override == mat, seam.name + ": the roof's own vinyl")
	n.free()
	Detail.set_level("normal")
	n = _model("roof_canopy", {"width": 10.0, "depth": 8.0})
	assert_eq(n.find_children("Seam*", "", false, false).size(), 0, "Normal: no seams")
	n.free()


func test_canopy_covers_the_stage() -> void:
	var s := _outdoor()
	var canopy := _canopy(s)
	_assert_size(canopy, [9.2, 7.2, 6.0, 0.0, 0.0, 0.0], "8 × 6 m stage")
	assert_eq(canopy.get("built"), "canopy", "built for you")
	_assert_walls(s, canopy, "8 × 6 m stage")
	for wall: Dictionary in _walls(s, canopy["id"]).values():
		assert_eq([wall["params"]["kind"], wall["params"]["colour"]], ["mesh", "#141414"], "black mesh")
		assert_false(wall.has("built"), "a scrim is the canopy's, not built for you")
	assert_near(float(_walls(s, canopy["id"])["back_wall"]["params"]["width"]), 9.2, 1e-6, "the back scrim 9.2 m wide")
	assert_near(float(_walls(s, canopy["id"])["left_wall"]["params"]["width"]), 7.2, 1e-6, "the sides 7.2 m")
	# It is part of the stage's outline, and nothing stands on it.
	var tops := (s.doc["environment"]["surface"] as Array).filter(func(top: Dictionary) -> bool: return top["id"] == canopy["id"])
	assert_eq(tops.size(), 1, "the canopy is one of the stage's tops")
	if tops.size() == 1:
		assert_eq([tops[0]["name"], tops[0]["stand"]], ["the canopy", false], "as the canopy, nothing standing on it")
		var got := [tops[0]["x0"], tops[0]["z0"], tops[0]["x1"], tops[0]["z1"]]
		for i in 4:
			assert_near(float(got[i]), [-4.6, -3.6, 4.6, 3.6][i], 1e-6, "over its footprint: %s" % [got])
		assert_near(float(tops[0]["y"]), 6.0 + 0.29 + 3.6 * tan(deg_to_rad(PITCH)) + ROOF_THICK * cos(deg_to_rad(PITCH)), 1e-6, "up to its ridge")
	var xf: Transform3D = KitWorld.compute(s.doc)["xforms"][canopy["id"]]
	assert_near(xf.origin.y, 0.0, 1e-9, "on the ground, over the stage too")
	assert_eq(Overlap.check(s.doc, KitWorld.compute(s.doc)), [], "nothing through anything")


func test_canopy_covers_the_wings_too() -> void:
	var s := _outdoor()
	s.set_setting("environment.stage.wings", true)
	# The wings are flush with the stage's front.
	_assert_size(_canopy(s), [8.0 + 4.0 + 1.2, 7.2, 6.0, 0.0, 0.0, 0.0], "with PA wings")
	_assert_walls(s, _canopy(s), "with PA wings")


## Ruling: the canopy's width is 4-24 m. A 20 m stage with wings is 24 m of
## tops: the canopy covers them exactly, without its margin.
func test_canopy_stays_within_its_limits() -> void:
	var s := _outdoor()
	s.set_setting("environment.stage.width", 20.0)
	s.set_setting("environment.stage.depth", 15.0)
	s.set_setting("environment.stage.wings", true)
	var canopy := _canopy(s)
	_assert_size(canopy, [24.0, 15.0 + 1.2, 6.0, 0.0, 0.0, 0.0], "the largest stage with wings")
	var wings := _of(s, "pa_wing").map(func(it: Dictionary) -> float: return absf(float(it["placement"]["x"])) + 1.0)
	assert_eq(wings, [12.0, 12.0], "setup: the wings' outer sides at ±12 m")
	_assert_walls(s, canopy, "the largest stage")


func test_canopy_follows_the_sliders_but_not_deck_by_deck() -> void:
	var s := _outdoor()
	s.set_setting("environment.stage.width", 10.0)
	var canopy := _canopy(s)
	var id: String = canopy["id"]
	_assert_size(canopy, [11.2, 7.2, 6.0, 0.0, 0.0, 0.0], "a 10 m stage")
	var scrims := _walls(s, id).values().map(func(it: Dictionary) -> String: return it["id"])
	s.set_setting("environment.stage.build", "decks")
	_assert_size(_canopy(s), [11.2, 7.2, 6.0, 0.0, 0.0, 0.0], "Deck by deck: as it was")
	assert_eq(_canopy(s)["id"], id, "the same canopy")
	s.set_setting("environment.stage.width", 12.0)
	_assert_size(_canopy(s), [11.2, 7.2, 6.0, 0.0, 0.0, 0.0], "Deck by deck the sliders don't size it")
	# Its own settings are the user's to change, and its scrims follow.
	s.update_params(id, {"width": 14.0, "clear": 7.0})
	_assert_size(_canopy(s), [14.0, 7.2, 7.0, 0.0, 0.0, 0.0], "sized by hand")
	_assert_walls(s, _canopy(s), "sized by hand")
	assert_eq(s.set_placement(id, KitDoc.floor_placement(0.5, 0.0)), "", "and moved by hand")
	s.set_setting("environment.stage.build", "auto")
	_assert_size(_canopy(s), [12.0 + 1.2, 7.2, 6.0, 0.0, 0.0, 0.0], "Built for you sizes it again round the 12 m stage")
	assert_eq(_canopy(s)["id"], id, "still the same canopy")
	assert_eq(_walls(s, id).values().map(func(it: Dictionary) -> String: return it["id"]), scrims, "with its own scrims")
	_assert_walls(s, _canopy(s), "Built for you again")


func test_canopy_off_takes_its_walls() -> void:
	var s := _outdoor()
	var id: String = _canopy(s)["id"]
	var scrims := _walls(s, id).values().map(func(it: Dictionary) -> String: return it["id"])
	s.set_setting("environment.stage.canopy", false)
	assert_eq(_of(s, "roof_canopy"), [], "no canopy")
	assert_eq(_of(s, "scrim_wall"), [], "and no scrim")
	assert_true(s.undo(), "undo")
	assert_eq(_canopy(s).get("id"), id, "the canopy back")
	assert_eq(_walls(s, id).values().map(func(it: Dictionary) -> String: return it["id"]), scrims, "with its scrims")
	# Deck by deck the switch still places and takes it.
	s.set_setting("environment.stage.build", "decks")
	s.set_setting("environment.stage.canopy", false)
	assert_eq(_of(s, "roof_canopy") + _of(s, "scrim_wall"), [], "Deck by deck: off takes it and its walls")
	s.set_setting("environment.stage.canopy", true)
	_assert_size(_canopy(s), [9.2, 7.2, 6.0, 0.0, 0.0, 0.0], "on: round the decks laid by hand")
	_assert_walls(s, _canopy(s), "Deck by deck")
	# Removed by hand, it turns its switch off: a slider doesn't bring it
	# back, the switch does.
	s.remove(PackedStringArray([_canopy(s)["id"]]))
	assert_eq(_of(s, "roof_canopy") + _of(s, "scrim_wall"), [], "removed by hand, with its scrims")
	assert_false(s.doc["environment"]["stage"]["canopy"], "and its switch off")
	s.set_setting("environment.stage.width", 10.0)
	assert_eq(_of(s, "roof_canopy"), [], "a slider doesn't bring it back")
	s.set_setting("environment.stage.canopy", true)
	_assert_walls(s, _canopy(s), "the switch on again")


func test_canopy_is_for_outdoors() -> void:
	for mode in ["stage", "floor"]:
		var s := KitStore.new()
		s.set_setting("environment.deck_set", "metric")
		s.set_setting("environment.mode", mode)
		var r := s.try_add([{"type": "roof_canopy", "placement": KitDoc.floor_placement(0.0, -10.0)}])
		assert_eq(r["reason"], OUTDOORS, mode + ": refused")
		s.set_setting("environment.stage.canopy", true)
		assert_eq(_of(s, "roof_canopy"), [], mode + ": the switch puts none up indoors")
	var out := _outdoor(false)
	assert_eq(out.try_add([{"type": "roof_canopy", "placement": KitDoc.floor_placement(0.0, -20.0)}])["reason"], "", "outdoors one from the catalog")


## Ruling: in Built for you the canopy is the sliders'. Its scrims' kind and
## colour are the user's either way.
func test_canopy_built_for_you_is_the_sliders() -> void:
	var s := _outdoor()
	var notices := []
	s.notice.connect(func(t: String) -> void: notices.append(t))
	var id: String = _canopy(s)["id"]
	s.update_params(id, {"width": 12.0})
	assert_eq(notices, [SIZES_ITSELF], "a size edit is refused")
	_assert_size(_canopy(s), [9.2, 7.2, 6.0, 0.0, 0.0, 0.0], "as it was")
	s.update_params(id, {"clear": 7.0})
	assert_eq(notices.size(), 2, "so is its clear height")
	assert_eq(s.set_placement(id, KitDoc.floor_placement(1.0, 0.0)), SIZES_ITSELF, "and a move")
	assert_true(s.duplicate_items(PackedStringArray([id])).is_empty(), "nor a copy")
	assert_eq(notices[-1], ONE_CANOPY, "a copy is a second canopy")
	assert_eq(_canopy(s).get("id"), id, "still up")
	for build in ["auto", "decks"]:
		s.set_setting("environment.stage.build", build)
		var back: String = _walls(s, id)["back_wall"]["id"]
		s.update_params(back, {"kind": "drape", "colour": "#e6e6e6"})
		assert_eq([_params(s, back)["kind"], _params(s, back)["colour"]], ["drape", "#e6e6e6"], build + ": a scrim's kind and colour are the user's")
		s.update_params(back, {"kind": "mesh", "colour": "#141414"})


func test_scrim_edits_on_the_canopy_snap_back() -> void:
	var s := _outdoor()
	var canopy := _canopy(s)
	var back: String = _walls(s, canopy["id"])["back_wall"]["id"]
	var steps := s._undo.size()
	s.update_params(back, {"width": 3.0})
	assert_near(float(_params(s, back)["width"]), 9.2, 1e-6, "the back scrim stays as wide as its wall")
	s.update_params(back, {"drop": 2.0})
	assert_near(float(_params(s, back)["drop"]), 6.0, 1e-6, "and drops to the ground")
	assert_eq(s._undo.size(), steps, "put straight back: nothing to undo")
	assert_eq(s.set_placement(back, KitDoc.mount_placement(canopy["id"], "back_wall", 0.2, 30.0)), "", "slid along its wall")
	var p: Dictionary = KitDoc.find_item(s.doc, back)["placement"]
	assert_eq([p["along"], p["spin"]], [0.5, 0.0], "it hangs centred on it again")
	assert_eq(s._undo.size(), steps, "nothing to undo")
	var left: Dictionary = _walls(s, canopy["id"])["left_wall"]
	var xf: Transform3D = KitWorld.compute(s.doc)["xforms"][left["id"]]
	var box := xf * _bounds("scrim_wall", left["params"])
	assert_near(box.size.z, 7.2, 1e-4, "a side scrim runs front to back: %s" % box)
	assert_near(box.position.x, -4.6 - 0.01, 1e-4, "flush outside the left side")
	assert_near(box.position.y, 0.0, 1e-4, "down to the ground")
	assert_near(box.end.y, 6.0, 1e-4, "from the grid's bottom")


func test_hoist_under_the_canopy_hangs_from_its_grid() -> void:
	var s := _outdoor()
	var truss := _add(s, "box_truss", 0.0, -2.5, {"trim": 4.0})
	var hoist := s.add_item("chain_hoist", KitDoc.mount_placement(truss, "top_pick", 0.5))
	assert_true(hoist != "", "a hoist on a truss under the canopy")
	assert_near(float(_params(s, hoist)["chain"]), 6.0 - (4.0 + 0.29 + 0.40), 1e-6, "its chain up to the grid's bottom")
	s.set_setting("environment.stage.build", "decks")
	s.update_params(_canopy(s)["id"], {"clear": 7.0})
	assert_near(float(_params(s, hoist)["chain"]), 7.0 - (4.0 + 0.29 + 0.40), 1e-6, "a higher roof: a longer chain")
	# Out from under it, nothing to hang from.
	var outside := _add(s, "box_truss", 0.0, -6.0, {"trim": 4.0})
	var r := s.try_add([{"type": "chain_hoist", "placement": KitDoc.mount_placement(outside, "top_pick", 0.5)}])
	assert_eq(r["reason"], NO_ANCHOR, "a hoist on a truss in front of the canopy")


## Ruling: a hoist hangs from the canopy over its spot on its truss, worked
## out from the truss's placement: on a truss turned a quarter, only along
## it can tell inside from out.
func test_hoist_spot_on_a_turned_truss() -> void:
	var s := _outdoor()
	# Along Z across the canopy's front edge (z -3.6): along 0.3 is under it
	# at z -3.0, along 0.7 out in front at z -4.2.
	var truss := _add(s, "box_truss", 0.0, -3.6, {"length": "3", "trim": 4.0}, 90.0)
	var hoist := s.add_item("chain_hoist", KitDoc.mount_placement(truss, "top_pick", 0.3))
	assert_true(hoist != "", "a hoist under the canopy")
	var spot: Vector3 = TrussCommon.pick_spot(KitDoc.find_item(s.doc, truss), "top_pick", 0.3)
	var xf: Transform3D = KitWorld.compute(s.doc)["xforms"][hoist]
	assert_vec_near(spot, xf.origin, 1e-6, "where the hoist is drawn")
	assert_vec_near(spot, Vector3(0.0, 4.29, -3.0), 1e-6, "0.3 along a turned truss")
	assert_near(float(_params(s, hoist)["chain"]), 6.0 - 4.69, 1e-6, "hanging from the canopy")
	var r := s.try_add([{"type": "chain_hoist", "placement": KitDoc.mount_placement(truss, "top_pick", 0.7)}])
	assert_eq(r["reason"], NO_ANCHOR, "0.7 along it is out in front")


func test_truss_cant_go_through_the_roof() -> void:
	var s := _outdoor()
	var add := func(p: Dictionary, x: float, z: float, rot := 0.0) -> String:
		return s.try_add([{"type": "box_truss", "params": p, "placement": KitDoc.floor_placement(x, z, rot)}])["reason"]
	assert_eq(add.call({"trim": 5.8}, 0.0, -2.5), ROOF, "5.8 + 0.29 m is over the 6 m clear height")
	assert_eq(add.call({"trim": 5.7}, 0.0, -2.5), "", "5.7 + 0.29 m is under it")
	assert_eq(add.call({"trim": 5.8}, 0.0, -3.7), ROOF, "only an edge under the canopy's front")
	assert_eq(add.call({"trim": 5.8}, 0.0, -6.0), "", "in front of it: open sky")
	# A truss carrying a hoist counts the hoist's body.
	var notices := []
	s.notice.connect(func(t: String) -> void: notices.append(t))
	var truss := _add(s, "box_truss", 0.0, -2.5, {"trim": 5.3})
	assert_true(s.add_item("chain_hoist", KitDoc.mount_placement(truss, "top_pick", 0.5)) != "", "a hoist on a truss at 5.3 m: 5.99 m")
	s.update_params(truss, {"trim": 5.4})
	assert_eq(notices, [ROOF], "raising it to 5.4 m is refused")
	assert_true(float(_params(s, truss)["trim"]) <= 6.0 - 0.69 + 1e-6, "it stops with the hoist under the grid")
	# A tower under the canopy is no taller than its clear height.
	var d := _outdoor()
	d.set_setting("environment.stage.build", "decks")
	d.update_params(_canopy(d)["id"], {"width": 14.0})
	var tower := func(h: float, x: float) -> String:
		return d.try_add([{"type": "truss_tower", "params": {"height": h}, "placement": KitDoc.floor_placement(x, 0.0)}])["reason"]
	assert_eq(tower.call(6.0, 5.3), "", "a 6 m tower under a 6 m roof")
	assert_eq(tower.call(6.5, 5.3), ROOF, "a 6.5 m one would go through it")
	assert_eq(tower.call(10.0, 8.5), "", "beside the canopy: open sky")
	# Only a new fault is refused: a truss already through the roof can
	# still be edited.
	var low := _add(d, "box_truss", 0.0, -2.5, {"trim": 5.7})
	d.update_params(_canopy(d)["id"], {"clear": 5.5})
	assert_near(float(_canopy(d)["params"]["clear"]), 5.7 + 0.29, 1e-3, "lowering the roof onto a truss stops at it")
	assert_near(float(_params(d, low)["trim"]), 5.7, 1e-9)


func test_a_backdrop_hangs_from_a_truss() -> void:
	var s := KitStore.new()
	s.set_setting("environment.deck_set", "metric")
	s.set_setting("environment.mode", "stage")
	var truss := _add(s, "box_truss", 1.0, 2.5, {"length": "3", "trim": 5.0}, 30.0)
	var scrim := s.add_item("scrim_wall", KitDoc.mount_placement(truss, "hang", 0.5), {"kind": "drape", "width": 5.0, "drop": 4.0})
	assert_true(scrim != "", "a drape on the truss's bottom")
	var it := KitDoc.find_item(s.doc, scrim)
	assert_eq([it["params"]["width"], it["params"]["drop"]], [5.0, 4.0], "it keeps its own width and drop")
	var xf: Transform3D = KitWorld.compute(s.doc)["xforms"][scrim]
	var box := xf * _bounds("scrim_wall", it["params"])
	assert_near(box.position.y, 5.0 - 4.0, 0.01, "its bottom 4 m under the trim")
	assert_near(box.end.y, 5.0, 0.01, "its top at the truss's bottom")
	assert_vec_near(xf.origin, Vector3(1.0, 5.0, 2.5), 1e-6, "centred under the truss")
	assert_vec_near(xf.basis.x, Basis(Vector3.UP, deg_to_rad(30.0)).x, 1e-6, "along it")
	assert_eq(s.set_placement(scrim, KitDoc.mount_placement(truss, "hang", 0.9, 45.0)), "", "slid along the truss")
	var p: Dictionary = KitDoc.find_item(s.doc, scrim)["placement"]
	assert_eq([p["along"], p["spin"]], [0.5, 0.0], "it hangs centred under it again")
	assert_eq(s.try_add([{"type": "scrim_wall", "placement": KitDoc.mount_placement(truss, "hang", 0.5)}])["reason"], "That mount is already in use.", "one scrim on a truss")
	# From the catalog with nothing selected: on a truss of its own.
	var plan := PlanAdd.plan(s.doc, "scrim_wall", "", Vector2(0.0, -6.0))
	assert_eq(plan["specs"].map(func(sp: Dictionary) -> String: return sp["type"]), ["box_truss", "scrim_wall"], "a truss comes with it")


func test_parts_rows() -> void:
	var s := _outdoor()
	s.set_setting("units", "cm")
	var rows := {}
	for r in PartsList.rows(s.doc):
		rows[r["label"]] = r["qty"]
	var f := func(m: float) -> String: return Units.format_short(m, "cm")
	assert_eq(rows.get("Roof canopy, %s × %s" % [f.call(9.2), f.call(7.2)]), 1, str(rows))
	assert_eq(rows.get("Scrim wall, %s × %s, mesh" % [f.call(9.2), f.call(6.0)]), 1, "the back wall")
	assert_eq(rows.get("Scrim wall, %s × %s, mesh" % [f.call(7.2), f.call(6.0)]), 2, "the sides")
	var scrim := PartRegistry.get_type("scrim_wall")
	for kind in ["solid", "drape"]:
		assert_eq(scrim.parts_label({"kind": kind, "colour": "#141414", "width": 6.0, "drop": 4.0}, "in"),
			"Scrim wall, %s × %s, %s" % [Units.format_short(6.0, "in"), Units.format_short(4.0, "in"), kind])


## The canopy and its scrims are the stage's: Mirror leaves them exactly as
## they are, each scrim hanging where it did on its own wall.
func test_a_mirrored_canopy_keeps_its_walls() -> void:
	var s := _outdoor()
	s.set_setting("environment.stage.build", "decks")
	var id: String = _canopy(s)["id"]
	assert_eq(s.set_placement(id, KitDoc.floor_placement(1.0, 0.5, 20.0)), "", "setup: moved and turned by hand")
	var walls := _walls(s, id)
	assert_true(walls.size() > 0, "setup: scrims on its walls")
	var canopy := KitDoc.find_item(s.doc, id).duplicate(true)
	var before := KitWorld.compute(s.doc)
	var stand := s.add_item("snare_stand", KitDoc.floor_placement(1.0, 0.0))
	assert_true(stand != "", "setup: a stand on the stage")
	s.mirror_kit()
	assert_near(float(KitDoc.find_item(s.doc, stand)["placement"]["x"]), -1.0, 1e-9, "the stand mirrors")
	assert_eq(KitDoc.find_item(s.doc, id), canopy, "the canopy stays as it was")
	var after := KitWorld.compute(s.doc)
	for wall: String in walls:
		var scrim: Dictionary = walls[wall]
		assert_eq(KitDoc.find_item(s.doc, scrim["id"]), scrim, "the %s's scrim stays on it" % wall)
		var at: Vector3 = (before["xforms"][scrim["id"]] as Transform3D).origin
		assert_vec_near((after["xforms"][scrim["id"]] as Transform3D).origin, at, 1e-9, "where it hung")


## Removing the canopy by hand turns its switch off in the same step, so the
## switch never reads on with no canopy; one undo puts back the canopy, its
## scrims and the switch.
func _assert_removing_turns_the_switch_off(s: KitStore, what: String) -> void:
	var notices := []
	s.notice.connect(func(t: String) -> void: if t == SIZES_ITSELF: notices.append(t))
	var id: String = _canopy(s)["id"]
	var scrims := _ids(_of(s, "scrim_wall"))
	assert_eq(scrims.size(), 3, what + ": setup: three scrims")
	var steps := s._undo.size()
	s.remove(PackedStringArray([id]))
	assert_eq(notices, [], what + ": not refused")
	assert_eq(_of(s, "roof_canopy") + _of(s, "scrim_wall"), [], what + ": the canopy goes, with its scrims")
	assert_false(s.doc["environment"]["stage"]["canopy"], what + ": its switch off")
	assert_eq(s._undo.size(), steps + 1, what + ": in one step")
	s.set_setting("environment.stage.width", 10.0)
	assert_eq(_of(s, "roof_canopy"), [], what + ": a slider doesn't bring it back")
	assert_true(s.undo() and s.undo(), what + ": undo the slider, then the removal")
	assert_eq(_canopy(s).get("id"), id, what + ": the canopy back")
	assert_eq(_ids(_of(s, "scrim_wall")), scrims, what + ": all three scrims back")
	assert_true(s.doc["environment"]["stage"]["canopy"], what + ": and its switch on")


func test_removing_the_canopy_turns_its_switch_off() -> void:
	var s := _outdoor()
	s.set_setting("environment.stage.build", "decks")
	_assert_removing_turns_the_switch_off(s, "Deck by deck")


func test_removing_the_built_canopy_turns_its_switch_off() -> void:
	var s := _outdoor()
	_assert_removing_turns_the_switch_off(s, "Built for you")
	# With the riser on too, which lays Built for you out again on an edit.
	var r := _outdoor()
	r.set_setting("environment.riser.enabled", true)
	_assert_removing_turns_the_switch_off(r, "Built for you with the riser")


## Stairs whose footprint crosses a wall's line leave it open. The first
## visit's stairs (0.56 m long for 0.6 m) stay inside the canopy's 0.6 m
## margin; on a 1 m stage they are 1.12 m long, through its left wall.
## Built for you hangs no scrim there, and takes one down when the stairs
## come to cross its wall: when the stage rises, or when the PA wings move
## the stairs to the back edge (on a stage 3 m deep the left wing is in
## their way). It hangs none back.
func test_stairs_leave_their_wall_open() -> void:
	var low := _outdoor()
	var r: Rect2 = (StageSurface.SOURCES["stage_stairs"]["rect"] as Callable).call(_of(low, "stage_stairs")[0])
	assert_true(r.position.x > -4.6, "setup: the first visit's stairs inside the margin: %s" % r)
	assert_eq(_hung(low), WALLS, "so the first visit has all three scrims")
	var s := _outdoor(false)
	s.set_setting("environment.stage.height", 1.0)
	s.set_setting("environment.stage.depth", 3.0)
	s.set_setting("environment.stage.canopy", true)
	r = (StageSurface.SOURCES["stage_stairs"]["rect"] as Callable).call(_of(s, "stage_stairs")[0])
	assert_true(r.position.x < -4.6 and r.end.x > -4.6, "setup: the stairs cross the left wall: %s" % r)
	_assert_walls(s, _canopy(s), "a 1 m stage", ["back_wall", "right_wall"])
	var right: String = _walls(s, _canopy(s)["id"])["right_wall"]["id"]
	s.set_setting("environment.stage.wings", true)
	r = (StageSurface.SOURCES["stage_stairs"]["rect"] as Callable).call(_of(s, "stage_stairs")[0])
	assert_true(r.position.y < 2.1 and r.end.y > 2.1, "setup: the stairs on the back edge, through the back wall: %s" % r)
	assert_eq(_hung(s), ["right_wall"], "the back scrim taken down, the left not hung again")
	assert_eq(_walls(s, _canopy(s)["id"])["right_wall"]["id"], right, "the right scrim as it was")
	assert_true(s.undo(), "undo")
	assert_eq(_hung(s), ["back_wall", "right_wall"], "the back scrim back")
	# A stage raised under its canopy: the stairs come through, the scrim
	# comes down, in the same step.
	var steps := low._undo.size()
	low.set_setting("environment.stage.height", 1.0)
	assert_eq(_hung(low), ["back_wall", "right_wall"], "raised to 1 m: the left scrim comes down")
	assert_eq(low._undo.size(), steps + 1, "in the same step")
	low.set_setting("environment.stage.height", 0.6)
	assert_eq(_hung(low), ["back_wall", "right_wall"], "lowered again: not hung back")


func test_turning_the_ramp_on_takes_the_back_scrim_down() -> void:
	var s := _outdoor()
	var id: String = _canopy(s)["id"]
	var scrims := _ids(_of(s, "scrim_wall"))
	assert_eq(_hung(s), WALLS, "setup: three scrims")
	var steps := s._undo.size()
	s.set_setting("environment.stage.ramp", true)
	var ramp := _of(s, "loading_ramp")
	assert_eq(ramp.size(), 1, "setup: the ramp")
	var r: Rect2 = (StageSurface.SOURCES["loading_ramp"]["rect"] as Callable).call(ramp[0])
	assert_true(r.position.y < 3.6 and r.end.y > 3.6, "setup: the ramp crosses the back wall: %s" % r)
	assert_eq(_hung(s), ["left_wall", "right_wall"], "the back scrim comes down")
	assert_eq(s._undo.size(), steps + 1, "in the same step as the ramp")
	assert_eq(_canopy(s)["id"], id, "the same canopy")
	assert_true(s.undo(), "undo")
	assert_eq(_of(s, "loading_ramp"), [], "no ramp")
	assert_eq(_ids(_of(s, "scrim_wall")), scrims, "and the back scrim back")


func test_turning_the_ramp_off_leaves_the_back_wall_open() -> void:
	var s := _outdoor()
	s.set_setting("environment.stage.ramp", true)
	assert_eq(_hung(s), ["left_wall", "right_wall"], "setup: the ramp through the back wall")
	s.set_setting("environment.stage.ramp", false)
	assert_eq(_of(s, "loading_ramp"), [], "setup: no ramp")
	assert_eq(_hung(s), ["left_wall", "right_wall"], "the back wall stays open")
	# Nor does the canopy growing round a wider stage hang it back.
	s.set_setting("environment.stage.width", 12.0)
	assert_eq(_hung(s), ["left_wall", "right_wall"], "a slider doesn't hang it back")


## The walls of the kit's canopy that the stairs or ramp `id` crosses.
func _crossed(s: KitStore, id: String) -> Array[String]:
	var it := KitDoc.find_item(s.doc, id)
	var r: Rect2 = (StageSurface.SOURCES[it["type"]]["rect"] as Callable).call(it)
	return RoofCanopy.walls_crossed(_canopy(s), r)


## Deck by deck the stage is the user's: stairs or a ramp laid by hand
## through a scrim's wall take nothing down, whatever lays the stage out
## again or works out what follows.
func test_deck_by_deck_stairs_dont_take_a_scrim_down() -> void:
	var s := _outdoor()
	s.set_setting("environment.stage.build", "decks")
	var scrims := _ids(_of(s, "scrim_wall"))
	assert_eq(scrims.size(), 3, "setup: three scrims")
	# Stairs centred on the left wall's line (clear of the stage's own), a
	# ramp off the back edge.
	var stairs := s.add_item("stage_stairs", KitDoc.floor_placement(-4.6, -1.5, 90.0))
	assert_true(stairs != "", "stairs by hand through the left wall")
	assert_eq(_crossed(s, stairs), ["left_wall"], "setup: the stairs cross the left wall")
	var ramp := s.add_item("loading_ramp", KitDoc.floor_placement(2.0, 3.0 + LoadingRamp.run(0.6) * 0.5, 180.0))
	assert_true(ramp != "", "a ramp by hand off the back edge")
	assert_eq(_crossed(s, ramp), ["back_wall"], "setup: the ramp crosses the back wall")
	assert_eq(_ids(_of(s, "scrim_wall")), scrims, "all three scrims still up")
	# Relay (the sliders and the riser), and sync (a move, a canopy edit).
	s.set_setting("environment.stage.width", 10.0)
	s.set_setting("environment.stage.ramp", true)
	s.set_setting("environment.riser.enabled", true)
	assert_eq(s.set_placement(stairs, KitDoc.floor_placement(-4.6, -1.0, 90.0)), "", "the stairs moved along the wall")
	s.update_params(_canopy(s)["id"], {"clear": 7.0})
	assert_near(float(_canopy(s)["params"]["clear"]), 7.0, 1e-9, "setup: the canopy edited")
	assert_eq(_crossed(s, stairs), ["left_wall"], "setup: still through the left wall")
	assert_eq(_ids(_of(s, "scrim_wall")), scrims, "nothing takes one down")


## Deck by deck the canopy switched on hangs no scrim on a wall the stairs
## laid by hand already come through.
func test_deck_by_deck_canopy_leaves_the_stairs_wall_open() -> void:
	var s := _outdoor(false)
	s.set_setting("environment.stage.build", "decks")
	var stairs := s.add_item("stage_stairs", KitDoc.floor_placement(-4.6, -1.5, 90.0))
	assert_true(stairs != "", "setup: stairs by hand where the left wall will be, clear of the stage's own")
	s.set_setting("environment.stage.canopy", true)
	_assert_size(_canopy(s), [9.2, 7.2, 6.0, 0.0, 0.0, 0.0], "round the decks")
	assert_eq(_crossed(s, stairs), ["left_wall"], "setup: the stairs cross the left wall")
	_assert_walls(s, _canopy(s), "the stairs' wall open", ["back_wall", "right_wall"])


## A roof canopy from the catalog outdoors is the kit's canopy: its switch
## turns on and it takes the build mark, in the step that adds it. Built
## for you lays it round the stage; Deck by deck it stays where it was put,
## as big as it was. It comes bare. One undo takes it and the switch back.
func test_a_catalog_canopy_turns_the_switch_on() -> void:
	for build in ["auto", "decks"]:
		var s := _outdoor(false)
		s.set_setting("environment.stage.build", build)
		var steps := s._undo.size()
		var id := s.add_item("roof_canopy", KitDoc.floor_placement(2.0, -12.0), {"width": 12.0})
		assert_true(id != "", build + ": a canopy from the catalog")
		assert_eq(_of(s, "roof_canopy").size(), 1, build + ": one canopy")
		var it := _canopy(s)
		assert_eq([it.get("id"), it.get("built")], [id, "canopy"], build + ": the kit's canopy")
		assert_true(s.doc["environment"]["stage"]["canopy"], build + ": its switch on")
		assert_eq(_of(s, "scrim_wall"), [], build + ": bare")
		assert_eq(s._undo.size(), steps + 1, build + ": in one step")
		if build == "auto":
			_assert_size(it, [9.2, 7.2, 6.0, 0.0, 0.0, 0.0], "Built for you: round the stage")
		else:
			_assert_size(it, [12.0, 8.0, 6.0, 2.0, -12.0, 0.0], "Deck by deck: where it was put, as big")
		assert_true(s.undo(), build + ": undo")
		assert_eq(_of(s, "roof_canopy"), [], build + ": no canopy")
		assert_false(s.doc["environment"]["stage"]["canopy"], build + ": its switch off")
	# With the riser on (Built for you lays out again on an edit) too.
	var r := _outdoor(false)
	r.set_setting("environment.riser.enabled", true)
	assert_true(r.add_item("roof_canopy", KitDoc.floor_placement(2.0, -12.0)) != "", "with the riser")
	_assert_size(_canopy(r), [9.2, 7.2, 6.0, 0.0, 0.0, 0.0], "with the riser: round the stage")
	assert_true(r.doc["environment"]["stage"]["canopy"], "with the riser: its switch on")


## One roof canopy a kit: a second is refused, from the catalog or as a
## copy, in either way of building.
func test_a_second_canopy_is_refused() -> void:
	for build in ["auto", "decks"]:
		var s := _outdoor()
		s.set_setting("environment.stage.build", build)
		var notices := []
		s.notice.connect(func(t: String) -> void: notices.append(t))
		var id: String = _canopy(s)["id"]
		var before := s.doc.duplicate(true)
		assert_eq(s.try_add([{"type": "roof_canopy", "placement": KitDoc.floor_placement(0.0, -20.0)}])["reason"], ONE_CANOPY, build + ": from the catalog")
		assert_eq(s.add_item("roof_canopy", KitDoc.floor_placement(0.0, -20.0)), "", build + ": not added")
		assert_eq(notices, [ONE_CANOPY], build + ": and said so")
		assert_true(s.duplicate_items(PackedStringArray([id])).is_empty(), build + ": nor a copy")
		assert_eq(notices, [ONE_CANOPY, ONE_CANOPY], build + ": said so, not that there's no room")
		assert_eq(s.doc, before, build + ": the kit as it was")
	var r := _outdoor()
	r.set_setting("environment.riser.enabled", true)
	assert_eq(r.try_add([{"type": "roof_canopy", "placement": KitDoc.floor_placement(0.0, -20.0)}])["reason"], ONE_CANOPY, "with the riser")
	assert_eq(r.try_add([{"type": "roof_canopy", "placement": KitDoc.floor_placement(0.0, -20.0)},
		{"type": "roof_canopy", "placement": KitDoc.floor_placement(0.0, 20.0)}])["reason"], ONE_CANOPY, "nor two at once")
	var none := _outdoor(false)
	assert_eq(none.try_add([{"type": "roof_canopy", "placement": KitDoc.floor_placement(0.0, -20.0)},
		{"type": "roof_canopy", "placement": KitDoc.floor_placement(0.0, 20.0)}])["reason"], ONE_CANOPY, "two at once on a kit with none")


## A kit with a canopy and its switch off (a file): the switch turned on
## makes that canopy the kit's and adds none. Built for you lays it round
## the stage; Deck by deck it stays as it was.
func test_switching_the_canopy_on_keeps_the_one_there() -> void:
	for build in ["auto", "decks"]:
		var o := _outdoor(false)
		o.set_setting("environment.stage.build", build)
		var d := o.doc.duplicate(true)
		var t := PartRegistry.get_type("roof_canopy")
		d["items"].append({"id": "c1", "type": "roof_canopy", "params": t.defaults().merged({"width": 12.0}, true), "placement": KitDoc.floor_placement(2.0, -12.0), "locked": false})
		var s := KitStore.new(d)
		assert_eq(_of(s, "roof_canopy").size(), 1, build + ": setup: the file's canopy")
		assert_false(s.doc["environment"]["stage"]["canopy"], build + ": setup: its switch off")
		s.set_setting("environment.stage.canopy", true)
		assert_eq(_of(s, "roof_canopy").size(), 1, build + ": still one canopy")
		assert_eq([_canopy(s).get("id"), _canopy(s).get("built")], ["c1", "canopy"], build + ": the file's, now the kit's")
		if build == "auto":
			_assert_size(_canopy(s), [9.2, 7.2, 6.0, 0.0, 0.0, 0.0], "Built for you: round the stage")
		else:
			_assert_size(_canopy(s), [12.0, 8.0, 6.0, 2.0, -12.0, 0.0], "Deck by deck: as it was")
	# Switched on with the kit's canopy up, nothing changes.
	var k := _outdoor()
	var id: String = _canopy(k)["id"]
	k.set_setting("environment.stage.canopy", true)
	assert_eq(_of(k, "roof_canopy").size(), 1, "one canopy")
	assert_eq(_canopy(k)["id"], id, "the same")


## A file with two canopies (made elsewhere) opens without trouble: Built
## for you keeps one canopy built for it, as it does any piece it builds
## (the first, its scrims with it); one of the user's beside it stays, and
## Deck by deck both stay. Either way edits go on, a hoist hangs from the
## lower grid and a third canopy is refused.
func test_a_file_with_two_canopies() -> void:
	var o := _outdoor()
	var first: String = _canopy(o)["id"]
	var t := PartRegistry.get_type("roof_canopy")
	for build in ["auto", "decks"]:
		for mark in ["canopy", ""]:
			var what := "%s, %s: " % [build, "both built" if mark != "" else "one the user's"]
			var d := o.doc.duplicate(true)
			d["environment"]["stage"]["build"] = build
			var c2 := {"id": "c2", "type": "roof_canopy", "params": t.defaults().merged({"clear": 5.0}, true), "placement": KitDoc.floor_placement(0.0, 0.0), "locked": false}
			if mark != "":
				c2["built"] = mark
			d["items"].append(c2)
			var r := KitFile.parse(KitFile.serialize(d))
			assert_false(r.has("error"), what + "opens")
			var s := KitStore.new(r["doc"])
			assert_eq(_walls(s, first).size(), 3, what + "the first canopy and its scrims")
			assert_true(s.doc["environment"]["stage"]["canopy"], what + "its switch on")
			if build == "auto" and mark != "":
				assert_eq(_ids(_of(s, "roof_canopy")), [first], what + "Built for you keeps the first")
				continue
			var both := [first, "c2"]
			both.sort()
			assert_eq(_ids(_of(s, "roof_canopy")), both, what + "both")
			var truss := s.add_item("box_truss", KitDoc.floor_placement(0.0, -2.5), {"trim": 3.0})
			assert_true(truss != "", what + "a truss under both")
			var hoist := s.add_item("chain_hoist", KitDoc.mount_placement(truss, "top_pick", 0.5))
			assert_true(hoist != "", what + "a hoist on it")
			assert_near(float(_params(s, hoist)["chain"]), 5.0 - 3.69, 1e-6, what + "hanging from the lower grid")
			assert_eq(s.try_add([{"type": "roof_canopy", "placement": KitDoc.floor_placement(0.0, -20.0)}])["reason"], ONE_CANOPY, what + "no third")
			s.set_setting("environment.stage.width", 10.0)
			assert_eq(_of(s, "roof_canopy").size(), 2, what + "both stay as the stage is laid out")
			assert_eq(_walls(s, first).size(), 3, what + "the first's scrims too")
			if build == "decks":
				s.update_params("c2", {"width": 12.0})
				assert_near(float(_params(s, "c2")["width"]), 12.0, 1e-9, what + "either canopy edited")
