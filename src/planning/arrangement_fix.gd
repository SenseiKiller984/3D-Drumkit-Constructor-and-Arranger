class_name ArrangementFix
## Works out a tip's one-press fix as a list of KitStore changes (the format
## of KitStore.with_changes): the smallest change to the piece's holder
## settings (or a floor tom's own legs), a slide of the floor item that
## carries it, or for a swap the two pieces trading places, that brings the
## piece where its importance asks.
## A fix keeps every piece on its side of the line, leaves no piece it moves
## worse off (no more effort, no new problem big enough for a tip) and passes
## the store's checks, so it never collides or leaves the room. Nor does it put
## a mic or its holder where the sticks come down or a cymbal swings
## (MicChecks), nor, on a stage, a piece half off its deck or on two levels
## (StageChecks.levels). Locked pieces, and pieces on or carrying locked ones, get no
## fix. The search is the plan's (Task 4), within the spec's rules under
## Fixes. Each setting or slide is a lever: when its nearest step is refused,
## it goes on to the nearest step further out that is past whatever that step
## went through.

## Holder settings a too_far fix may turn.
const REACH_KEYS := ["height", "boom_length", "boom_angle", "boom_direction", "length", "angle", "reach", "out_angle"]
## The piece's own setting a height fix turns when nothing it is mounted on
## has a height: a floor tom's legs.
const OWN_HEIGHT := "batter_height"
const MAX_SLIDE_M := 0.60
## Steps a setting may take each way. A step is the setting's own step, or
## its range over MAX_STEPS when that is bigger, so the whole range can be
## reached.
const MAX_STEPS := 40
## Candidates that may be checked (by the store, or for a lever's step
## going through something new: _learn_from), the slow step, in one find().
const MAX_CHECKS := 6
const SLIDE_STEP_M := 0.01
## Steps are tried this many at a time, then one at a time back from the
## first that gets there, so the first step that does is found with a
## quarter of the tries.
const COARSE := 4
## A fix brings the piece this far inside its zone or band, so a rounded tip
## can't come straight back.
const MARGIN_M := 0.01
const MARGIN_DEG := 1.0
## What a candidate costs for each setting it changes, in cm of the piece's
## centre moved; a slide counts as SLIDE_SETTINGS settings.
const SETTING_COST := 5.0
const SLIDE_SETTINGS := 2.0
## Round-off allowed when comparing a piece before and after.
const EPS := 1e-6


## The changes that fix `tip` (from Arrangement.tips or ArrangementRoom.tip
## on the store's kit, `world` and `measured`), or [] when no clean fix
## exists. The room tip's changes are its fix when the store passes them and
## they add no mic or level warning (_adds_warning).
static func find(store: KitStore, world: Dictionary, measured: Dictionary, tip: Dictionary) -> Array:
	if tip.get("kind", "") == "room":
		var changes: Array = tip.get("changes", [])
		if changes.is_empty() or store.check_changes(changes) != "" or _adds_warning(store.doc, world, changes, {}):
			return []
		return changes
	var ids: PackedStringArray = tip.get("ids", PackedStringArray())
	if tip.get("locked", false) or measured.is_empty() or ids.is_empty():
		return []
	var ctx := _context(store.doc, world, measured)
	for id in ids:
		if not ctx["entries"].has(id) or _any_locked(ctx, _chain(ctx, id)):
			return []
	var pid: String = ids[0]
	var cands: Array[Dictionary] = []
	var checks := 0
	match tip["kind"]:
		"too_far":
			cands = _too_far(ctx, pid)
		"in_front":
			_add(cands, _slide(ctx, pid, _chain(ctx, pid)[-1], _metric("in_front", ctx["body"]), true))
		"height":
			var h := _nearest_with(ctx, _chain(ctx, pid).slice(1), "height")
			var key := "height"
			if h == "" and _nearest_with(ctx, [pid], OWN_HEIGHT) != "":
				h = pid
				key = OWN_HEIGHT
			if h != "":
				_add(cands, _step(ctx, pid, h, key, _metric("height", ctx["body"])))
		"angle":
			var h := _nearest_with(ctx, _chain(ctx, pid), "tilt")
			if h != "":
				for key in ["tilt", "tilt_direction"]:
					_add(cands, _step(ctx, pid, h, key, _metric("angle", ctx["body"])))
		"swap":
			if ids.size() == 2:
				var swap := _swap(ctx, pid, ids[1])
				if swap.is_empty():
					return []
				# The holders' heights are only tried when the plain swap fails.
				var plain: Dictionary = swap["plain"]
				if not plain.is_empty():
					if store.check_changes(plain["changes"]) == "" and not _adds_warning(store.doc, world, plain["changes"], ctx):
						return plain["changes"]
					checks += 1
				cands = _refits(ctx, swap)
	# The cheapest candidate goes to the store's check. When it is refused,
	# its lever, if any, goes on further out and offers its next.
	for i in cands.size():
		cands[i]["order"] = i
	var order := cands.size()
	while checks < MAX_CHECKS and not cands.is_empty():
		var best := 0
		for i in range(1, cands.size()):
			var a: Dictionary = cands[i]
			var b: Dictionary = cands[best]
			if a["cost"] < b["cost"] or (a["cost"] == b["cost"] and a["order"] < b["order"]):
				best = i
		var c: Dictionary = cands[best]
		cands.remove_at(best)
		# A lever's step that goes through something new is refused here,
		# without the store's slower check, which would refuse it too.
		var learned: bool = c.has("lever") and _learn_from(ctx, c)
		if not learned and store.check_changes(c["changes"]) == "" and not _adds_warning(store.doc, world, c["changes"], ctx):
			return c["changes"]
		checks += 1
		if c.has("lever"):
			var more := _next(_go_on(c, learned))
			if not more.is_empty():
				more["order"] = order
				order += 1
				cands.append(more)
	return []


## Whether `changes` to `doc` would give a warning, by kind and ids
## (StageChecks.key_of), that it hasn't got as it is: a MicChecks one (a mic
## where the sticks come down or a cymbal swings), or on a stage a "level"
## one (StageChecks.levels: a piece half off its deck or on two levels).
## `memo` keeps the ones it has, under "warnings", between calls on the same
## kit. A kit with no mics and no stage costs only the look for them.
static func _adds_warning(doc: Dictionary, world: Dictionary, changes: Array, memo: Dictionary) -> bool:
	var mics := MicChecks.has_mic_piece(doc)
	if not mics and not Setting.has_stage(doc["environment"]):
		return false
	if not memo.has("warnings"):
		memo["warnings"] = _warning_keys(doc, world, mics)
	var after := KitStore.with_changes(doc, changes)
	for k in _warning_keys(after, KitWorld.compute(after), mics):
		if not (memo["warnings"] as Array).has(k):
			return true
	return false


## The keys (StageChecks.key_of) of `doc`'s mic warnings, when `mics`, and of
## its stage level warnings.
static func _warning_keys(doc: Dictionary, world: Dictionary, mics: bool) -> Array:
	var found: Array = MicChecks.check(doc, world) if mics else []
	return (found + StageChecks.levels(doc, world)).map(StageChecks.key_of)


## The effort left once every tip's fix is made in order on a copy of the
## kit, skipping any the store refuses by then.
static func effort_after(store: KitStore, tips: Array) -> float:
	var copy: Dictionary = store.doc
	for tip in tips:
		var fix: Array = tip.get("fix", [])
		if not fix.is_empty() and store.check_changes(fix, copy) == "":
			copy = KitStore.with_changes(copy, fix)
	return Arrangement.effort(Arrangement.measure(copy, KitWorld.compute(copy)))


static func _context(doc: Dictionary, world: Dictionary, measured: Dictionary) -> Dictionary:
	var by_id := {}
	var children := {}
	for it in doc["items"]:
		by_id[it["id"]] = it
		if it["placement"]["kind"] == "mount":
			(children.get_or_add(it["placement"]["parent"], []) as Array).append(it["id"])
	var entries := {}
	for e in measured["pieces"]:
		entries[e["id"]] = e
	return {"doc": doc, "world": world, "measured": measured, "body": measured["body"],
		"by_id": by_id, "children": children, "entries": entries, "parents": Overlap.parents_of(doc)}


## Done when <= 0: how far `e` is from MARGIN inside what a tip of `kind` asks.
## Out of easy reach (too_far) also counts a playing area below the lowest a
## hand goes.
static func _metric(kind: String, body: Dictionary) -> Callable:
	match kind:
		"in_front":
			return func(e: Dictionary) -> float: return float(e["behind_by"]) + MARGIN_M
		"height":
			return func(e: Dictionary) -> float:
				var y: float = (e["centre"] as Vector3).y
				return absf(Arrangement.height_off(e["type"], y + MARGIN_M, body)) \
					+ absf(Arrangement.height_off(e["type"], y - MARGIN_M, body))
		"angle":
			return func(e: Dictionary) -> float: return float(e["angle_away"]) - (Arrangement.MAX_AWAY_DEG - MARGIN_DEG)
	return func(e: Dictionary) -> float:
		return maxf(float(e["dist"]) - (float(e["zone"]) - MARGIN_M), float(e["low_by"]) + MARGIN_M)


## A hand piece: each holder's reach settings, then a slide of its floor
## item. A foot piece: the slide only.
static func _too_far(ctx: Dictionary, pid: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var metric := _metric("too_far", ctx["body"])
	var chain := _chain(ctx, pid)
	if ctx["entries"][pid]["limb"] == "hand":
		for hid in chain.slice(1):
			for key in REACH_KEYS:
				_add(out, _step(ctx, pid, hid, key, metric))
	_add(out, _slide(ctx, pid, chain[-1], metric))
	return out


## Setting `key` of item `hid` (a holder of piece `pid`, or the piece
## itself), stepped out both ways from its value, within its range, until
## `metric` says the piece is done and the candidate is clean: the first such
## candidate, with its lever to go on from (_search), or {} when no value
## does.
static func _step(ctx: Dictionary, pid: String, hid: String, key: String, metric: Callable) -> Dictionary:
	var it: Dictionary = ctx["by_id"][hid]
	var t := PartRegistry.get_type(it["type"])
	var d: ParamDef = t.param(key) if t != null else null
	if d == null or d.kind != "number" or not it["params"].has(key) or _any_locked(ctx, _subtree(ctx, hid)):
		return {}
	var step := maxf(d.step, (d.max_value - d.min_value) / MAX_STEPS)
	var v0 := float(it["params"][key])
	var value := func(way: int, k: int) -> float:
		return clampf(v0 + (1.0 if way == 0 else -1.0) * k * step, d.min_value, d.max_value)
	var chain := _chain(ctx, pid)
	var probe_world := _probe_world(ctx, chain)
	var memo := {}
	var try := func(way: int, k: int, prev: int, make: bool) -> Dictionary:
		var v: float = value.call(way, k)
		if v == value.call(way, prev):
			return {}
		var changed: Dictionary = it.duplicate()
		changed["params"] = (it["params"] as Dictionary).duplicate()
		changed["params"][key] = v
		var probe := _probe(ctx, chain, pid, {hid: changed})
		var e := Arrangement.measure_piece(probe, KitWorld.compute_subtree(probe, probe_world, hid), ctx["measured"], pid)
		if e.is_empty():
			return {}
		var m: float = metric.call(e)
		var c := {}
		if make and m <= 0.0:
			var variant := _variant(ctx, {hid: changed})
			c = _candidate(ctx, variant, KitWorld.compute_subtree(variant, ctx["world"], hid),
				[hid], [{"id": hid, "params": {key: v}}], pid, e, 1.0, {}, memo)
			if c.has("blocked"):
				return {"m": m, "c": {}, "blocked": true}
		return {"m": m, "c": c}
	return _search(ctx, MAX_STEPS, 2, metric.call(ctx["entries"][pid]), try, memo)


## The floor item `root` slid in SLIDE_STEP_M steps, up to MAX_SLIDE_M, from
## piece `pid` toward the nearer shoulder (the nearer hip for a foot), or
## `away` from it: the first clean candidate, with its lever (_search). Never
## the throne, nor an item that carries an Every bar piece other than `pid`
## (the item itself counts: the kick pedal on the bass drum).
static func _slide(ctx: Dictionary, pid: String, root: String, metric: Callable, away: bool = false) -> Dictionary:
	var r: Dictionary = ctx["by_id"][root]
	if r["placement"]["kind"] != "floor" or r["type"] == "throne":
		return {}
	var moved := _subtree(ctx, root)
	if _any_locked(ctx, moved):
		return {}
	for id in moved:
		if id != pid and Importance.of(ctx["doc"], ctx["by_id"][id]) == "every_bar":
			return {}
	var p0: Dictionary = ctx["entries"][pid]
	var c0: Vector3 = p0["centre"]
	var foot: bool = p0["limb"] == "foot"
	var body: Dictionary = ctx["body"]
	var a: Vector3 = body["hip_l" if foot else "shoulder_l"]
	var b: Vector3 = body["hip_r" if foot else "shoulder_r"]
	var to: Vector3 = a if c0.distance_to(a) <= c0.distance_to(b) else b
	var dir := Vector3(to.x - c0.x, 0.0, to.z - c0.z) * (-1.0 if away else 1.0)
	if dir.length() < EPS:
		return {}
	dir = dir.normalized()
	var probe := _probe(ctx, [pid], pid, {})
	var probe_world := _probe_world(ctx, [pid])
	var env: Dictionary = ctx["doc"]["environment"]
	var p: Dictionary = r["placement"]
	var x0 := float(p["x"])
	var z0 := float(p["z"])
	var shifted := []
	for id in moved:
		if not (ctx["world"]["orphans"] as PackedStringArray).has(id):
			shifted.append(id)
	var memo := {}
	var try := func(_way: int, k: int, _prev: int, make: bool) -> Dictionary:
		var v := dir * (k * SLIDE_STEP_M)
		# A quick guess: the piece moved by v, as if the floor were flat.
		var e := Arrangement.measure_piece(probe, _shifted(probe_world, [pid], v), ctx["measured"], pid)
		if e.is_empty():
			return {}
		var m: float = metric.call(e)
		var c := {}
		if make and m <= 0.0:
			var placement := KitDoc.floor_placement(x0 + v.x, z0 + v.z, p["rot_y"])
			var changed: Dictionary = r.duplicate()
			changed["placement"] = placement
			# The root stands on whatever is under its new spot (a riser or
			# the stage can lift or drop it), and all on it moves with it,
			# just as KitWorld works it out: so the candidate is the kit as
			# it would be, and must get there too.
			var variant := _variant(ctx, {root: changed})
			var dy := KitWorld.surface_height(env, x0 + v.x, z0 + v.z) - KitWorld.surface_height(env, x0, z0)
			var w := _shifted(ctx["world"], shifted, Vector3(v.x, dy, v.z))
			if _still_worse(ctx, memo, variant, w):
				return {"m": m, "c": c}
			var real := Arrangement.measure_piece(variant, w, ctx["measured"], pid)
			if not real.is_empty() and float(metric.call(real)) <= 0.0:
				c = _candidate(ctx, variant, w, [root], [{"id": root, "placement": placement}], pid, real, SLIDE_SETTINGS, {}, memo)
				if c.has("blocked"):
					return {"m": m, "c": {}, "blocked": true}
		return {"m": m, "c": c}
	return _search(ctx, roundi(MAX_SLIDE_M / SLIDE_STEP_M), 1, metric.call(p0), try, memo)


## Steps 1 to `n` out from the start, both ways (one when `ways` is 1), as a
## lever: its first candidate (_next), {} when it has none.
## try.call(way, k, prev, make) gives {"m": the metric at step k, done when
## <= 0, "c": its candidate if `make` and it is clean, else {}}, or {} when
## step k is no different from step prev or the piece can't be measured;
## with "blocked" when step k still goes through what an earlier refused step
## went through (_clear). `memo` is what try's candidates (_candidate) learn
## as the lever goes on.
static func _search(ctx: Dictionary, n: int, ways: int, start: float, try: Callable, memo: Dictionary) -> Dictionary:
	return _next({"ctx": ctx, "n": n, "try": try, "k": 0, "last": [start, start], "at": [0, 0], "done": [false, ways < 2],
		"queue": [], "from": [1, 1], "gap": [COARSE, COARSE], "memo": memo})


## The next clean candidate of `lever`, nearest step first, each way from its
## "from" step on: {"changes", "cost", "lever", "way", "k"}, or {} when it has
## no more. Steps are tried COARSE at a time on both ways; where one gets
## there, the steps since the last try are queued and made one at a time,
## both ways together, nearest first. A way is done when its metric rises
## again (the metric has one low point along a setting) or it runs out of
## range.
static func _next(lever: Dictionary) -> Dictionary:
	var try: Callable = lever["try"]
	var last: Array = lever["last"]
	var at: Array = lever["at"]
	var done: Array = lever["done"]
	var from: Array = lever["from"]
	var queue: Array = lever["queue"]
	while true:
		while not queue.is_empty():
			var q: Vector2i = queue.pop_front()
			if q.y < from[q.x]:
				continue
			var f: Dictionary = try.call(q.x, q.y, q.y - 1, true)
			if f.get("blocked", false):
				from[q.x] = _past_blocked(lever, q.x, q.y)
				continue
			if not f.is_empty() and not f["c"].is_empty():
				var c: Dictionary = f["c"]
				c["lever"] = lever
				c["way"] = q.x
				c["k"] = q.y
				return c
		var k: int = lever["k"]
		if k >= lever["n"] or (done[0] and done[1]):
			return {}
		k = mini(k + COARSE, lever["n"])
		lever["k"] = k
		for way in 2:
			if done[way]:
				continue
			var r: Dictionary = try.call(way, k, at[way], false)
			if r.is_empty():
				done[way] = true
				continue
			if r["m"] <= 0.0:
				for j in range(maxi(at[way] + 1, from[way]), k + 1):
					queue.append(Vector2i(way, j))
			elif r["m"] > last[way] + EPS:
				done[way] = true
			last[way] = r["m"]
			at[way] = k
		queue.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	return {}


## The first step after `k` on lever's `way` that is past the run of steps,
## from k on, that go through what a refused step went through: one that is
## clear of it, or no candidate at all (out of range, or not getting the
## piece there). Found by stepping 1, 2, 4… further until past, then halving
## back, so a long run costs a few steps and the nearest clear step is still
## found. n + 1 when every step to the end is blocked.
static func _past_blocked(lever: Dictionary, way: int, k: int) -> int:
	var n: int = lever["n"]
	var try: Callable = lever["try"]
	var past := func(j: int) -> bool:
		var f: Dictionary = try.call(way, j, j - 1, true)
		return f.is_empty() or not f.get("blocked", false)
	var lo := k
	var hi := 0
	var gap := 1
	while true:
		var j := mini(k + gap, n)
		if j <= lo:
			return n + 1
		if past.call(j):
			hi = j
			break
		lo = j
		gap *= 2
	while hi - lo > 1:
		var mid := (lo + hi) / 2
		if past.call(mid):
			hi = mid
		else:
			lo = mid
	return hi


## For candidate `c` from a lever: the pieces it goes through, among those
## it moves and with any other, that weren't through each other already and
## the lever didn't know of, are kept in the lever's memo. Whether there were
## any: then the store would refuse c, so find() refuses it without asking.
static func _learn_from(ctx: Dictionary, c: Dictionary) -> bool:
	var moved: Dictionary = c["moved"]
	var through: Dictionary = (c["lever"]["memo"] as Dictionary).get_or_add("through", {})
	var learned := false
	for pair in Overlap.pairs(c["variant"], c["world"], moved):
		var a: String = pair[0]["id"]
		var b: String = pair[1]["id"]
		var other := b if moved.has(a) else a
		if not _overlapped(ctx, a, b) and not through.has(other):
			through[other] = true
			learned = true
	return learned


## Whether the pieces `moved` (in the kit as `variant` and `w`) go through
## none of the pieces in `through` that they weren't through already: those
## an earlier refused step of the same lever went through. Checking only
## those few is quick, and a step that fails would fail the store's check
## as well. `variant` comes from a lever, which leaves every mount as it is,
## so the kit's parents are its parents too.
static func _clear(ctx: Dictionary, through: Dictionary, variant: Dictionary, w: Dictionary, moved: Dictionary) -> bool:
	if through.is_empty():
		return true
	var items := []
	for it in variant["items"]:
		if moved.has(it["id"]) or through.has(it["id"]):
			items.append(it)
	for pair in Overlap.pairs({"items": items}, w, moved, ctx["parents"]):
		if not _overlapped(ctx, pair[0]["id"], pair[1]["id"]):
			return false
	return true


## Whether pieces `a` and `b` are through each other in the kit as it is.
static func _overlapped(ctx: Dictionary, a: String, b: String) -> bool:
	var known: Dictionary = ctx.get_or_add("overlapped", {})
	var key := Overlap.key_of(a, b)
	if not known.has(key):
		var two := {"items": [ctx["by_id"][a], ctx["by_id"][b]]}
		known[key] = not Overlap.pairs(two, ctx["world"], {}, ctx["parents"]).is_empty()
	return known[key]


## Candidate `c`'s lever, once `c` is refused. When the lever learned what c
## went through (`learned`), it goes on from the next step on c's way: steps
## still through those pieces are ruled out without asking the store
## (_clear, _past_blocked), so the nearest step past them is found. A
## refusal for anything else, such as a wall, teaches it nothing: it goes on
## from a gap further out, the gap doubling each time, so a few checks reach
## past whatever was in the way.
static func _go_on(c: Dictionary, learned: bool) -> Dictionary:
	var lever: Dictionary = c["lever"]
	var way: int = c["way"]
	if learned:
		lever["from"][way] = int(c["k"]) + 1
	else:
		lever["from"][way] = int(c["k"]) + int(lever["gap"][way])
		lever["gap"][way] = int(lever["gap"][way]) * 2
	return lever


## Pieces `pid` (less played) and `qid` trading places: their mounts
## (parent, socket, along and spin), or for floor pieces their x and z, each
## keeping its own turn. {} when they can't (one on the floor and one on a
## mount, or a locked piece); else {"plain": the candidate, {} when the local
## rules refuse it, and what _refits needs}.
static func _swap(ctx: Dictionary, pid: String, qid: String) -> Dictionary:
	var pi: Dictionary = ctx["by_id"][pid]
	var qi: Dictionary = ctx["by_id"][qid]
	var pp: Dictionary = pi["placement"]
	var qp: Dictionary = qi["placement"]
	if pp["kind"] != qp["kind"] or _any_locked(ctx, _subtree(ctx, pid) + _subtree(ctx, qid)):
		return {}
	var p_to: Dictionary
	var q_to: Dictionary
	match pp["kind"]:
		"mount":
			p_to = KitDoc.mount_placement(qp["parent"], qp["socket"], qp["along"], qp["spin"])
			q_to = KitDoc.mount_placement(pp["parent"], pp["socket"], pp["along"], pp["spin"])
		"floor":
			p_to = KitDoc.floor_placement(qp["x"], qp["z"], pp["rot_y"])
			q_to = KitDoc.floor_placement(pp["x"], pp["z"], qp["rot_y"])
		_:
			return {}
	var p2: Dictionary = pi.duplicate()
	p2["placement"] = p_to
	var q2: Dictionary = qi.duplicate()
	q2["placement"] = q_to
	var swapped := {pid: p2, qid: q2}
	var changes := [{"id": pid, "placement": p_to}, {"id": qid, "placement": q_to}]
	var variant := _variant(ctx, swapped)
	var w := KitWorld.compute_subtree(variant, KitWorld.compute_subtree(variant, ctx["world"], pid), qid)
	return {"pid": pid, "qid": qid, "swapped": swapped, "changes": changes, "variant": variant, "w": w,
		"plain": _swap_candidate(ctx, variant, w, [pid, qid], changes, pid, qid, 2.0)}


## For a swap that failed: the same with one of the two pieces' nearest
## "height" holder set, to its step, so that piece sits where it did before,
## for when the two differ in size. One candidate per piece at most.
static func _refits(ctx: Dictionary, swap: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var pid: String = swap["pid"]
	var qid: String = swap["qid"]
	var w: Dictionary = swap["w"]
	for x in [pid, qid]:
		var h := _nearest_with(ctx, _chain(ctx, x, swap["variant"]).slice(1), "height")
		var e := Arrangement.measure_piece(swap["variant"], w, ctx["measured"], x)
		if h == "" or e.is_empty() or _any_locked(ctx, _subtree(ctx, h)):
			continue
		var hi: Dictionary = ctx["by_id"][h]
		var d := PartRegistry.get_type(hi["type"]).param("height")
		if d.unit != "cm":
			continue
		var was := float(hi["params"]["height"])
		var dy: float = (ctx["entries"][x]["centre"] as Vector3).y - (e["centre"] as Vector3).y
		var v := clampf(snappedf(was + dy * 100.0, d.step), d.min_value, d.max_value)
		if absf(v - was) < d.step * 0.5:
			continue
		var h2: Dictionary = hi.duplicate()
		h2["params"] = (hi["params"] as Dictionary).duplicate()
		h2["params"]["height"] = v
		var refit: Dictionary = (swap["swapped"] as Dictionary).duplicate()
		refit[h] = h2
		var variant := _variant(ctx, refit)
		_add(out, _swap_candidate(ctx, variant, KitWorld.compute_subtree(variant, w, h), [pid, qid, h],
			swap["changes"] + [{"id": h, "params": {"height": v}}], pid, qid, 3.0))
	return out


## A swap counts when the pair's effort falls by at least MIN_SWAP_GAIN.
static func _swap_candidate(ctx: Dictionary, variant: Dictionary, w: Dictionary, roots: Array, changes: Array, pid: String, qid: String, settings: float) -> Dictionary:
	var ep := Arrangement.measure_piece(variant, w, ctx["measured"], pid)
	var eq := Arrangement.measure_piece(variant, w, ctx["measured"], qid)
	if ep.is_empty() or eq.is_empty():
		return {}
	var before: float = ctx["entries"][pid]["effort"] + ctx["entries"][qid]["effort"]
	if before - (float(ep["effort"]) + float(eq["effort"])) < Arrangement.MIN_SWAP_GAIN:
		return {}
	return _candidate(ctx, variant, w, roots, changes, pid, ep, settings, {pid: true, qid: true})


## {"changes", "cost", "variant", "world", "moved"} when, in the kit as
## `variant` and `w`, every playable piece on `roots` (with them) is no
## worse: on its side of the line, with no more effort (but for the two in a
## swap, `exempt`) and no new problem big enough for a tip; and, if the side
## line moved with them, every other piece is still on its side too. {}
## otherwise. Cost is the cm piece `pid`'s centre moved, `e` being its entry
## after, plus SETTING_COST per setting. "moved" holds the ids of `roots` and
## everything on them, the pieces the store's check looks at.
## A lever's `memo` keeps what its earlier steps found: the pieces a refused
## step went through ("through", see _clear; a step still through them gives
## {"blocked": true}) and the piece that last made a step worse ("worse"),
## looked at first, as the next step most often fails on it too.
static func _candidate(ctx: Dictionary, variant: Dictionary, w: Dictionary, roots: Array, changes: Array, pid: String, e: Dictionary, settings: float, exempt: Dictionary = {}, memo: Dictionary = {}) -> Dictionary:
	var entries: Dictionary = ctx["entries"]
	var moved := {}
	var ids := []
	for root in roots:
		for id in _subtree(ctx, root):
			if not moved.has(id):
				moved[id] = true
				if entries.has(id):
					ids.append(id)
	if not _clear(ctx, memo.get("through", {}), variant, w, moved):
		return {"blocked": true}
	var worse: String = memo.get("worse", "")
	if ids.has(worse):
		ids.erase(worse)
		ids.push_front(worse)
	var now := {}
	for id in ids:
		var a := _no_worse_entry(ctx, variant, w, id, exempt.has(id))
		if a.is_empty():
			memo["worse"] = id
			return {}
		now[id] = a
	var pieces := []
	for b in ctx["measured"]["pieces"]:
		pieces.append(now.get(b["id"], b))
	if absf(Arrangement.side_line(pieces) - float(ctx["measured"]["line_x"])) > EPS:
		var after := Arrangement.measure(variant, w)
		for b in ctx["measured"]["pieces"]:
			var a := Arrangement.entry(after, b["id"])
			if a.is_empty() or a["side"] != b["side"]:
				return {}
	var moved_m: float = (e["centre"] as Vector3).distance_to(entries[pid]["centre"])
	return {"changes": changes, "cost": moved_m * 100.0 + SETTING_COST * settings,
		"variant": variant, "world": w, "moved": moved}


## Piece `id`'s entry in the kit as `variant` and `w` when it is no worse
## than it is now (on its side of the line too, see _no_worse), else {}.
static func _no_worse_entry(ctx: Dictionary, variant: Dictionary, w: Dictionary, id: String, any_effort: bool) -> Dictionary:
	var b: Dictionary = ctx["entries"][id]
	var a := Arrangement.measure_piece(variant, w, ctx["measured"], id)
	if a.is_empty() or a["side"] != b["side"] or not _no_worse(b, a, any_effort):
		return {}
	return a


## Whether the piece that made a lever's last step worse (its memo's
## "worse") is still worse off in the kit as `variant` and `w`: then the step
## fails, and nothing else needs working out.
static func _still_worse(ctx: Dictionary, memo: Dictionary, variant: Dictionary, w: Dictionary) -> bool:
	var id: String = memo.get("worse", "")
	return id != "" and _no_worse_entry(ctx, variant, w, id, false).is_empty()


## Whether entry `a` is no worse than `b` was: no more effort (unless
## `any_effort`), no new reach warning, and no problem grown big enough for a
## tip; anything the reach warning names always is.
static func _no_worse(b: Dictionary, a: Dictionary, any_effort: bool) -> bool:
	if not any_effort and float(a["effort"]) > float(b["effort"]) + EPS:
		return false
	if a["warned"] and not b["warned"]:
		return false
	for part in [["over", Arrangement.MIN_CHANGE_M], ["height_off", Arrangement.MIN_CHANGE_M], ["angle_off", Arrangement.MIN_CHANGE_DEG],
			["behind", Reach.EPS], ["low", Reach.EPS]]:
		var was := absf(float(b[part[0]]))
		var now := absf(float(a[part[0]]))
		if now > was + EPS and now >= float(part[1]):
			return false
	return true


static func _add(list: Array[Dictionary], c: Dictionary) -> void:
	if not c.is_empty():
		list.append(c)


## The kit with whole items swapped in by id, sharing everything else.
static func _variant(ctx: Dictionary, replaced: Dictionary) -> Dictionary:
	var doc: Dictionary = ctx["doc"]
	var out := doc.duplicate()
	var items: Array = (doc["items"] as Array).duplicate()
	for i in items.size():
		var id: String = items[i]["id"]
		if replaced.has(id):
			items[i] = replaced[id]
	out["items"] = items
	return out


## A kit of only `chain` (piece `pid` and what it is mounted on, as _chain
## gives it), with `replaced` swapped in: enough to work out and measure that
## one piece, much quicker than the whole kit. The piece keeps the importance
## it has in the whole kit.
static func _probe(ctx: Dictionary, chain: Array, pid: String, replaced: Dictionary) -> Dictionary:
	var items := []
	for id in chain:
		var it: Dictionary = replaced.get(id, ctx["by_id"][id])
		if id == pid:
			it = it.duplicate()
			it["importance"] = ctx["entries"][pid]["importance"]
		items.append(it)
	var doc: Dictionary = ctx["doc"]
	return {"environment": doc["environment"], "units": doc.get("units", "in"), "items": items}


## The world of a _probe kit: `chain`'s places.
static func _probe_world(ctx: Dictionary, chain: Array) -> Dictionary:
	var xforms := {}
	for id in chain:
		xforms[id] = ctx["world"]["xforms"][id]
	return {"xforms": xforms, "orphans": PackedStringArray()}


## `world` with the items `ids` moved by `v`.
static func _shifted(world: Dictionary, ids: Array, v: Vector3) -> Dictionary:
	var xforms: Dictionary = (world["xforms"] as Dictionary).duplicate()
	for id in ids:
		if xforms.has(id):
			xforms[id] = (xforms[id] as Transform3D).translated(v)
	return {"xforms": xforms, "orphans": world["orphans"]}


## Piece `id`, then what it is mounted on, down to its floor item, in
## `doc` (default: the kit).
static func _chain(ctx: Dictionary, id: String, doc: Dictionary = {}) -> Array:
	var by_id: Dictionary = ctx["by_id"]
	if not doc.is_empty():
		by_id = {}
		for it in doc["items"]:
			by_id[it["id"]] = it
	var out := [id]
	var it: Dictionary = by_id.get(id, {})
	while not it.is_empty() and it["placement"]["kind"] == "mount" and not out.has(it["placement"]["parent"]):
		var parent: String = it["placement"]["parent"]
		if not by_id.has(parent):
			break
		out.append(parent)
		it = by_id[parent]
	return out


## `root` and everything mounted on it.
static func _subtree(ctx: Dictionary, root: String) -> Array:
	var out := [root]
	var seen := {root: true}
	var i := 0
	while i < out.size():
		for c in ctx["children"].get(out[i], []):
			if not seen.has(c):
				seen[c] = true
				out.append(c)
		i += 1
	return out


## The first of `ids` with a number setting `key`, "" when none has.
static func _nearest_with(ctx: Dictionary, ids: Array, key: String) -> String:
	for id in ids:
		var it: Dictionary = ctx["by_id"].get(id, {})
		var t := PartRegistry.get_type(it.get("type", ""))
		var d: ParamDef = t.param(key) if t != null else null
		if d != null and d.kind == "number" and it["params"].has(key):
			return id
	return ""


static func _any_locked(ctx: Dictionary, ids: Array) -> bool:
	for id in ids:
		if ctx["by_id"].get(id, {}).get("locked", false):
			return true
	return false
