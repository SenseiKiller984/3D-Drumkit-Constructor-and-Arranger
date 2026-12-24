extends TestCase
## The cocktail drum: a tall drum played standing, with a built-in pedal that
## beats the bottom head from below, snare wires and an optional cymbal holder.

const IN := 0.0254


func _t() -> PartType:
	return PartRegistry.get_type("cocktail_drum")


func _has() -> bool:
	assert_true(_t() != null, "cocktail_drum is in the catalog")
	return _t() != null


func _with(over: Dictionary) -> Dictionary:
	return _t().defaults().merged(over, true)


func _strike(p: Dictionary, sid: String) -> Dictionary:
	for sp in _t().strike_points(p):
		if sp["id"] == sid:
			return sp
	return {}


## Bounds of the first node called `node_name` under `root`, in `root`'s space.
static func _bounds_in(root: Node3D, node_name: String) -> AABB:
	var n := root.find_child(node_name, true, false) as Node3D
	if n == null:
		return AABB(Vector3(INF, INF, INF), Vector3.ZERO)
	var xf := Transform3D.IDENTITY
	var up := n.get_parent() as Node3D
	while up != null and up != root:
		xf = up.transform * xf
		up = up.get_parent() as Node3D
	return xf * MeshKit.aabb_of_node(n)


## A kit with a throne and a cocktail drum (cymbal holder on): [store, drum id].
func _holder_kit() -> Array:
	var b := KitBuilder.new()
	b.on_floor("throne", 0, 60)
	var drum := b.on_floor("cocktail_drum", 0, -20, 0, {"cymbal_holder": true})
	return [KitStore.new(b.doc("Cocktail")), drum]


func test_cocktail_drum_entry() -> void:
	if not _has():
		return
	var t := _t()
	assert_eq(t.name, "Cocktail drum")
	assert_eq(t.category, "drums")
	assert_eq(t.subcategory, "Specialty")
	assert_true(t.is_floor())
	for row in [["diameter", 12.0, 16.0, 14.0], ["depth", 18.0, 28.0, 22.0], ["top_height", 65.0, 90.0, 75.0], ["cymbal_height", 15.0, 45.0, 30.0]]:
		var d := t.param(row[0])
		assert_true(d != null, row[0])
		if d != null:
			assert_eq([d.min_value, d.max_value, d.default_value], [row[1], row[2], row[3]], row[0])
	assert_eq(t.defaults()["snares"], true)
	assert_eq(t.defaults()["cymbal_holder"], false)
	assert_eq(t.parts_label(t.defaults(), "in"), "Cocktail drum 14 × 22 in")


func test_top_head_height() -> void:
	if not _has():
		return
	var t = _t()
	var top := _strike(t.defaults(), "top")
	assert_near((top["pos"] as Vector3).y, 0.75, 0.001)
	assert_eq(top["limb"], "hand")
	assert_vec_near(top["normal"], Vector3.UP, 1e-6)
	var tall := _with({"depth": 28.0, "top_height": 65.0})
	assert_near(t.top_y(tall), 28 * IN + 0.16, 1e-6)
	for level in ["normal", "high"]:
		Detail.set_level(level)
		for p in [t.defaults(), tall]:
			var n: Node3D = t.build(p)
			assert_true(MeshKit.aabb_of(n).position.y >= -0.001, "%s: nothing below the floor (%s)" % [level, MeshKit.aabb_of(n)])
			n.free()


func test_pedal_beats_the_bottom_head_from_below() -> void:
	if not _has():
		return
	var t = _t()
	for level in ["normal", "high"]:
		Detail.set_level(level)
		for over in [{}, {"depth": 18.0, "top_height": 90.0}, {"depth": 28.0, "top_height": 65.0}]:
			var p := _with(over)
			var r: float = float(p["diameter"]) * IN * 0.5
			var bottom: float = t.bottom_y(p)
			var n: Node3D = t.build(p)
			var b := _bounds_in(n, "Beater")
			var what := "%s %s: beater %s, bottom head %.3f" % [level, over, b, bottom]
			assert_true(b.end.y >= bottom - 0.03 and b.end.y <= bottom - 0.004, what)
			var c := b.get_center()
			assert_true(Vector2(c.x, c.z).length() <= 0.8 * r, what + " under the head")
			n.free()
			var pedal := _strike(p, "pedal")
			assert_eq(pedal.get("limb", ""), "foot")
			assert_true((pedal["pos"] as Vector3).y < 0.1 and (pedal["pos"] as Vector3).z > r, "pedal at %s" % pedal["pos"])


func test_snare_wires_switch() -> void:
	if not _has():
		return
	var t := _t()
	for level in ["normal", "high"]:
		Detail.set_level(level)
		var on := t.build(t.defaults())
		assert_true(on.find_child("Strainer", true, false) != null and on.find_child("SnareWires", true, false) != null, level + " snares on")
		on.free()
		var off := t.build(_with({"snares": false}))
		assert_true(off.find_child("Strainer", true, false) == null and off.find_child("SnareWires", true, false) == null, level + " snares off")
		off.free()


func test_cymbal_holder_gives_a_cymbal_post() -> void:
	if not _has():
		return
	var t := _t()
	assert_eq(t.sockets(t.defaults()).filter(func(s: Socket) -> bool: return s.kind != Socket.HOOP).size(), 0)
	var p := _with({"cymbal_holder": true})
	var socks := t.sockets(p)
	socks.assign(socks.filter(func(s: Socket) -> bool: return s.kind != Socket.HOOP))
	assert_eq(socks.size(), 1)
	if socks.size() == 1:
		assert_eq([socks[0].id, socks[0].kind], ["cymbal", Socket.CYMBAL_POST])
		var pose := socks[0].pose(0.0)
		assert_vec_near(pose.origin, Vector3(0, 0.75 + 0.30 + StandKit.TILTER_POST, -(7 * IN + 0.03)), 0.001)
		assert_vec_near(pose.basis.y, Vector3.UP, 1e-6)
	for level in ["normal", "high"]:
		Detail.set_level(level)
		var with := t.build(p)
		var without := t.build(t.defaults())
		assert_true(with.find_child("CymbalHolder", true, false) != null, level + " holder drawn")
		assert_true(without.find_child("CymbalHolder", true, false) == null, level + " no holder by default")
		with.free()
		without.free()


func test_a_cymbal_goes_on_the_holder() -> void:
	if not _has():
		return
	var k := _holder_kit()
	var store: KitStore = k[0]
	var plan := PlanAdd.plan(store.doc, "crash_cymbal", k[1], Vector2.ZERO)
	assert_eq(plan.get("specs", []).size(), 1)
	if plan.get("specs", []).size() == 1:
		assert_eq([plan["specs"][0]["placement"]["parent"], plan["specs"][0]["placement"]["socket"]], [k[1], "cymbal"])
		assert_eq(store.add_items(plan["specs"]).size(), 1)


func test_switching_the_holder_off_takes_its_cymbal_off() -> void:
	if not _has():
		return
	var k := _holder_kit()
	var store: KitStore = k[0]
	var ids := store.add_items(PlanAdd.plan(store.doc, "crash_cymbal", k[1], Vector2.ZERO)["specs"])
	assert_eq(ids.size(), 1)
	var notes := []
	store.notice.connect(func(t: String) -> void: notes.append(t))
	store.update_params(k[1], {"cymbal_holder": false})
	assert_true(KitDoc.find_item(store.doc, ids[0]).is_empty(), "the crash came off")
	assert_eq(notes.size(), 1, "with a notice")
	store.undo()
	var crash := KitDoc.find_item(store.doc, ids[0])
	assert_eq([crash.get("placement", {}).get("parent", ""), crash.get("placement", {}).get("socket", "")], [k[1], "cymbal"])


func test_search_finds_the_cocktail_drum() -> void:
	if not _has():
		return
	for q in ["cocktail", "cocktail kit"]:
		assert_true(CatalogPanel.matches(_t(), q), q)
