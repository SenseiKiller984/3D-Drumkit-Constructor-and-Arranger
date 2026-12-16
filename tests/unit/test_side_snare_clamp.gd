extends TestCase
## A side snare added or dropped with a stand or rack tube as its target goes
## on a clamp and a side snare holder by itself; every other piece that sits
## in a snare basket is added as before.

const IN := 0.0254


func _types(plan: Dictionary) -> Array:
	return plan.get("specs", []).map(func(s): return s["type"])


func _new_types(r: Dictionary) -> Array:
	var out := []
	for id in r["ids"]:
		out.append(KitDoc.find_item(r["work"], id)["type"])
	return out


func _first(doc: Dictionary, type_id: String) -> Dictionary:
	for it in doc["items"]:
		if it["type"] == type_id:
			return it
	return {}


## A throne at (0, 60) cm and a straight cymbal stand at (40, -10) cm turned `rot`.
func _stand_kit(rot: float = 0.0) -> Array:
	var b := KitBuilder.new()
	b.on_floor("throne", 0, 60)
	var stand := b.on_floor("straight_cymbal_stand", 40, -10, rot)
	return [KitStore.new(b.doc("Stand")), stand]


func test_side_snare_dropped_on_a_stand_clamps_on() -> void:
	var k := _stand_kit()
	var store: KitStore = k[0]
	var r := DropPlan.compute(store, "side_snare", k[1], Vector2(0.4, -0.1))
	assert_eq(r["error"], "")
	assert_eq(_new_types(r), ["multi_clamp", "side_snare_holder", "side_snare"])
	assert_eq(r["target"], k[1])
	assert_eq(r["reason"], "")
	var clamp := _first(r["work"], "multi_clamp")
	assert_eq([clamp["placement"].get("parent", ""), clamp["placement"].get("socket", "")], [k[1], "tube"])


func test_side_snare_hangs_clear_of_the_tube_toward_the_drummer() -> void:
	for rot in [0.0, 90.0, 180.0, 270.0]:
		var k := _stand_kit(rot)
		var store: KitStore = k[0]
		var r := DropPlan.compute(store, "side_snare", k[1], Vector2(0.4, -0.1))
		assert_eq(r["reason"], "", "turned %s" % rot)
		if r["ids"].size() != 3:
			continue
		var xf: Dictionary = KitWorld.compute(r["work"])["xforms"]
		var snare: Vector3 = (xf[r["ids"][2]] as Transform3D).origin
		var stand: Vector3 = (xf[k[1]] as Transform3D).origin
		var throne := Vector3(0, 0, 0.6)
		var off := Vector2(snare.x - stand.x, snare.z - stand.z).length()
		assert_true(off >= 5 * IN + 0.02, "turned %s: %.3f m from the tube" % [rot, off])
		var near := Vector2(snare.x - throne.x, snare.z - throne.z).length() < Vector2(stand.x - throne.x, stand.z - throne.z).length()
		assert_true(near, "turned %s: on the drummer's side (%s, stand %s)" % [rot, snare, stand])


func test_side_snare_clamps_onto_a_rack() -> void:
	var b := KitBuilder.new()
	b.on_floor("throne", 0, 60)
	var rack := b.on_floor("drum_rack", 0, -20)
	var doc := b.doc("Rack")
	var plan := PlanAdd.plan(doc, "side_snare", rack, Vector2.ZERO)
	assert_eq(_types(plan), ["multi_clamp", "side_snare_holder", "side_snare"])
	if _types(plan).size() != 3:
		return
	var rt := PartRegistry.get_type("drum_rack")
	var tubes := rt.sockets(KitDoc.find_item(doc, rack)["params"]).filter(func(s): return s.is_tube()).map(func(s): return s.id)
	var placement: Dictionary = plan["specs"][0]["placement"]
	assert_eq(placement["parent"], rack)
	assert_true(tubes.has(placement["socket"]), "on a rack tube: %s" % placement["socket"])


func test_side_snare_beside_a_full_snare_stand() -> void:
	var b := KitBuilder.new()
	b.on_floor("throne", 0, 60)
	var stand := b.on_floor("snare_stand", 0, 20)
	var main := b.on(stand, "basket", "snare_drum")
	var store := KitStore.new(b.doc("Snare"))
	var plan := PlanAdd.plan(store.doc, "side_snare", stand, Vector2.ZERO)
	assert_eq(_types(plan), ["multi_clamp", "side_snare_holder", "side_snare"])
	if _types(plan).size() == 3:
		assert_eq([plan["specs"][0]["placement"]["parent"], plan["specs"][0]["placement"]["socket"]], [stand, "tube"])
	# Dropped there (nothing moved aside), it goes on beside the snare: about
	# as high, and not under it.
	var r := DropPlan.compute(store, "side_snare", stand, Vector2(0, 0.2))
	assert_eq(r["reason"], "", "dropped beside a full snare stand")
	if r["ids"].size() != 3:
		return
	var w: Dictionary = KitWorld.compute(r["work"])["xforms"]
	var side: Vector3 = (w[r["ids"][2]] as Transform3D).origin
	var snare: Vector3 = (w[main] as Transform3D).origin
	assert_true(absf(_batter_y(r["work"], r["ids"][2]) - _batter_y(r["work"], main)) <= 0.1,
		"side snare %.3f m, snare %.3f m" % [_batter_y(r["work"], r["ids"][2]), _batter_y(r["work"], main)])
	assert_true(Vector2(side.x - snare.x, side.z - snare.z).length() >= 7 * IN + 5 * IN, "beside the snare, not under it: %s vs %s" % [side, snare])


func test_other_pieces_add_as_before() -> void:
	var k := _stand_kit()
	var doc: Dictionary = (k[0] as KitStore).doc
	var want := {
		"snare_drum": ["snare_stand", "snare_drum"],
		"darbuka": ["snare_stand", "darbuka"],
		"mesh_pad": ["multi_clamp", "tom_arm", "mesh_pad"],
		"multi_pad": ["multi_clamp", "tom_arm", "multi_pad"],
		"cowbell": ["multi_clamp", "percussion_arm", "cowbell"],
	}
	for id in want:
		var plan := PlanAdd.plan(doc, id, k[1], Vector2.ZERO)
		assert_eq(_types(plan), want[id], id)
		if id == "cowbell" and _types(plan).size() == 3:
			assert_eq(float(plan["specs"][0]["placement"]["spin"]), 0.0, "the cowbell's clamp keeps today's spin")


func test_one_undo_takes_the_whole_chain_back() -> void:
	var k := _stand_kit()
	var store: KitStore = k[0]
	var before := JSON.stringify(store.doc)
	var plan := PlanAdd.plan(store.doc, "side_snare", k[1], Vector2.ZERO)
	assert_eq(store.add_items(plan["specs"]).size(), 3)
	store.undo()
	assert_eq(JSON.stringify(store.doc), before)


## World height of a drum's batter head (its first strike point).
func _batter_y(doc: Dictionary, id: String) -> float:
	var it := KitDoc.find_item(doc, id)
	var t := PartRegistry.get_type(it["type"])
	var xf: Transform3D = KitWorld.compute(doc)["xforms"][id]
	return (xf * (t.strike_points(it["params"])[0]["pos"] as Vector3)).y


## Where a side snare added on its own (on its own snare stand) has its head.
func _own_stand_height() -> float:
	var store := KitStore.new(KitBuilder.new().doc("Empty"))
	var ids := store.add_items(PlanAdd.plan(store.doc, "side_snare", "", Vector2.ZERO)["specs"])
	return _batter_y(store.doc, ids[1])


func test_side_snare_hangs_at_the_snare_height() -> void:
	# With a snare in the kit: as high as its head, on each kind of stand.
	for stand_type in ["straight_cymbal_stand", "boom_cymbal_stand", "hihat_stand"]:
		var b := KitBuilder.new()
		b.on_floor("throne", 0, 60)
		var main := b.on(b.on_floor("snare_stand", -25, 20), "basket", "snare_drum")
		var stand := b.on_floor(stand_type, 45, -15)
		var store := KitStore.new(b.doc("Stands"))
		var r := DropPlan.compute(store, "side_snare", stand, Vector2(0.45, -0.15))
		assert_eq(r["reason"], "", stand_type)
		if r["ids"].size() != 3:
			continue
		var side := _batter_y(r["work"], r["ids"][2])
		var want := _batter_y(r["work"], main)
		assert_true(absf(side - want) <= 0.1, "%s: side snare %.3f m, snare %.3f m" % [stand_type, side, want])
	# With no snare: as high as on its own stand, on a rack too.
	var own := _own_stand_height()
	var rb := KitBuilder.new()
	rb.on_floor("throne", 0, 60)
	var rack := rb.on_floor("drum_rack", 0, -20)
	var rs := KitStore.new(rb.doc("Rack"))
	var rr := DropPlan.compute(rs, "side_snare", rack, Vector2(0, -0.2))
	assert_eq(rr["reason"], "", "on a rack")
	if rr["ids"].size() == 3:
		var y := _batter_y(rr["work"], rr["ids"][2])
		assert_true(absf(y - own) <= 0.1, "on a rack: %.3f m, own stand %.3f m" % [y, own])


func test_a_holder_added_on_a_stand_takes_a_side_snare() -> void:
	for rot in [0.0, 90.0, 180.0, 270.0]:
		var k := _stand_kit(rot)
		var store: KitStore = k[0]
		var ids := store.add_items(PlanAdd.plan(store.doc, "side_snare_holder", k[1], Vector2.ZERO)["specs"])
		assert_eq(ids.size(), 2, "turned %s: holder on" % rot)
		if ids.size() != 2:
			continue
		var r := DropPlan.compute(store, "side_snare", ids[1], Vector2(0.4, -0.1))
		assert_eq(r["reason"], "", "turned %s: a side snare into the holder" % rot)
		if r["ids"].size() == 1:
			var y := _batter_y(r["work"], r["ids"][0])
			assert_true(absf(y - _own_stand_height()) <= 0.1, "turned %s: %.3f m" % [rot, y])
