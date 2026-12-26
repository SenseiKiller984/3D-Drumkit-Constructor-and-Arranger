extends TestCase
## Mic cables and digital snakes: their paths, standard lengths, drawing and
## parts list rows.


func before_each() -> void:
	Detail.set_level("normal")


## A boom stand with an instrument mic at (x, z) cm, plugged into `plug`.
func _mic(b: KitBuilder, x: float, z: float, plug: String, input: int = 1) -> String:
	var stand := b.on_floor("boom_mic_stand", x, z)
	return b.on(stand, "clip", "instrument_mic", {"plug": plug, "input": input})


func _runs(doc: Dictionary) -> Array[Dictionary]:
	return MicCables.runs(doc, KitWorld.compute(doc))


func _anchor(doc: Dictionary, id: String) -> Vector3:
	var it := KitDoc.find_item(doc, id)
	return (KitWorld.compute(doc)["xforms"][id] as Transform3D) * (PartRegistry.get_type(it["type"]).cable_anchor(it["params"]) as Vector3)


func _path_length(pts: PackedVector3Array) -> float:
	var d := 0.0
	for i in range(1, pts.size()):
		d += pts[i - 1].distance_to(pts[i])
	return d


## Whether some point of `pts` is within a millimetre of `p`.
func _passes(pts: PackedVector3Array, p: Vector3) -> bool:
	for q in pts:
		if q.distance_to(p) < 0.001:
			return true
	return false


func test_standard_lengths_round_up() -> void:
	assert_eq(MicCables.standard(4.2, "xlr", "cm"), 5.0)
	assert_eq(MicCables.standard(31.0, "xlr", "cm"), 40.0)
	assert_eq(MicCables.standard(4.2, "xlr", "in"), 15.0)
	assert_eq(MicCables.standard(16.0, "snake", "cm"), 30.0)
	assert_eq(MicCables.standard(101.0, "snake", "in"), 350.0)


func test_a_stand_mic_cable_goes_down_then_along_the_floor() -> void:
	var b := KitBuilder.new()
	var box := b.on_floor("stage_box", 300, 0)
	var mic := _mic(b, 0, 0, box)
	var doc := b.doc("t")
	var runs := _runs(doc)
	assert_eq(runs.size(), 1)
	if runs.size() != 1:
		return
	var run := runs[0]
	assert_eq([run["kind"], run["from"], run["to"], run["unit"]], ["xlr", mic, box, "ft"])
	var pts: PackedVector3Array = run["points"]
	assert_vec_near(pts[0], _anchor(doc, mic))
	assert_vec_near(pts[pts.size() - 1], _anchor(doc, box))
	var floor_at := -1
	for i in pts.size():
		if absf(pts[i].y - 0.01) < 1e-5:
			floor_at = i
			break
		if i > 0:
			assert_true(pts[i].y <= pts[i - 1].y + 1e-5, "goes down, point %d" % i)
	assert_true(floor_at > 0, "reaches the floor")
	for i in range(floor_at, pts.size() - 1):
		assert_near(pts[i].y, 0.01, 1e-5, "along the floor")
	assert_near(run["length"], _path_length(pts) * 1.10 + 0.3, 1e-4)
	assert_eq(run["standard"], MicCables.standard(run["length"], "xlr", "in"))


func test_a_rim_clip_cable_never_rises_above_the_mic() -> void:
	var doc := StarterKits.build("Rock 5-piece")
	var tom: Dictionary = doc["items"].filter(func(it: Dictionary) -> bool: return it["type"] == "rack_tom")[0]
	var hoop := ""
	for s in PartRegistry.get_type("rack_tom").sockets(tom["params"]):
		if s.kind == Socket.HOOP:
			hoop = s.id
			break
	var b := KitBuilder.new()
	var box := b.on_floor("stage_box", 200, 0)
	var clip := b.on(tom["id"], hoop, "drum_rim_clip")
	var mic := b.on(clip, "clip", "instrument_mic", {"plug": box, "input": 1})
	doc["items"].append_array(b.doc("t")["items"])
	var runs := _runs(doc)
	assert_eq(runs.size(), 1)
	if runs.size() != 1:
		return
	var pts: PackedVector3Array = runs[0]["points"]
	assert_vec_near(pts[0], _anchor(doc, mic))
	for p in pts:
		assert_true(p.y <= pts[0].y + 1e-5, "at or below the mic: %s" % p)
	var world := KitWorld.compute(doc)
	assert_true(_passes(pts, KitWorld.socket_world(doc, world, tom["id"], hoop, 0.5).origin), "by the clip's clamp")


func test_the_floor_leg_steps_at_a_riser_edge() -> void:
	var b := KitBuilder.new()
	var box := b.on_floor("stage_box", 300, 0)
	_mic(b, 0, 0, box)
	var doc := b.doc("t")
	doc["environment"]["riser"] = {"enabled": true, "width": 2.4, "depth": 2.4, "height": 0.4, "x": 0.0, "z": 0.0}
	StageRules.sync(doc)
	var runs := _runs(doc)
	assert_eq(runs.size(), 1)
	if runs.size() != 1:
		return
	var pts: PackedVector3Array = runs[0]["points"]
	var top := -1
	for i in pts.size() - 1:
		if absf(pts[i].x - 1.2) < 1e-5 and absf(pts[i].y - 0.41) < 1e-5:
			top = i
	assert_true(top >= 0, "a point on the riser's edge")
	if top >= 0:
		assert_vec_near(pts[top + 1], Vector3(1.2, 0.01, pts[top].z))


func test_a_snake_on_a_stage_crosses_the_stage_front() -> void:
	var b := KitBuilder.new()
	var desk := b.on_floor("mixing_console", 100, -1100)
	var box := b.on_floor("stage_box", 250, 0, 0, {"console": desk})
	var doc := b.doc("t")
	# The 8 x 6 m stage a metric kit's first visit gives, laid in decks.
	doc["environment"]["deck_set"] = "metric"
	doc["environment"]["stage"] = StageRules.defaults("stage", "metric")
	doc["environment"]["mode"] = "stage"
	StageRules.relay(doc)
	StageRules.sync(doc)
	var runs := _runs(doc)
	assert_eq(runs.size(), 1)
	if runs.size() != 1:
		return
	assert_eq([runs[0]["kind"], runs[0]["from"], runs[0]["to"]], ["snake", box, desk])
	var pts: PackedVector3Array = runs[0]["points"]
	assert_vec_near(pts[0], _anchor(doc, box))
	assert_vec_near(pts[pts.size() - 1], _anchor(doc, desk))
	var edge := -1
	for i in pts.size() - 1:
		if absf(pts[i].z + 3.0) < 1e-5 and absf(pts[i].y - 0.61) < 1e-5:
			edge = i
	assert_true(edge >= 0, "a point on the stage's front edge")
	if edge >= 0:
		assert_vec_near(pts[edge], Vector3(1.0, 0.61, -3.0))
		assert_vec_near(pts[edge + 1], Vector3(1.0, 0.01, -3.0))
	for p in pts:
		if p.z < -3.001 and p.distance_to(_anchor(doc, desk)) > 0.001:
			assert_near(p.y, 0.01, 1e-5, "on the audience floor")


func test_orphan_mics_are_skipped() -> void:
	# Review Focus 2.
	var b := KitBuilder.new()
	var box := b.on_floor("stage_box", 300, 0)
	var snare_stand := b.on_floor("snare_stand", 0, 0)
	var snare := b.on(snare_stand, "basket", "snare_drum")
	var gone := b.on_floor("floor_tom", 100, 0)
	var clip := b.on(gone, "hoop_1", "drum_rim_clip")
	b.on(clip, "clip", "instrument_mic", {"plug": box, "input": 1})
	_mic(b, -100, 0, snare, 2)
	var unknown := _mic(b, -200, 0, box, 3)
	var doc := b.doc("t")
	doc["items"] = doc["items"].filter(func(it: Dictionary) -> bool: return it["id"] != gone)
	KitDoc.find_item(doc, unknown)["type"] = "no_such_mic"
	assert_eq(_runs(doc), [] as Array[Dictionary])
	assert_false(PartsList.rows(doc).any(func(r: Dictionary) -> bool: return r["label"].contains("cable")))


func _cable_kit() -> Dictionary:
	var b := KitBuilder.new()
	var desk := b.on_floor("mixing_console", 2150, 0)
	var box := b.on_floor("stage_box", 150, 0, 0, {"console": desk})
	for i in 3:
		_mic(b, 0, -50 + 50 * i, box, i + 1)
	return b.doc("t")


func _cable_rows(doc: Dictionary) -> Array:
	return PartsList.rows(doc).filter(func(r: Dictionary) -> bool: return r["label"].contains("cable") or r["label"].contains("snake"))


func test_parts_list_counts_cables_by_length() -> void:
	var doc := _cable_kit()
	doc["units"] = "cm"
	assert_eq(_cable_rows(doc), [
		{"category": "Sound", "label": "XLR mic cable, 5 m", "qty": 3},
		{"category": "Sound", "label": "Digital snake (Cat5 / fibre reel), 30 m", "qty": 1},
	])
	doc["units"] = "in"
	assert_eq(_cable_rows(doc), [
		{"category": "Sound", "label": "XLR mic cable, 15 ft", "qty": 3},
		{"category": "Sound", "label": "Digital snake (Cat5 / fibre reel), 100 ft", "qty": 1},
	])


func test_cable_rows_stay_in_the_sound_group() -> void:
	var doc := _cable_kit()
	var b := KitBuilder.new()
	b.on_floor("throne", 0, 100)
	doc["items"].append_array(b.doc("t")["items"])
	var cats := PartsList.rows(doc).map(func(r: Dictionary) -> String: return r["category"])
	var seen: Array = []
	for c in cats:
		if seen.is_empty() or seen.back() != c:
			assert_false(seen.has(c), "one group per category: %s" % [cats])
			seen.append(c)


func test_a_di_box_source_counts_an_instrument_cable() -> void:
	var b := KitBuilder.new()
	var module := b.on_floor("drum_module", -100, 0)
	b.on_floor("di_box", 0, 0, 0, {"source": module})
	var doc := b.doc("t")
	doc["units"] = "cm"
	assert_eq(_cable_rows(doc), [{"category": "Sound", "label": "Instrument cable, 3 m", "qty": 1}])


## A stereo DI box takes two inputs: two instrument cables go into it and two
## XLR cables come out, though one of each is drawn.
func test_a_stereo_di_box_counts_two_of_each_cable() -> void:
	var b := KitBuilder.new()
	var box := b.on_floor("stage_box", 300, 0)
	var module := b.on_floor("drum_module", -100, 0)
	b.on_floor("di_box", 0, 0, 0, {"style": "stereo", "source": module, "plug": box, "input": 1})
	var doc := b.doc("t")
	doc["units"] = "cm"
	assert_eq(_cable_rows(doc), [
		{"category": "Sound", "label": "XLR mic cable, 5 m", "qty": 2},
		{"category": "Sound", "label": "Instrument cable, 3 m", "qty": 2},
	])


## Mic up gives the Hybrid kit a stereo DI box for its drum module and one for
## its multi-pad: the list has an XLR cable per input and two instrument cables
## per DI box.
func test_the_miked_hybrid_kit_lists_a_cable_per_input() -> void:
	var s := KitStore.new(StarterKits.build("Hybrid"))
	MicUp.run(s, KitWorld.compute(s.doc), MicUp.EVERY, false)
	var doc := s.doc
	var dis: Array = doc["items"].filter(func(it: Dictionary) -> bool: return it["type"] == "di_box")
	assert_eq(dis.map(func(it: Dictionary) -> String: return it["params"]["style"]), ["stereo", "stereo"], "setup")
	var world := KitWorld.compute(doc)
	var mics := 0
	for run in MicCables.runs(doc, world):
		if run["kind"] == "xlr" and KitDoc.find_item(doc, run["from"])["type"] != "di_box":
			mics += 1
	var xlr := 0
	var instrument := 0
	for r in _cable_rows(doc):
		if (r["label"] as String).begins_with("XLR mic cable, "):
			xlr += int(r["qty"])
		elif (r["label"] as String).begins_with("Instrument cable, "):
			instrument += int(r["qty"])
	assert_true(mics > 0, "setup: mics plugged in")
	assert_eq(xlr, mics + 4, "XLR cables: one per mic, two per stereo DI box")
	assert_eq(instrument, 4, "instrument cables: two per stereo DI box")


func test_mic_cables_are_drawn() -> void:
	var b := KitBuilder.new()
	var box := b.on_floor("stage_box", 300, 0)
	_mic(b, 0, 0, box, 1)
	_mic(b, 0, 100, box, 2)
	var s := KitStore.new(b.doc("t"))
	var v := KitView.new()
	v.bind(s)
	var cables := v.get_node("Cables").get_children()
	assert_eq(cables.filter(func(c: Node) -> bool: return c.has_meta("mic_cable")).size(), 2)
	assert_eq(v.cable_count(), 2)
	s.remove(PackedStringArray([box]))
	assert_eq(v.cable_count(), 0, "nothing to plug into: no cable")
	v.free()


func test_high_detail_cables_have_a_connector_at_each_end() -> void:
	Detail.set_level("high")
	var runs := _runs(_cable_kit())
	assert_eq(runs.size(), 4)
	for run in runs:
		var node := MicCables.build(run)
		assert_eq(Detail.count(node, "cable_plug"), 2, run["kind"])
		assert_eq(Detail.count(node, "cable_run"), 1, run["kind"])
		var box := MeshKit.aabb_of(node)
		assert_true(box.position.y > -0.001, "rounded corners stay above the floor")
		node.free()
	Detail.set_level("normal")


## A Rock kit with a clip-on mic on its first `type` drum, plugged into a stage
## box beside the kit: {"doc", "mic"}.
func _rock_with_clip_on(type: String) -> Dictionary:
	var doc := StarterKits.build("Rock 5-piece")
	var drum: Dictionary = doc["items"].filter(func(it: Dictionary) -> bool: return it["type"] == type)[0]
	var hoops := PartRegistry.get_type(type).sockets(drum["params"]).filter(func(s: Socket) -> bool: return s.kind == Socket.HOOP)
	var b := KitBuilder.new()
	var box := b.on_floor("stage_box", 200, 0)
	var mic := b.on(drum["id"], hoops[0].id, "clip_on_drum_mic", {"plug": box, "input": 1})
	doc["items"].append_array(b.doc("t")["items"])
	return {"doc": doc, "mic": mic}


func test_a_tom_mic_on_the_kick_drapes_off_the_kick() -> void:
	var kit := _rock_with_clip_on("rack_tom")
	var doc: Dictionary = kit["doc"]
	var world := KitWorld.compute(doc)
	var kick: Dictionary = doc["items"].filter(func(it: Dictionary) -> bool: return it["type"] == "kick_drum")[0]
	var into := (world["xforms"][kick["id"]] as Transform3D).affine_inverse()
	var r := Units.to_m(kick["params"]["diameter"], "in") * 0.5
	var half := Units.to_m(kick["params"]["depth"], "in") * 0.5
	var cy := r + 0.008  # the shell rests on its wood hoops
	var runs := MicCables.runs(doc, world)
	assert_eq(runs.size(), 1)
	if runs.size() != 1:
		return
	# The run, and the way down worked out with nowhere to head for.
	for pts in [runs[0]["points"], MicCables.down_path(doc, world, kit["mic"])]:
		var inside := 0
		for i in range(1, pts.size()):
			var steps := ceili(pts[i - 1].distance_to(pts[i]) / 0.01)
			for k in steps + 1:
				var q: Vector3 = into * pts[i - 1].lerp(pts[i], float(k) / maxi(steps, 1))
				if absf(q.z) < half and Vector2(q.x, q.y - cy).length() < r:
					inside += 1
		assert_eq(inside, 0, "samples inside the kick's shell")


func test_a_floor_tom_mic_drops_straight_down() -> void:
	var kit := _rock_with_clip_on("floor_tom")
	var pts := MicCables.down_path(kit["doc"], KitWorld.compute(kit["doc"]), kit["mic"], Vector2(2.0, 0.0))
	assert_true(pts.size() >= 3)
	var a := pts[pts.size() - 2]
	var b := pts[pts.size() - 1]
	assert_near(a.x, b.x, 1e-5)
	assert_near(a.z, b.z, 1e-5)
	assert_near(b.y, 0.01, 1e-5)


func test_a_snake_leaves_by_the_side_nearest_the_console() -> void:
	var b := KitBuilder.new()
	var desk := b.on_floor("mixing_console", 100, 900)
	b.on_floor("stage_box", 250, 0, 0, {"console": desk})
	var doc := b.doc("t")
	# The 8 x 6 m stage a metric kit's first visit gives, laid in decks.
	doc["environment"]["deck_set"] = "metric"
	doc["environment"]["stage"] = StageRules.defaults("stage", "metric")
	doc["environment"]["mode"] = "stage"
	StageRules.relay(doc)
	StageRules.sync(doc)
	var runs := _runs(doc)
	assert_eq(runs.size(), 1)
	if runs.size() != 1:
		return
	var pts: PackedVector3Array = runs[0]["points"]
	var edge := -1
	for i in pts.size() - 1:
		if absf(pts[i].y - 0.61) < 1e-5 and absf(pts[i + 1].y - 0.01) < 1e-5:
			edge = i
	assert_true(edge >= 0, "a step down off the deck")
	if edge >= 0:
		assert_near(pts[edge].z, 3.0, 1e-5, "by the back edge")
		assert_vec_near(pts[edge + 1], Vector3(pts[edge].x, 0.01, pts[edge].z))
	for p in pts:
		assert_true(p.z >= -1e-5, "never back toward the front: %s" % p)


func test_the_kick_drape_drops_close_to_the_shell() -> void:
	var kit := _rock_with_clip_on("rack_tom")
	var doc: Dictionary = kit["doc"]
	var world := KitWorld.compute(doc)
	var kick: Dictionary = doc["items"].filter(func(it: Dictionary) -> bool: return it["type"] == "kick_drum")[0]
	var into := (world["xforms"][kick["id"]] as Transform3D).affine_inverse()
	var r := Units.to_m(kick["params"]["diameter"], "in") * 0.5
	var half := Units.to_m(kick["params"]["depth"], "in") * 0.5
	var runs := MicCables.runs(doc, world)
	assert_eq(runs.size(), 1)
	if runs.size() != 1:
		return
	# The drop is the first fall below the level run over the kick's top.
	var pts: PackedVector3Array = runs[0]["points"]
	var drop := -1
	for i in range(1, pts.size() - 1):
		if drop < 0 and absf(pts[i].y - pts[i - 1].y) < 1e-5 and pts[i + 1].y < pts[i].y - 0.1:
			drop = i
	assert_true(drop > 0, "a level run, then a drop")
	if drop < 0:
		return
	# How far outside the shell, seen from above, the cable falls.
	var q: Vector3 = into * pts[drop]
	var out := Vector2(maxf(absf(q.x) - r, 0.0), maxf(absf(q.z) - half, 0.0)).length()
	assert_true(out <= 0.08, "drops %.3f m out from the shell" % out)


## How many points, every 1 cm along `pts`, are at least 1 cm inside the shapes
## of drum `drum`.
func _samples_inside(doc: Dictionary, world: Dictionary, drum: Dictionary, pts: PackedVector3Array) -> int:
	var into := (world["xforms"][drum["id"]] as Transform3D).affine_inverse()
	var cores := ModelShapes.of(PartRegistry.get_type(drum["type"]), drum["params"]).map(
		func(s: Dictionary) -> Dictionary: return Overlap.shrunk(s, 0.01))
	var inside := 0
	for i in range(1, pts.size()):
		var steps := maxi(ceili(pts[i - 1].distance_to(pts[i]) / 0.01), 1)
		for k in steps + 1:
			var q: Vector3 = into * pts[i - 1].lerp(pts[i], float(k) / steps)
			if cores.any(func(s: Dictionary) -> bool: return Overlap.contains(s, q)):
				inside += 1
	return inside


func _first_of(doc: Dictionary, type: String) -> Dictionary:
	return doc["items"].filter(func(it: Dictionary) -> bool: return it["type"] == type)[0]


## Checks the one run of `doc` against its snare: under it, never through it.
func _assert_clear_of_the_snare(doc: Dictionary, what: String) -> void:
	var world := KitWorld.compute(doc)
	var runs := MicCables.runs(doc, world)
	assert_eq(runs.size(), 1, what)
	if runs.size() == 1:
		assert_eq(_samples_inside(doc, world, _first_of(doc, "snare_drum"), runs[0]["points"]), 0,
			"%s: samples inside the snare" % what)


func test_a_snare_mic_cable_goes_down_the_outside_of_the_snare() -> void:
	_assert_clear_of_the_snare(_rock_with_clip_on("snare_drum")["doc"], "clip-on")


func test_a_rim_clip_snare_cable_goes_down_the_outside_of_the_snare() -> void:
	var doc := StarterKits.build("Rock 5-piece")
	var b := KitBuilder.new()
	var box := b.on_floor("stage_box", 200, 0)
	var clip := b.on(_first_of(doc, "snare_drum")["id"], "hoop", "drum_rim_clip", {}, 0.3, 0.0)
	b.on(clip, "clip", "instrument_mic", {"plug": box, "input": 1})
	doc["items"].append_array(b.doc("t")["items"])
	_assert_clear_of_the_snare(doc, "rim clip")


func test_cables_clear_a_steeply_tilted_snare_from_anywhere_on_its_hoop() -> void:
	for along in [0.0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875]:
		var kit := _rock_with_clip_on("snare_drum")
		var doc: Dictionary = kit["doc"]
		_first_of(doc, "snare_stand")["params"]["tilt"] = 30.0
		KitDoc.find_item(doc, kit["mic"])["placement"]["along"] = along
		_assert_clear_of_the_snare(doc, "along %s" % along)


func test_drum_mic_cables_rebuild_quickly() -> void:
	var doc := StarterKits.build("Rock 5-piece")
	var b := KitBuilder.new()
	var box := b.on_floor("stage_box", 200, 0)
	var input := 1
	for it in doc["items"]:
		if it["type"] in ["snare_drum", "rack_tom", "floor_tom"]:
			var hoop: Socket = PartRegistry.get_type(it["type"]).sockets(it["params"]).filter(
				func(s: Socket) -> bool: return s.kind == Socket.HOOP)[0]
			b.on(it["id"], hoop.id, "clip_on_drum_mic", {"plug": box, "input": input})
			input += 1
	doc["items"].append_array(b.doc("t")["items"])
	var world := KitWorld.compute(doc)
	assert_eq(MicCables.runs(doc, world).size(), 4)  # also warms the model shapes
	var work := func() -> void: MicCables.runs(doc, world)
	var best := INF
	for i in 3:
		best = minf(best, KitStats.timed(work))
	assert_true(best < 10.0, "%.2f ms at the reference speed (budget 10, best of 3)" % best)


# --- redrawing the cables as the kit changes ----------------------------------

## A starter kit miked up with Every drum, on a stage when `stage`, in a view:
## {"store", "view", "placed"}.
func _miked(kit: String, stage: bool = false) -> Dictionary:
	var s := KitStore.new(StarterKits.build(kit))
	if stage:
		s.set_setting("environment.mode", "stage")
	var r := MicUp.run(s, KitWorld.compute(s.doc), MicUp.EVERY, false)
	var v := KitView.new()
	v.bind(s)
	return {"store": s, "view": v, "placed": int(r["placed"])}


func _mic_cable_nodes(v: KitView) -> Array[Node]:
	return v.get_node("Cables").get_children().filter(func(c: Node) -> bool: return c.has_meta("mic_cable"))


## What view `v` draws for its mic cables, to compare with another view: each
## one's kind, box and plugs, sorted.
func _drawn(v: KitView) -> Array:
	var out := []
	for n in _mic_cable_nodes(v):
		var box := MeshKit.aabb_of(n as Node3D)
		out.append([n.get_meta("mic_cable"), box.position.snapped(Vector3.ONE * 1e-4), box.end.snapped(Vector3.ONE * 1e-4),
			Detail.count(n, "cable_plug")])
	out.sort()
	return out


## Checks that view `v` draws the same mic cables as a view made now.
func _assert_drawn_as_new(v: KitView, s: KitStore, what: String) -> void:
	var fresh := KitView.new()
	fresh.bind(s)
	assert_eq(_drawn(v), _drawn(fresh), what)
	assert_eq(v.cable_count(), fresh.cable_count(), "%s: cables" % what)
	fresh.free()


## One step of a floor drag on a miked Metal kit: the store's edit and the 3D
## view's redraw, as Interaction does it. It took about 25 ms while every cable
## was worked out and built again at each step (6 ms without the mics); a phone
## is several times slower. Times are at the reference speed, best of up to 7,
## as in test_room_analysis.gd.
func test_a_drag_step_on_a_miked_metal_kit_is_fast() -> void:
	var kit := _miked("Metal double-kick")
	var s: KitStore = kit["store"]
	var v: KitView = kit["view"]
	assert_true(int(kit["placed"]) >= 18, "setup: %d mics" % kit["placed"])
	var ids := PackedStringArray([_first_of(s.doc, "snare_stand")["id"]])
	var moves := [0]
	s.changed.connect(func(_reason: String) -> void: moves[0] += 1)
	# Back and forth by 5 mm: every step moves the snare and its mics.
	var drag := {"want": Vector2.ZERO, "got": Vector2.ZERO, "way": 1.0}
	var step := func() -> void:
		drag["want"] += Vector2(0.005 * drag["way"], 0.0)
		drag["way"] = -drag["way"]
		drag["got"] = Interaction.drag_step(s, ids, drag["want"], drag["got"])
	step.call()
	var best := INF
	var runs := 0
	while runs < 3 or (best > 18.0 and runs < 7):
		best = minf(best, KitStats.timed(step))
		runs += 1
	assert_eq(moves[0], runs + 1, "setup: every step moved the snare stand")
	assert_true(best <= 18.0, "%.1f ms at the reference speed (budget 18, best of %d)" % [best, runs])
	v.free()


## A drag redraws the cables of what moved and keeps the others as they were
## (the same cables, where they were: a moved one may be the same cable laid
## along its new way, Cables.restretch); what it draws is what a new view of
## the kit draws.
func test_a_drag_redraws_only_the_cables_that_moved() -> void:
	var kit := _miked("Rock 5-piece")
	var s: KitStore = kit["store"]
	var v: KitView = kit["view"]
	var runs_before := MicCables.runs(s.doc, v.latest_world())
	var before := _mic_cable_nodes(v)
	assert_eq(before.size(), runs_before.size(), "setup: one node per run")
	var boxes := {}
	for n in before:
		boxes[n] = MeshKit.aabb_of(n as Node3D)
	s.move_floor(PackedStringArray([_first_of(s.doc, "snare_stand")["id"]]), 0.05, 0.0)
	var runs_after := MicCables.runs(s.doc, v.latest_world())
	var moved := 0
	for i in runs_after.size():
		if runs_after[i]["points"] != runs_before[i]["points"]:
			moved += 1
	assert_true(moved > 0 and moved < runs_after.size(), "setup: %d of %d runs moved" % [moved, runs_after.size()])
	var after := _mic_cable_nodes(v)
	var kept := after.filter(func(n: Node) -> bool: return boxes.has(n) and MeshKit.aabb_of(n as Node3D) == boxes[n])
	assert_eq(kept.size(), runs_after.size() - moved, "cables kept as they were")
	_assert_drawn_as_new(v, s, "after the drag")
	v.free()


## What runs `known` lets MicCables give for `doc`: each run's ends and points.
func _ways(doc: Dictionary, known: Array[Dictionary] = []) -> Array:
	var by_key := {}
	for run in known:
		by_key[run["key"]] = run
	return MicCables.runs(doc, KitWorld.compute(doc), by_key).map(func(run: Dictionary) -> Array:
		return [run["kind"], run["from"], run["to"], run["points"]])


## Runs kept from an earlier kit are only those that would run the same way:
## Deck by deck, with a deck far off moved, one the cables cross raised, the
## stage box moved (its cables keep their ways down) and the deck under it
## taken away, the runs worked out from the earlier ones are those worked out
## afresh, and so twice over from the same earlier runs.
func test_kept_runs_are_the_runs_worked_out_afresh() -> void:
	var s := KitStore.new(StarterKits.build("Rock 5-piece"))
	s.set_setting("environment.deck_set", "metric")
	s.set_setting("environment.mode", "stage")
	s.set_setting("environment.riser.enabled", true)
	MicUp.run(s, KitWorld.compute(s.doc), MicUp.EVERY, false)
	s.set_setting("environment.stage.build", "decks")
	var first := MicCables.runs(s.doc, KitWorld.compute(s.doc))
	var xlr := first.filter(func(run: Dictionary) -> bool: return run["kind"] == "xlr")
	assert_true(xlr.size() >= 4, "setup: %d mic cables" % xlr.size())
	var box: Dictionary = _first_of(s.doc, "stage_box")
	var at := Vector2(box["placement"]["x"], box["placement"]["z"])
	# The decks: the one farthest from the stage box, and one a mic cable
	# crosses with no piece standing on it.
	var stood := {}
	for it: Dictionary in s.doc["items"]:
		if it["placement"]["kind"] == "floor" and it["type"] != "stage_deck":
			stood[Vector2(it["placement"]["x"], it["placement"]["z"])] = true
	var far := {}
	var crossed := {}
	for it: Dictionary in s.doc["items"]:
		if it["type"] != "stage_deck" or it.get("built", "") == "riser":
			continue
		var r := StageDecks.footprint_of(it)
		if far.is_empty() or r.get_center().distance_to(at) > StageDecks.footprint_of(far).get_center().distance_to(at):
			far = it
		if crossed.is_empty() and not stood.keys().any(func(p: Vector2) -> bool: return r.grow(0.05).has_point(p)):
			for run: Dictionary in xlr:
				var pts: PackedVector3Array = run["points"]
				var a := Vector2(pts[0].x, pts[0].z)
				var b := Vector2(pts[-1].x, pts[-1].z)
				if r.grow(-0.05).intersects(Rect2(a, Vector2.ZERO).expand(b)) and Geometry2D.segment_intersects_segment(a, b, r.position, r.end) != null:
					crossed = it
					break
	assert_false(far.is_empty(), "setup: a deck far off")
	assert_false(crossed.is_empty(), "setup: a deck a mic cable crosses")
	var edits := [
		["a deck far off moved", func() -> void: s.move_floor(PackedStringArray([far["id"]]), 0.0, 0.005)],
		["a deck the cables cross raised", func() -> void:
			s.update_params(crossed["id"], {"height": float(crossed["params"]["height"]) + 0.2})],
		["the stage box moved", func() -> void: s.move_floor(PackedStringArray([box["id"]]), 0.3, 0.0)],
		["the stage box moved again", func() -> void: s.move_floor(PackedStringArray([box["id"]]), 0.0, 0.3)],
	]
	var known := first
	for e: Array in edits:
		var before: Dictionary = s.doc
		(e[1] as Callable).call()
		assert_false(is_same(s.doc, before), "setup: %s" % e[0])
		var fresh := _ways(s.doc)
		assert_eq(_ways(s.doc, known), fresh, e[0])
		assert_eq(_ways(s.doc, known), fresh, "%s, from the same runs again" % e[0])
		known = MicCables.runs(s.doc, KitWorld.compute(s.doc), _by_key(known))
	var under := StageSurface.top_at(s.doc["environment"], float(box["placement"]["x"]) + 0.3, float(box["placement"]["z"]) + 0.3)
	assert_false(under.is_empty(), "setup: a deck under the stage box")
	s.remove(PackedStringArray([under["id"]]))
	assert_eq(_ways(s.doc, known), _ways(s.doc), "the deck under the stage box taken away")


func _by_key(runs: Array[Dictionary]) -> Dictionary:
	var out := {}
	for run in runs:
		out[run["key"]] = run
	return out


## Whatever a cable depends on, the view redraws it: the stand under a mic, the
## stage box it runs to, the console its snake runs to, the stage it lies on,
## the detail level, its plug.
func test_kept_cables_follow_every_change() -> void:
	var kit := _miked("Rock 5-piece", true)
	var s: KitStore = kit["store"]
	var v: KitView = kit["view"]
	var box: String = _first_of(s.doc, "stage_box")["id"]
	var stand := ""
	for it in s.doc["items"]:
		if it["type"] in ["boom_mic_stand", "short_boom_mic_stand"]:
			stand = it["id"]
			break
	assert_true(stand != "", "setup: a mic stand")
	s.update_params(stand, {"height": float(KitDoc.find_item(s.doc, stand)["params"]["height"]) + 10.0})
	_assert_drawn_as_new(v, s, "a taller stand")
	assert_eq(s.move_floor(PackedStringArray([box]), 0.0, 0.2), Vector2(0.0, 0.2), "setup: the stage box moves")
	_assert_drawn_as_new(v, s, "the stage box moved")
	var desk: String = _first_of(s.doc, "mixing_console")["id"]
	assert_eq(s.move_floor(PackedStringArray([desk]), 0.5, 0.0), Vector2(0.5, 0.0), "setup: the console moves")
	_assert_drawn_as_new(v, s, "the console moved")
	# Only the stage's front edge moves, where the snake goes down it.
	s.set_setting("environment.stage.depth", float(s.doc["environment"]["stage"]["depth"]) + 0.5)
	_assert_drawn_as_new(v, s, "a deeper stage")
	s.set_setting("environment.riser.enabled", true)
	_assert_drawn_as_new(v, s, "on a riser")
	Detail.set_level("high")
	v.rebuild_all()
	_assert_drawn_as_new(v, s, "High detail")
	Detail.set_level("normal")
	v.rebuild_all()
	_assert_drawn_as_new(v, s, "Normal detail")
	var mic := ""
	for it in s.doc["items"]:
		if it["params"].get("plug", "") == box:
			mic = it["id"]
			break
	s.update_params(mic, {"plug": ""})
	_assert_drawn_as_new(v, s, "a mic unplugged")
	s.undo()
	_assert_drawn_as_new(v, s, "undo")
	s.remove(PackedStringArray([box]))
	_assert_drawn_as_new(v, s, "the stage box removed")
	assert_eq(_mic_cable_nodes(v).size(), 0, "nothing to plug into: no mic cable")
	v.free()
