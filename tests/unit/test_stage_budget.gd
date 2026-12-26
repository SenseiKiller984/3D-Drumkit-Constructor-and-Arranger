extends TestCase
## The stage, measured, on the largest stage the sliders build: metric
## 20 × 15 m outdoors, with the stairs, the riser, the PA wings and the roof
## canopy, and the Metal kit miked up with Every drum on it. Times are at the
## reference speed (KitStats.timed), the best of up to 7 (at least 3), as
## test_mic_cables' drag-step budget measures them, except the switch,
## measured as test_detail_budget measures it. The numbers are the plan's:
## - StageRules.sync: 3 ms;
## - one stage-slider step: 150 ms;
## - a drag step: 18 ms;
## - Floor ↔ Outdoor in High with a big rig: 3000 ms;
## - every stage piece's model in at most 4 mesh surfaces (for phones).

const SYNC_MS := 3.0
const SLIDER_MS := 150.0
const DRAG_MS := 18.0
const SWITCH_MS := 3000.0
const SURFACES := 4


## The largest stage in `mode` ("outdoor" or "stage"): metric 20 × 15 m
## with its stairs, the riser, the PA wings and, outdoors, the roof canopy,
## and the Metal kit miked up with Every drum; built `build` ("auto" or
## "decks").
func _largest(mode := "outdoor", build := "auto") -> KitStore:
	var s := KitStore.new(StarterKits.build("Metal double-kick"))
	s.set_setting("environment.deck_set", "metric")
	s.set_setting("environment.mode", mode)
	s.set_setting("environment.stage.width", 20.0)
	s.set_setting("environment.stage.depth", 15.0)
	s.set_setting("environment.stage.wings", true)
	s.set_setting("environment.riser.enabled", true)
	if mode == "outdoor":
		s.set_setting("environment.stage.canopy", true)
	var placed := int(MicUp.run(s, KitWorld.compute(s.doc), MicUp.EVERY, false)["placed"])
	assert_true(placed >= 18, "setup: %d mics" % placed)
	if build == "decks":
		s.set_setting("environment.stage.build", "decks")
	assert_true(_of(s, "stage_deck").size() >= 150, "setup: %d decks" % _of(s, "stage_deck").size())
	return s


func _of(s: KitStore, type_id: String) -> Array:
	return s.doc["items"].filter(func(it: Dictionary) -> bool: return it["type"] == type_id)


## How long `step` takes, in ms at the reference speed: once to warm up,
## then the best of up to 7 (at least 3) while over `budget`. [best, runs].
func _best(step: Callable, budget: float) -> Array:
	step.call()
	var best := INF
	var runs := 0
	while runs < 3 or (best > budget and runs < 7):
		best = minf(best, KitStats.timed(step))
		runs += 1
	return [best, runs]


## What the app draws for the kit's surroundings after a change, as main
## does: after a setting (or undo, or a load) the whole of it
## (_apply_environment: the stage's skirt, front edge, pad, lights and the
## room); after a change to the pieces the skirt, front edge and pad
## follow the surface, and the room follows the hall.
class Views:
	var stage := StageView.new()
	var room := RoomView.new()

	func apply(env: Dictionary) -> void:
		stage.apply(env)
		stage.set_walls(RoomGeometry.enabled(env), env["mode"])
		room.apply(env)

	func follow(env: Dictionary) -> void:
		stage.follow_surface(env)
		room.follow(env)

	func dispose() -> void:
		stage.free()
		room.free()


## A store's view of the kit and its surroundings, kept in step as main
## keeps them: {"kit": KitView, "views": Views}.
func _shown(s: KitStore) -> Dictionary:
	var v := KitView.new()
	v.bind(s)
	var views := Views.new()
	views.apply(s.doc["environment"])
	var follow := func(reason: String) -> void:
		if reason in ["settings", "load", "undo", "redo"]:
			views.apply(s.doc["environment"])
		else:
			views.follow(s.doc["environment"])
	s.changed.connect(follow)
	return {"store": s, "kit": v, "views": views, "follow": follow}


func _free(shown: Dictionary) -> void:
	(shown["store"] as KitStore).changed.disconnect(shown["follow"])
	(shown["kit"] as KitView).free()
	(shown["views"] as Views).dispose()


## A step of a drag of the floor pieces `ids`, back and forth by 5 mm along
## `way`, as Interaction does it (drag_step). Time it in a gesture, as a
## drag is one (Interaction takes hold of the store when it starts).
func _drag(s: KitStore, ids: PackedStringArray, way: Vector2) -> Callable:
	var drag := {"want": Vector2.ZERO, "got": Vector2.ZERO, "sign": 1.0}
	return func() -> void:
		drag["want"] += way * 0.005 * drag["sign"]
		drag["sign"] = -drag["sign"]
		drag["got"] = Interaction.drag_step(s, ids, drag["want"], drag["got"])


## Times a drag `step` and checks that each moved the kit (`what`).
func _assert_fast_drag(s: KitStore, step: Callable, what: String) -> void:
	var moves := [0]
	var count := func(_reason: String) -> void: moves[0] += 1
	s.changed.connect(count)
	var got := _best(step, DRAG_MS)
	s.changed.disconnect(count)
	assert_eq(moves[0], int(got[1]) + 1, "setup: every step of %s moved it" % what)
	assert_true(float(got[0]) <= DRAG_MS, "%s: %.1f ms at the reference speed (budget %d, best of %d)" % [what, got[0], DRAG_MS, got[1]])


func test_sync_on_the_largest_stage() -> void:
	var s := _largest()
	var doc: Dictionary = s.doc
	assert_eq(_of(s, "roof_canopy").size(), 1, "setup: the canopy")
	assert_eq(_of(s, "pa_wing").size(), 2, "setup: the wings")
	var got := _best(func() -> void: StageRules.sync(doc), SYNC_MS)
	assert_true(float(got[0]) <= SYNC_MS, "%.2f ms at the reference speed (budget %d, best of %d)" % [got[0], SYNC_MS, got[1]])
	assert_eq(doc["environment"]["surface"], StageSurface.tops(doc), "and it still matches")


## A stage slider moved one step on the largest stage: the store lays the
## stage out again and the 3D view follows (KitView, and the surroundings as
## main draws them). One grid step of the width moves the decks; one step
## of the height (1 cm) rebuilds every deck. Outdoors and on the Stage,
## where the skirt hangs.
func test_a_slider_step_follows_the_slider() -> void:
	for mode in ["outdoor", "stage"]:
		var s := _largest(mode)
		var shown := _shown(s)
		var width := {"at": 20.0}
		var narrower := func() -> void:
			width["at"] = 39.0 - float(width["at"])
			s.set_setting("environment.stage.width", width["at"])
		var height := {"at": 0.6}
		var higher := func() -> void:
			height["at"] = 1.21 - float(height["at"])
			s.set_setting("environment.stage.height", height["at"])
		for c: Array in [["width", narrower], ["height", higher]]:
			var before: Dictionary = s.doc
			var got := _best(c[1], SLIDER_MS)
			assert_false(is_same(s.doc, before), "setup: the %s step changed the stage" % c[0])
			assert_true(float(got[0]) <= SLIDER_MS, "%s, a %s step: %.1f ms at the reference speed (budget %d, best of %d)" % [mode, c[0], got[0], SLIDER_MS, got[1]])
		_free(shown)


## A drum dragged on the largest stage: the store's edit and the redraw,
## as test_mic_cables' drag-step budget measures it, in a gesture as a drag
## is and as test_deck_by_deck's stairs drag is measured.
func test_a_drum_drag_on_the_largest_stage() -> void:
	var s := _largest()
	var shown := _shown(s)
	var snare: String = _of(s, "snare_stand")[0]["id"]
	s.begin_gesture()
	_assert_fast_drag(s, _drag(s, PackedStringArray([snare]), Vector2.RIGHT), "the snare stand")
	s.end_gesture()
	_free(shown)


## The stage box and a mic's stand dragged on the largest stage, miked up:
## every mic cable runs to the stage box, and the snake from it to the
## console out front.
func test_dragging_the_stage_box_and_a_mic_on_the_largest_stage() -> void:
	var s := _largest()
	var shown := _shown(s)
	var box: String = _of(s, "stage_box")[0]["id"]
	var stand: String = _of(s, "boom_mic_stand")[0]["id"]
	s.begin_gesture()
	_assert_fast_drag(s, _drag(s, PackedStringArray([box]), Vector2.UP), "the stage box")
	s.end_gesture()
	s.begin_gesture()
	_assert_fast_drag(s, _drag(s, PackedStringArray([stand]), Vector2.RIGHT), "a boom mic stand")
	s.end_gesture()
	_free(shown)


## A deck of the user's own dragged on the largest stage laid Deck by deck,
## with the riser on (it stands on the decks, so every move lays it out
## again), on the Stage, where the skirt hangs round the decks and follows
## each move. Its back-right corner deck, pulled 3 m out to the right and
## dragged along the stage's side, snapped (one deck's drag,
## Interaction.snap_step) and not (drag_step); and pressed against the
## deck it came from, where drag_step finds it can go no further.
func test_a_deck_drag_by_hand_with_the_riser_on() -> void:
	var s := _largest("stage", "decks")
	var shown := _shown(s)
	var corner := {}
	for it: Dictionary in _of(s, "stage_deck"):
		if it.get("built", "") == "riser":
			continue
		var p: Dictionary = it["placement"]
		if corner.is_empty() or float(p["x"]) + float(p["z"]) > float(corner["placement"]["x"]) + float(corner["placement"]["z"]):
			corner = it
	var id: String = corner["id"]
	var ids := PackedStringArray([id])
	assert_near(s.move_floor(ids, 3.0, 0.0).x, 3.0, 1e-9, "setup: the corner deck 3 m out")
	s.begin_gesture()
	var start: Dictionary = KitDoc.find_item(s.doc, id)["placement"].duplicate()
	var snap := {"want": Vector2.ZERO, "sign": 1.0, "refused": ""}
	var snapped := func() -> void:
		snap["want"] += Vector2(0.0, 0.005 * snap["sign"])
		snap["sign"] = -snap["sign"]
		var why := Interaction.snap_step(s, id, start, snap["want"], 0.0)
		if why != "":
			snap["refused"] = why
	_assert_fast_drag(s, snapped, "a deck snapped")
	assert_eq(snap["refused"], "", "setup: no step refused")
	_assert_fast_drag(s, _drag(s, ids, Vector2.UP), "a deck")
	s.end_gesture()
	# Back where it was, then on into its neighbour as far as it goes (the
	# 1 cm two decks may overlap) and on till it stops, and pressed on.
	assert_near(s.move_floor(ids, -3.0, 0.0).x, -3.0, 1e-9, "setup: back in its place")
	assert_true(s.move_floor(ids, -1.0, 0.0).x > -0.02, "setup: against its neighbour")
	var stops := 0
	while stops < 20 and s.move_floor(ids, -0.005, 0.0) != Vector2.ZERO:
		stops += 1
	assert_true(stops < 20, "setup: it stops")
	s.begin_gesture()
	var press := {"want": Vector2.ZERO, "got": Vector2.ZERO}
	var pressed := func() -> void:
		press["want"] += Vector2(-0.005, 0.0)
		press["got"] = Interaction.drag_step(s, ids, press["want"], press["got"])
	var got := _best(pressed, DRAG_MS)
	assert_eq(press["got"], Vector2.ZERO, "setup: it goes no further")
	assert_true(float(got[0]) <= DRAG_MS, "a deck pressed against the stage: %.1f ms at the reference speed (budget %d, best of %d)" % [got[0], DRAG_MS, got[1]])
	s.end_gesture()
	_free(shown)


## A stage slider held past where it stops (12 m asked in a 12 m hall
## whose stage needs room for its stairs: 10 m of decks): the store puts
## the value straight back on every move of the pointer, and each must cost
## no more than a slider step.
func test_a_slider_held_past_its_snap() -> void:
	var s := KitStore.new(StarterKits.build("Metal double-kick"))
	s.set_setting("environment.deck_set", "metric")
	s.set_setting("environment.mode", "stage")
	s.set_setting("environment.room.enabled", true)
	s.set_setting("environment.riser.enabled", true)
	s.set_setting("environment.stage.depth", 15.0)
	var placed := int(MicUp.run(s, KitWorld.compute(s.doc), MicUp.EVERY, false)["placed"])
	assert_true(placed >= 18, "setup: %d mics" % placed)
	s.set_setting("environment.stage.width", 12.0)
	var stage: Dictionary = s.doc["environment"]["stage"]
	assert_eq(s.doc["environment"]["room"]["width"], 12.0, "setup: a 12 m hall")
	assert_eq(stage["width"], 10.0, "setup: 10 m of decks")
	var shown := _shown(s)
	var heard := [""]
	s.changed.connect(func(reason: String) -> void: heard[0] = reason)
	var asked := {"at": 12.0}
	var past := func() -> void:
		asked["at"] = 23.0 - float(asked["at"])
		s.set_setting("environment.stage.width", asked["at"])
	var doc: Dictionary = s.doc
	var got := _best(past, SLIDER_MS)
	assert_true(is_same(s.doc, doc), "setup: put straight back each time")
	assert_true(float(got[0]) <= SLIDER_MS, "%.1f ms at the reference speed (budget %d, best of %d)" % [got[0], SLIDER_MS, got[1]])
	_free(shown)


## Switching Floor ↔ Outdoor in High detail with the largest stage, the
## canopy, the wings, 12 box truss under it, 6 hoists on them and the miked
## Metal kit: every piece the switch brings or takes away is built or freed,
## and the surroundings drawn again, in 3 s or less each way.
func test_switching_with_a_big_rig() -> void:
	var s := _largest()
	for row: float in [-5.0, 5.0]:
		for i in 6:
			var truss := s.add_item("box_truss", KitDoc.floor_placement(-5.0 + 2.0 * i, row), {"trim": 5.0})
			assert_true(truss != "", "setup: a truss at (%d, %d)" % [-5 + 2 * i, row])
			if row < 0.0 and truss != "":
				assert_true(s.add_item("chain_hoist", KitDoc.mount_placement(truss, "top_pick", 0.5)) != "", "setup: a hoist on it")
	assert_eq(_of(s, "box_truss").size(), 12, "setup: 12 box truss")
	assert_eq(_of(s, "chain_hoist").size(), 6, "setup: 6 hoists")
	Detail.set_level("high")
	var shown := _shown(s)
	var best := {"floor": INF, "outdoor": INF}
	for run in 3:
		for mode: String in ["floor", "outdoor"]:
			var t0 := Time.get_ticks_usec()
			s.set_setting("environment.mode", mode)
			best[mode] = minf(best[mode], (Time.get_ticks_usec() - t0) / 1000.0)
			assert_eq(s.doc["environment"]["mode"], mode, "setup: on %s" % mode)
	assert_eq(_of(s, "chain_hoist").size(), 6, "setup: the rig is back")
	for mode: String in best:
		assert_true(best[mode] <= SWITCH_MS, "switching to %s took %.0f ms (budget %d)" % [mode, best[mode], SWITCH_MS])
	_free(shown)


## Every stage piece, built as KitView builds it, draws in at most 4 mesh
## surfaces in Normal and in High: at its defaults, its smallest and its
## largest settings. A hoist hangs on a truss and a scrim from one.
func test_stage_pieces_draw_in_few_surfaces() -> void:
	for level in [Detail.NORMAL, Detail.HIGH]:
		Detail.set_level(level)
		for t in PartRegistry.all():
			if t.category != "stage":
				continue
			for set: Array in KitStats.param_sets(t):
				var doc := KitDoc.new_doc()
				var truss := {"id": "truss", "type": "box_truss", "params": PartRegistry.get_type("box_truss").defaults(),
					"placement": KitDoc.floor_placement(0.0, 0.0), "locked": false}
				var it := {"id": "piece", "type": t.id, "params": set[1], "placement": KitDoc.floor_placement(0.0, 0.0), "locked": false}
				if t.id == "chain_hoist":
					it["placement"] = KitDoc.mount_placement("truss", "top_pick", 0.5)
				elif t.id == "scrim_wall":
					it["placement"] = KitDoc.mount_placement("truss", "hang", 0.5)
				doc["items"] = [truss, it] if it["placement"]["kind"] == "mount" else [it]
				var s := KitStore.new(doc)
				var v := KitView.new()
				v.bind(s)
				var model: Node3D = v.node_for("piece").get_node("Mesh")
				var n := KitStats.surface_count([model])
				assert_true(n <= SURFACES, "%s (%s) in %s: %d mesh surfaces (budget %d)" % [t.id, set[0], level, n, SURFACES])
				v.free()
