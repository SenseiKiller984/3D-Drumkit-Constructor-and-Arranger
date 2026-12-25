extends TestCase
## Drum hoop sockets, the surface radius on strike points, and the Sound category.

const HOOPED := ["snare_drum", "side_snare", "rack_tom", "floor_tom", "cocktail_drum", "gong_drum", "roto_tom", "timbales",
	"tube_toms", "marching_snare", "marching_tenors", "marching_bass", "surdo", "repinique", "caixa", "cuica", "conga", "bongos"]


## A stand-in for the rim clip: anything that mounts on a hoop.
class FxHoopClip:
	extends PartType

	func _init() -> void:
		id = "fx_hoop_clip"
		name = "Fixture hoop clip"
		category = "sound"
		mounts_on = PackedStringArray([Socket.HOOP])

	func build(_p: Dictionary) -> Node3D:
		return FixtureTypes.box()


## Takes the fixture out of the registry again, so that only the test that
## mounts it ever sees it. Every test that calls _clip_on ends with this.
func _drop_clip() -> void:
	PartRegistry._types.erase("fx_hoop_clip")


func _hoops(t: PartType, p: Dictionary) -> Array:
	return t.sockets(p).filter(func(s: Socket) -> bool: return s.kind == Socket.HOOP)


func _of_type(doc: Dictionary, type: String) -> Dictionary:
	for it in doc["items"]:
		if it["type"] == type:
			return it
	return {}


func test_hoop_pose_goes_round_the_ring() -> void:
	var s := Socket.hoop("hoop", "Hoop", Vector3(0, 0.1, 0), 0.18)
	assert_true(s.is_tube())
	assert_eq(s.capacity, -1)
	assert_near(s.length(), TAU * 0.18, 1e-6)
	var p0 := s.pose(0.0)
	assert_vec_near(p0.origin, Vector3(0, 0.1, 0.18), 1e-5)
	assert_vec_near(p0.basis.y, Vector3.UP, 1e-5)
	assert_vec_near(p0.basis.z, Vector3(0, 0, 1), 1e-5)
	assert_vec_near(s.pose(0.25).origin, Vector3(0.18, 0.1, 0), 1e-5)
	assert_vec_near(s.pose(0.25).basis.z, Vector3(1, 0, 0), 1e-5)
	assert_vec_near(s.pose(0.25).basis.x, s.pose(0.25).basis.y.cross(s.pose(0.25).basis.z), 1e-5)


func test_hoop_points_are_a_closed_ring() -> void:
	var s := Socket.hoop("hoop", "Hoop", Vector3(0, 0.1, 0), 0.18)
	var pts := s.points()
	assert_eq(pts.size(), 49, "48 segments, the first point repeated")
	assert_vec_near(pts[0], pts[48], 1e-6)
	for q in pts:
		assert_near(q.distance_to(Vector3(0, 0.1, 0)), 0.18, 1e-5)


func test_hooped_drums_have_a_hoop_at_each_batter_head() -> void:
	for type_id in HOOPED:
		var t := PartRegistry.get_type(type_id)
		var p := t.defaults()
		var heads := t.strike_points(p).filter(func(sp: Dictionary) -> bool: return sp["limb"] == "hand")
		var hoops := _hoops(t, p)
		assert_eq(hoops.size(), heads.size(), type_id + ": one hoop per head")
		for i in hoops.size():
			var s: Socket = hoops[i]
			var pose := s.pose(0.0)
			var radius := s.length() / TAU
			var centre := pose.origin - pose.basis.z * radius
			assert_true(centre.distance_to(heads[i]["pos"]) <= 0.01, "%s %s is at its head" % [type_id, s.id])
			assert_near(radius, float(heads[i].get("radius", 0.0)), 0.015, "%s %s radius" % [type_id, s.id])
			assert_vec_near(pose.basis.y, heads[i]["normal"], 1e-4, type_id + " " + s.id + " up")
			var id := "hoop" if heads.size() == 1 and type_id != "tube_toms" else "hoop_%d" % (i + 1)
			assert_eq(s.id, id, type_id)


func test_other_types_have_no_hoop() -> void:
	for t in PartRegistry.all():
		if not HOOPED.has(t.id):
			assert_true(_hoops(t, t.defaults()).is_empty(), t.id + " has a hoop")


func _clip_on(doc: Dictionary, parent: Dictionary, socket: String, along: float) -> void:
	if PartRegistry.get_type("fx_hoop_clip") == null:
		PartRegistry.register(FxHoopClip.new())
	doc["items"].append({"id": "clip", "type": "fx_hoop_clip", "params": {}, "placement": KitDoc.mount_placement(parent["id"], socket, along), "locked": false})


func _assert_mirrors(doc: Dictionary, label: String) -> void:
	var c := float(KitDoc.first_throne(doc).get("placement", {}).get("x", 0.0))
	var before: Vector3 = (KitWorld.compute(doc)["xforms"]["clip"] as Transform3D).origin
	var after: Vector3 = (KitWorld.compute(KitMirror.mirrored(doc))["xforms"]["clip"] as Transform3D).origin
	assert_vec_near(after, Vector3(2.0 * c - before.x, before.y, before.z), 0.001, label)


func test_mirroring_a_hoop_mount_goes_round_the_other_way() -> void:
	var doc := StarterKits.build("Rock 5-piece")
	_clip_on(doc, _of_type(doc, "snare_drum"), "hoop", 0.25)
	var mirrored := KitMirror.mirrored(doc)
	assert_near(KitDoc.find_item(mirrored, "clip")["placement"]["along"], 0.75, 1e-9)
	_assert_mirrors(doc, "snare")
	KitDoc.find_item(doc, "clip")["placement"]["along"] = 0.0
	assert_near(KitDoc.find_item(KitMirror.mirrored(doc), "clip")["placement"]["along"], 0.0, 1e-9)
	_drop_clip()


func test_mirroring_keeps_a_hoop_mount_on_its_own_drum() -> void:
	for spec in [["timbales", "hoop_1"], ["bongos", "hoop_2"], ["tube_toms", "hoop_1"], ["marching_tenors", "hoop_1"], ["marching_bass", "hoop_1"]]:
		var t := PartRegistry.get_type(spec[0])
		var parent := {"id": "drum", "type": spec[0], "params": t.defaults(), "placement": KitDoc.floor_placement(0.4, -0.2, 30), "locked": false}
		var doc := FixtureTypes.doc_with([parent])
		if not t.is_floor():
			parent["placement"] = KitDoc.mount_placement("stand", "post")
			var stand := PartRegistry.get_type("tom_stand")
			doc["items"].append({"id": "stand", "type": "tom_stand", "params": stand.defaults(), "placement": KitDoc.floor_placement(0.4, -0.2, 30), "locked": false})
		_clip_on(doc, parent, spec[1], 0.2)
		_assert_mirrors(doc, spec[0])
	_drop_clip()


func test_duplicating_a_hoop_mount_wraps_round_the_ring() -> void:
	var doc := StarterKits.build("Rock 5-piece")
	_clip_on(doc, _of_type(doc, "snare_drum"), "hoop", 0.95)
	var store := KitStore.new(doc)
	var copies := store.duplicate_items(PackedStringArray(["clip"]))
	assert_eq(copies.size(), 1)
	if copies.size() == 1:
		assert_near(KitDoc.find_item(store.doc, copies[0])["placement"]["along"], 0.05, 1e-9)
	_drop_clip()


func test_edit_panel_turns_a_hoop_mount_in_degrees() -> void:
	var doc := StarterKits.build("Rock 5-piece")
	_clip_on(doc, _of_type(doc, "snare_drum"), "hoop", 0.25)
	var store := KitStore.new(doc)
	var panel := PropertiesPanel.new()
	Engine.get_main_loop().root.add_child(panel)
	panel.bind(store)
	panel.show_selection(PackedStringArray(["clip"]))
	var f: ParamField = panel.fields.get("along")
	assert_true(f != null)
	if f != null:
		assert_eq(f.def.label, "Around the hoop")
		assert_eq(f.def.unit, "deg")
		assert_near(f.def.min_value, 0.0)
		assert_near(f.def.max_value, 360.0)
		assert_near(f.value, 90.0, 1e-6)
		panel._apply_place("clip", "along", 270.0)
		assert_near(KitDoc.find_item(store.doc, "clip")["placement"]["along"], 0.75, 1e-9)
		panel.refresh()
		assert_near(f.value, 270.0, 1e-6)
	panel.free()
	_drop_clip()


func test_clamps_do_not_go_on_drum_hoops() -> void:
	var doc := StarterKits.build("Rock 5-piece")
	var snare: String = _of_type(doc, "snare_drum")["id"]
	assert_true(PlanAdd.clamp_chain(doc, "crash_cymbal", snare, "hoop", 0.5).is_empty())
	var res := PlanAdd.plan(doc, "splash_cymbal", snare, Vector2.ZERO)
	for spec in res.get("specs", []):
		assert_false(spec["placement"].get("parent", "") == snare, "nothing is clamped to the snare")


func test_hand_strike_points_of_drums_and_cymbals_have_a_radius() -> void:
	for t in PartRegistry.all():
		if t.category in ["drums", "cymbals"]:
			for sp in t.strike_points(t.defaults()):
				if sp["limb"] == "hand":
					assert_true(float(sp.get("radius", 0.0)) > 0.0, "%s %s" % [t.id, sp["id"]])


func test_surface_radius_is_the_head_or_cymbal_radius() -> void:
	var snare := PartRegistry.get_type("snare_drum")
	assert_near(snare.strike_points(snare.defaults())[0]["radius"], Units.to_m(14.0, "in") * 0.5)
	var cajon := PartRegistry.get_type("cajon")
	assert_near(cajon.strike_points(cajon.defaults())[0]["radius"], 0.15)


func test_sound_sits_between_electronics_and_stage() -> void:
	assert_eq(PartRegistry.CATEGORY_ORDER, ["drums", "cymbals", "hardware", "percussion", "electronic", "sound", "stage", "room"])
	assert_eq(CatalogPanel.CATEGORY_NAMES["sound"], "Sound")
	assert_eq(PartsList.CATEGORY_NAMES["sound"], "Sound")


## Declared last, so it runs after every test that mounts the fixture.
func test_the_fixture_clip_does_not_outlive_its_tests() -> void:
	assert_eq(PartRegistry.get_type("fx_hoop_clip"), null)
