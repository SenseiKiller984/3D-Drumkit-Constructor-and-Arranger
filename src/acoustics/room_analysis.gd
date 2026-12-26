class_name RoomAnalysis
## What the Room tab shows, worked out from the RoomModel: how long the room
## rings, the notes it booms on, how loud the kit is where it's heard, the
## mics verdict, where panels would stop the first bounces, and the tips.

const NO_KIT := "Add pieces to the kit to see these"
const ESTIMATES := "Estimates from standard room formulas, not a measurement. Dampeners change how the room sounds, not how much sound gets out."
const DAMPED := "The room is already well damped."
## The kit's level at 1 m for each "how hard you play" choice, dB(A).
const PLAYING_DB := {"soft": 90.0, "medium": 100.0, "loud": 110.0}
## At the ears, wear hearing protection from here, dB(A).
const PROTECTION_DB := 85
## The back row hears a live band at about this, dB(A).
const LIVE_DB := 95
## A surface takes a panel only when its material's mid α is under this.
const HARD_PANEL := 0.3
## Facing surfaces echo when both have an effective mid α under this.
const HARD_ECHO := 0.2
## Metres apart facing surfaces must be to flutter, and the front wall from
## the kit to slap back.
const FLUTTER_MIN := 2.0
const SLAP_MIN := 10.0
const MAX_PANEL_TIPS := 8
## Booms in this range (Hz) are where kicks and floor toms sound.
const MARKED := Vector2(40, 120)

## Surfaces panel spots go on.
const SPOT_SURFACES := ["front", "back", "left", "right", "ceiling"]
## Largest group of bounce points one panel covers (m each way), and the
## margin it covers round them.
const SPOT_GROUP := 1.2
const SPOT_MARGIN := 0.1
## Thickness of the panels the tips suggest, the size of a panel against a
## flutter echo, and the biggest size, which also goes against a slap-back.
const PANEL_THICKNESS := "10"
const ECHO_PANEL := "60x120"
const BIG_PANEL := "120x120"
## The pair (RoomModel.PAIRS) each surface is in.
const PAIR_OF := {"left": 0, "right": 0, "floor": 1, "ceiling": 1, "front": 2, "back": 2}
## The facing surfaces that can flutter.
const FACING := [["left", "right"], ["front", "back"], ["floor", "ceiling"]]
## What each wall's u runs from and to, as the drummer names the corners.
const WALL_ENDS := {"left": ["back", "front"], "right": ["front", "back"], "front": ["left", "right"], "back": ["right", "left"]}
## The most booms a trap tip names.
const TRAP_BOOMS := 3
## The id a suggested panel takes while it is checked against the pieces.
const SPOT_ID := "~spot"
const BOUNDS_CACHE_MAX := 2048

## Each piece's ModelShapes bounds by item id: {"type", "params", "bounds"}.
static var _bounds_cache := {}


## The middle-band ringing (s) that suits drums, as (shortest, longest), in a
## practice room (`mode` "floor") or a hall ("stage") of `volume` m³.
static func target(mode: String, volume: float) -> Vector2:
	if mode != "stage":
		return Vector2(0.3, 0.5)
	if volume < 1000.0:
		return Vector2(0.0, 0.8)
	if volume <= 5000.0:
		return Vector2(0.0, 1.0)
	return Vector2(0.0, 1.2)


## Whether the middle-band ringing `mid` (s, as the Room tab shows it) is
## longer than suits drums (`aim`, target()). Ringing is compared in whole
## tenths of a second, as it is shown, so the verdict never disagrees with
## the number beside it.
static func is_too_long(mid: float, aim: Vector2) -> bool:
	return _tenths(mid) > _tenths(aim.y)


## Whether the low ringing is more than half again the middle (both in s, as
## shown).
static func is_boomy(low: float, mid: float) -> bool:
	return _tenths(low) * 2 > _tenths(mid) * 3


static func _tenths(seconds: float) -> int:
	return roundi(seconds * 10.0)


static func practice_verdict(ear_db: int) -> Dictionary:
	return {
		"title": "No mics needed: the kit is about %d dB at your ears" % ear_db,
		"lines": ["Wear hearing protection"] if ear_db >= PROTECTION_DB else [],
	}


## The back row's level (dB), its distance and the room's critical distance
## (m), and the middle-band ringing (s, as shown).
static func stage_verdict(back_db: int, distance: float, rc: float, mid_rt: float) -> String:
	if back_db < LIVE_DB:
		return "Mics needed"
	if distance > 3.0 * rc and _tenths(mid_rt) > 12:
		return "Mics needed for clarity"
	return "Loud enough on its own"


## Everything the Room tab shows. {"enabled": false} with the walls off.
## Outdoors there are no walls and the sound is always worked out, as
## OutdoorSound.analyze does.
static func compute(doc: Dictionary, world: Dictionary) -> Dictionary:
	var env: Dictionary = doc["environment"]
	if Setting.is_outdoor(env):
		return OutdoorSound.analyze(doc, world)
	if not RoomGeometry.enabled(env):
		return {"enabled": false}
	var room: Dictionary = env["room"]
	var stage: bool = env["mode"] == "stage"
	var units: String = doc.get("units", "in")
	var ctx := _context(doc, world)
	var model: Dictionary = ctx["model"]
	var volume: float = model["volume"]
	var has_kit: bool = model["has_kit"]
	var rt: PackedFloat64Array = ctx["rt"]
	var mid_raw: float = ctx["mid_raw"]
	var ringing := {"low": _tenth((rt[0] + rt[1]) * 0.5), "mid": _tenth(mid_raw), "high": _tenth((rt[4] + rt[5]) * 0.5), "mid_raw": mid_raw}
	var aim := target(env["mode"], volume)
	var too_long := is_too_long(ringing["mid"], aim)
	var boomy := is_boomy(ringing["low"], ringing["mid"])

	var modes := RoomAcoustics.modes(model["size"], RoomAcoustics.schroeder(mid_raw, volume))
	var booms := []
	var every := PackedFloat64Array()
	var axial := PackedFloat64Array()
	var marked := {}
	for m in modes:
		every.append(m["freq"])
		if m["kind"] != "axial":
			continue
		axial.append(m["freq"])
		var hz := roundi(m["freq"])
		var is_marked := hz >= MARKED.x and hz <= MARKED.y
		booms.append({"freq": hz, "axis": RoomAcoustics.axis_name(m["n"]), "marked": is_marked})
		if is_marked:
			marked[m["freq"]] = true
	var clusters := RoomAcoustics.clusters(every)
	var marked_in_cluster := clusters.any(func(c: Array) -> bool: return marked.has(c[0]) or marked.has(c[1]))

	var echoes := _echoes(env, model)
	var levels := []
	var verdict := {}
	var spots := []
	var tips := []
	var damped := false
	if has_kit:
		var origin: Vector3 = model["origin"]
		var rc := _mid_room_constant(model)
		var playing: String = room.get("playing", "medium")
		var at_1m: float = PLAYING_DB.get(playing, PLAYING_DB["medium"])
		for l in model["listeners"]:
			var d := (l["pos"] as Vector3).distance_to(origin)
			levels.append({"name": l["name"], "db": roundi(RoomAcoustics.level_at(at_1m, d, rc)), "distance": d})
		if stage:
			var back: Dictionary = levels[-1]
			verdict = {
				"title": stage_verdict(back["db"], back["distance"], RoomAcoustics.critical_distance(rc), ringing["mid"]),
				"lines": ["Back row: %d dB at %s, playing %s." % [back["db"], Units.format_distance(back["distance"], units), playing.to_lower()]],
			}
		else:
			var loudest: int = levels[0]["db"]
			for l in levels:
				loudest = maxi(loudest, l["db"])
			verdict = practice_verdict(loudest)
		var found := _spots(ctx)
		spots = found["spots"]
		var echoing := {}
		for e in echoes:
			for surface in e["surfaces"]:
				echoing[surface] = true
		# The tips' panels, so that no two of them meet and all can go in at once.
		var taken: Array[AABB] = []
		for i in spots.size():
			if tips.size() >= MAX_PANEL_TIPS:
				break
			var spot: Dictionary = spots[i]
			var box: AABB = found["boxes"][i]
			if (too_long or echoing.has(spot["surface"])) and not _meets(taken, box):
				taken.append(box)
				tips.append({"kind": "panel", "text": _panel_text(env, spot, units, stage), "spot": spot, "add": _panel_spec(spot)})
		# Well damped: no panel would help, as every spot is on a surface that
		# absorbs well already.
		damped = (too_long or not echoes.is_empty()) and found["candidates"] == 0
		var ears := RoomModel.ears(doc, world)
		for e in echoes:
			var tip := _echo_tip(ctx, e, (ears[0] + ears[1]) * 0.5, taken)
			if not tip.is_empty():
				tips.append(tip)
	if boomy or marked_in_cluster:
		tips.append_array(_trap_tips(ctx, booms))
	if damped:
		tips.append({"kind": "damped", "text": DAMPED, "spot": {}, "add": {}})

	return {
		"enabled": true,
		"rt": rt,
		"ringing": ringing,
		"target": aim,
		"too_long": too_long,
		"boomy": boomy,
		"booms": booms,
		"clusters": _whole_hz(clusters),
		"gaps": _whole_hz(RoomAcoustics.gaps(axial)),
		"echoes": echoes,
		"has_kit": has_kit,
		"levels": levels,
		"verdict": verdict,
		"spots": spots,
		"tips": tips,
	}


## What the spot helpers share: the room model, each band's pairs as the
## formula takes them ({"area", "absorption": m²}), the ringing in each band
## ("rt") and the middle bands' ("mid_raw"), the room box and the highest
## top pieces stand on for the RoomFit shortcut, the pieces near each
## surface, and the cuts.
static func _context(doc: Dictionary, world: Dictionary) -> Dictionary:
	var env: Dictionary = doc["environment"]
	var model := RoomModel.build(doc, world)
	var bands := []
	var rt := PackedFloat64Array()
	for band in AcousticMaterials.BANDS.size():
		var pairs := []
		for p in model["pairs"]:
			pairs.append({"area": p["area"], "absorption": p["absorption"][band]})
		bands.append(pairs)
		rt.append(RoomAcoustics.arau_puchades(model["volume"], pairs, AcousticMaterials.air_m(band)))
	# The highest top anything stands on: the stage's decks, the riser, a PA
	# wing, the dock.
	var top := 0.0
	for t: Dictionary in env["surface"]:
		if t["stand"]:
			top = maxf(top, float(t["y"]))
	return {"doc": doc, "env": env, "world": world, "model": model, "bands": bands, "rt": rt, "mid_raw": (rt[2] + rt[3]) * 0.5,
		"room_box": RoomGeometry.bounds(env).grow(RoomFit.SLACK), "top": top, "near": {}, "cuts": {}}


## Where a new panel of `size` (AcousticPanel.SIZES, upright) goes when no
## tip says: the free spot nearest the middle of the first of `surfaces` that
## has one, a wall's at `height` (m) up, searched along rows as _free_spot
## does; {} when none has room. With the walls off, {}.
static func free_panel_spot(doc: Dictionary, world: Dictionary, surfaces: Array, size: String, height: float) -> Dictionary:
	if not RoomGeometry.enabled(doc["environment"]):
		return {}
	var ctx := _context(doc, world)
	var none: Array[AABB] = []
	for surface: String in surfaces:
		var extent := RoomGeometry.surface_size(ctx["env"], surface)
		var at := extent * 0.5 if surface == "ceiling" else Vector2(extent.x * 0.5, height)
		var spot := _free_spot(ctx, surface, at, size, none, true)
		if not spot.is_empty():
			return spot
	return {}


static func _tenth(x: float) -> float:
	return snappedf(x, 0.1)


static func _mid_room_constant(model: Dictionary) -> float:
	var absorption := 0.0
	for p in model["pairs"]:
		absorption += (p["absorption"][2] + p["absorption"][3]) * 0.5
	return RoomAcoustics.room_constant(absorption, model["area"])


static func _whole_hz(pairs: Array) -> Array:
	return pairs.map(func(p: Array) -> Array: return [roundi(p[0]), roundi(p[1])])


## Facing hard surfaces far enough apart to flutter, and on a stage a hard
## front wall far enough from the kit to slap back.
static func _echoes(env: Dictionary, model: Dictionary) -> Array:
	var size: Vector3 = model["size"]
	var apart := {"left": size.x, "front": size.z, "floor": size.y}
	var out := []
	for pair in FACING:
		if _hard(model, pair[0]) and _hard(model, pair[1]) and apart[pair[0]] > FLUTTER_MIN:
			out.append({"kind": "flutter", "surfaces": PackedStringArray(pair)})
	if env["mode"] == "stage" and model["has_kit"] and _hard(model, "front"):
		var front_z := RoomGeometry.bounds(env).position.z
		if (model["origin"] as Vector3).z - front_z > SLAP_MIN:
			out.append({"kind": "slap", "surfaces": PackedStringArray(["front"])})
	return out


## Whether a surface's effective mid α, with what covers it (on the floor,
## the audience too), is under HARD_ECHO.
static func _hard(model: Dictionary, surface: String) -> bool:
	var s: Dictionary = model["surfaces"][surface]
	var absorption: float = s["absorption"][2] + s["absorption"][3]
	if surface == "floor":
		absorption += model["audience"][2] + model["audience"][3]
	return absorption * 0.5 / float(s["area"]) < HARD_ECHO


## {"spots", "boxes", "candidates"}: the panel spots, the one that cuts the
## ringing most first, their panels' world boxes, and how many groups of
## bounce points the surfaces that could take a panel had. Bounce points
## from every source to every listener on each wall and the ceiling are
## grouped (SPOT_GROUP each way), and each group gets the smallest panel
## that covers it. Spots on an absorbent surface, mostly covered by a panel
## already, or whose panel would go into a piece or out of the room, are
## dropped.
static func _spots(ctx: Dictionary) -> Dictionary:
	var env: Dictionary = ctx["env"]
	var model: Dictionary = ctx["model"]
	var panels := {}
	for it in ctx["doc"]["items"]:
		var p: Dictionary = it["placement"]
		if p["kind"] == "surface":
			var s := AcousticPanel.panel_size(it["params"])
			panels.get_or_add(p["surface"], []).append(Rect2(Vector2(p["u"], p["v"]) - s * 0.5, s))
	var found := []
	var boxes := []
	var candidates := 0
	for surface in SPOT_SURFACES:
		if float(model["surfaces"][surface]["mid"]) >= HARD_PANEL:
			continue
		for box in _groups(env, surface, model):
			candidates += 1
			var panel := _panel_for(box.size + Vector2.ONE * SPOT_MARGIN * 2.0)
			var spot := _spot(ctx, surface, box.get_center(), panel[0], panel[1])
			if _covered(panels.get(surface, []), spot):
				continue
			var piece := _piece(env, spot)
			if not _blocked(ctx, piece):
				found.append(spot)
				boxes.append(piece["box"])
	# Equal cuts keep the order the surfaces were looked at.
	var order := range(found.size())
	order.sort_custom(func(a: int, b: int) -> bool: return found[a]["cut"] > found[b]["cut"] or (found[a]["cut"] == found[b]["cut"] and a < b))
	return {"spots": order.map(func(i: int) -> Dictionary: return found[i]), "boxes": order.map(func(i: int) -> AABB: return boxes[i]), "candidates": candidates}


## The spot's panel as a piece: {"item", "xform", "box" (its world box)}.
static func _piece(env: Dictionary, spot: Dictionary) -> Dictionary:
	var it := {"id": SPOT_ID, "type": _panel_type(spot["surface"]), "params": _panel_params(spot),
		"placement": KitDoc.surface_placement(spot["surface"], spot["u"], spot["v"])}
	var xf := RoomPieces.xform(env, it)
	var dims := AcousticPanel.panel_size(it["params"])
	var local := AABB(Vector3(-dims.x * 0.5, -dims.y * 0.5, 0.0), Vector3(dims.x, dims.y, AcousticPanel.thickness_m(it["params"])))
	return {"item": it, "xform": xf, "box": xf * local}


## A trap as a tip adds it (the catalog's, its height kept to the ceiling)
## in `corner`, as a piece: {"item", "xform", "box" (its world box)}.
static func _trap_piece(env: Dictionary, corner: String) -> Dictionary:
	var params := PartRegistry.get_type("bass_trap").defaults()
	params["fit_height"] = RoomRules.trap_fit_height(env, corner)
	var it := {"id": SPOT_ID, "type": "bass_trap", "params": params, "placement": KitDoc.corner_placement(corner)}
	var xf := RoomPieces.xform(env, it)
	return {"item": it, "xform": xf, "box": xf * AABB(Vector3.ZERO, Vector3(BassTrap.LEG, BassTrap.height_m(params), BassTrap.LEG))}


## Whether the room piece `piece` (a panel or a trap) would go into a piece
## of the kit or the room (Overlap, given only the pieces whose bounding
## spheres reach its box), or RoomFit would stop it.
static func _blocked(ctx: Dictionary, piece: Dictionary) -> bool:
	var env: Dictionary = ctx["env"]
	var it: Dictionary = piece["item"]
	var box: AABB = piece["box"]
	var items := [it]
	var world := {"xforms": {SPOT_ID: piece["xform"]}}
	var p: Dictionary = it["placement"]
	for near in (_near(ctx, p["surface"]) if p["kind"] == "surface" else _spheres(ctx)):
		if (near["center"] as Vector3).clamp(box.position, box.end).distance_to(near["center"]) <= float(near["radius"]):
			items.append(near["item"])
			world["xforms"][near["item"]["id"]] = near["xform"]
	if items.size() > 1 and not Overlap.pairs({"environment": env, "items": items}, world, {SPOT_ID: true}).is_empty():
		return true
	# RoomFit stops a room piece going out of the room or into a top pieces
	# stand on; a piece inside the room and above them all can do neither.
	# This shortcut must change if RoomFit gains obstacles.
	if (ctx["room_box"] as AABB).encloses(box) and box.position.y >= float(ctx["top"]):
		return false
	return RoomFit.blocked_by({"environment": env, "items": [it]}, world, SPOT_ID) != ""


## The pieces (with their world bounding spheres) that reach within a
## panel's depth of `surface`: only they can meet a panel on it.
static func _near(ctx: Dictionary, surface: String) -> Array:
	var near: Dictionary = ctx["near"]
	if near.has(surface):
		return near[surface]
	var frame := RoomGeometry.surface_frame(ctx["env"], surface)
	var depth := AcousticPanel.CEILING_GAP + AcousticPanel.thickness_m({"thickness": PANEL_THICKNESS})
	var out := []
	for sphere in _spheres(ctx):
		if ((sphere["center"] as Vector3) - frame.origin).dot(frame.basis.z) - float(sphere["radius"]) <= depth:
			out.append(sphere)
	near[surface] = out
	return out


## Every piece with its world bounding sphere: {"item", "xform", "center",
## "radius"}, worked out once per context.
static func _spheres(ctx: Dictionary) -> Array:
	if not ctx.has("spheres"):
		var spheres := []
		var xforms: Dictionary = ctx["world"]["xforms"]
		for it in ctx["doc"]["items"]:
			var t := PartRegistry.get_type(it["type"])
			if t == null or t.background or not xforms.has(it["id"]):
				continue
			var sphere := _bounds_of(t, it)
			if not sphere.is_empty():
				var xf: Transform3D = xforms[it["id"]]
				spheres.append({"item": it, "xform": xf, "center": xf * (sphere["center"] as Vector3), "radius": sphere["radius"]})
		ctx["spheres"] = spheres
	return ctx["spheres"]


## ModelShapes.bounds_of for the item, kept by its id while its type and
## params stay the same: ModelShapes keys its cache by the params as text,
## which costs more than the rest of the spot search.
static func _bounds_of(t: PartType, it: Dictionary) -> Dictionary:
	var kept: Dictionary = _bounds_cache.get(it["id"], {})
	if not kept.is_empty() and kept["type"] == t.id and kept["params"] == it["params"]:
		return kept["bounds"]
	var bounds := ModelShapes.bounds_of(t, it["params"])
	if _bounds_cache.size() >= BOUNDS_CACHE_MAX:
		_bounds_cache.clear()
	_bounds_cache[it["id"]] = {"type": t.id, "params": it["params"].duplicate(true), "bounds": bounds}
	return bounds


## Whether `box` sinks into one of `taken` by more than Overlap's SLACK.
static func _meets(taken: Array[AABB], box: AABB) -> bool:
	var inner := box.grow(-Overlap.SLACK)
	for b in taken:
		if inner.intersects(b):
			return true
	return false


## The spot nearest `at` on `surface` where a panel of `size` goes in and
## meets none of `taken`, or {}: along u in steps of its width and a gap
## either way (as RoomPieces.copy_placement does) at `at`'s height, and with
## `rows`, then in rows its height and a gap above and below, nearest first.
static func _free_spot(ctx: Dictionary, surface: String, at: Vector2, size: String, taken: Array[AABB], rows: bool = false) -> Dictionary:
	var first := _spot(ctx, surface, at, size, false)
	var extent := RoomGeometry.surface_size(ctx["env"], surface)
	var dims := AcousticPanel.panel_size(first)
	# Rows a limit moves onto one already searched (above a stage) are skipped.
	var searched := {}
	var j := 0
	while true:
		var on_surface := false
		for v: float in _steps(first["v"], j, dims.y, extent.y):
			on_surface = true
			var row := first if j == 0 else _spot(ctx, surface, Vector2(first["u"], v), size, false)
			if searched.has(row["v"]):
				continue
			searched[row["v"]] = true
			var k := 0
			while true:
				var in_row := false
				for u: float in _steps(row["u"], k, dims.x, extent.x):
					in_row = true
					var spot := row if k == 0 else _spot(ctx, surface, Vector2(u, row["v"]), size, false)
					var piece := _piece(ctx["env"], spot)
					if not _meets(taken, piece["box"]) and not _blocked(ctx, piece):
						return spot
				if not in_row:
					break
				k += 1
		if not rows or not on_surface:
			return {}
		j += 1
	return {}


## The centres `k` steps (a panel's `length` and a gap) either side of `c`
## that keep the panel inside 0..`extent`: [c] for step 0.
static func _steps(c: float, k: int, length: float, extent: float) -> Array[float]:
	if k == 0:
		return [c]
	var out: Array[float] = []
	var step := length + RoomPieces.COPY_GAP
	for x: float in [c + k * step, c - k * step]:
		if x - length * 0.5 >= -1e-9 and x + length * 0.5 <= extent + 1e-9:
			out.append(x)
	return out


## The groups of first bounce points on `surface`, as boxes in (u, v).
## Worked in the surface's frame, where the plane is z = 0 and a point's x
## and y are its u and v. There RoomAcoustics.bounce_point comes down to a
## few sums, written out as it runs for every source, listener and surface.
static func _groups(env: Dictionary, surface: String, model: Dictionary) -> Array[Rect2]:
	var to_surface := RoomGeometry.surface_frame(env, surface).affine_inverse()
	var extent := RoomGeometry.surface_size(env, surface)
	var sources := to_surface * (model["sources"] as PackedVector3Array)
	var listeners := PackedVector3Array()
	for listener in model["listeners"]:
		listeners.append(to_surface * (listener["pos"] as Vector3))
	var points: Array[Vector2] = []
	for s in sources:
		for l in listeners:
			if s.z < 0.0 or l.z < 0.0 or is_zero_approx(s.z + l.z):
				continue
			var t := s.z / (s.z + l.z)
			var u := s.x + (l.x - s.x) * t
			var v := s.y + (l.y - s.y) * t
			if u >= 0.0 and v >= 0.0 and u <= extent.x and v <= extent.y:
				points.append(Vector2(u, v))
	points.sort()
	var boxes: Array[Rect2] = []
	for p in points:
		var joined := false
		for i in boxes.size():
			var grown := boxes[i].expand(p)
			if grown.size.x <= SPOT_GROUP + 1e-9 and grown.size.y <= SPOT_GROUP + 1e-9:
				boxes[i] = grown
				joined = true
				break
		if not joined:
			boxes.append(Rect2(p, Vector2.ZERO))
	return boxes


## [size, turned] of the smallest panel (AcousticPanel.SIZES) covering
## `need` (across, up), or the biggest.
static func _panel_for(need: Vector2) -> Array:
	for id in AcousticPanel.SIZES:
		var s: Vector2 = AcousticPanel.SIZES[id] / 100.0
		if need.x <= s.x + 1e-9 and need.y <= s.y + 1e-9:
			return [id, false]
		if need.x <= s.y + 1e-9 and need.y <= s.x + 1e-9:
			return [id, true]
	return [BIG_PANEL, false]


## A spot: a panel of `size` centred as near `at` as it fits on `surface`,
## and how much it cuts the middle-band ringing (s): the panel's area of the
## surface's pair takes the panel's absorption instead of the material's.
## The cut depends on the surface and the size only, so each is worked once.
static func _spot(ctx: Dictionary, surface: String, at: Vector2, size: String, turned: bool) -> Dictionary:
	var env: Dictionary = ctx["env"]
	var spot := {"surface": surface, "u": 0.0, "v": 0.0, "size": size, "turned": turned, "cut": 0.0}
	var dims := AcousticPanel.panel_size(spot)
	var uv := RoomRules.clamp_panel(env, surface, dims, at)
	spot["u"] = uv.x
	spot["v"] = uv.y
	var cuts: Dictionary = ctx["cuts"]
	var key := surface + "|" + size
	if not cuts.has(key):
		var bare := AcousticMaterials.alpha(env["room"]["materials"][surface])
		var panel: Array = AcousticMaterials.PANEL[PANEL_THICKNESS]
		var pair: int = PAIR_OF[surface]
		var with_panel := 0.0
		for band in [2, 3]:
			var pairs: Array = ctx["bands"][band].duplicate()
			pairs[pair] = {"area": pairs[pair]["area"], "absorption": float(pairs[pair]["absorption"]) + dims.x * dims.y * (panel[band] - bare[band])}
			with_panel += RoomAcoustics.arau_puchades(ctx["model"]["volume"], pairs, AcousticMaterials.air_m(band))
		cuts[key] = float(ctx["mid_raw"]) - with_panel * 0.5
	spot["cut"] = cuts[key]
	return spot


## Whether one of `panels` (rectangles on the spot's surface) covers half
## the spot's panel or more.
static func _covered(panels: Array, spot: Dictionary) -> bool:
	var dims := AcousticPanel.panel_size(spot)
	var rect := Rect2(Vector2(spot["u"], spot["v"]) - dims * 0.5, dims)
	for other in panels:
		if rect.intersection(other).get_area() >= rect.get_area() * 0.5 - 1e-9:
			return true
	return false


static func _panel_type(surface: String) -> String:
	return "ceiling_panel" if surface == "ceiling" else "wall_panel"


static func _panel_params(spot: Dictionary) -> Dictionary:
	return {"size": spot["size"], "turned": spot["turned"], "thickness": PANEL_THICKNESS}


## The try_add spec that hangs the spot's panel.
static func _panel_spec(spot: Dictionary) -> Dictionary:
	return {"type": _panel_type(spot["surface"]), "params": _panel_params(spot),
		"placement": KitDoc.surface_placement(spot["surface"], spot["u"], spot["v"])}


## "Panel on the left wall, 1.2 m from the back corner: ..." or "Ceiling
## panel 1.5 m from the back wall: ...", measured from the nearer end.
static func _panel_text(env: Dictionary, spot: Dictionary, units: String, stage: bool) -> String:
	var to := "the audience" if stage else "your ears"
	var surface: String = spot["surface"]
	var extent := RoomGeometry.surface_size(env, surface)
	if surface == "ceiling":
		var from_back := extent.y - float(spot["v"])
		var back := from_back <= float(spot["v"])
		return "Ceiling panel %s from the %s wall: stops the first bounce to %s" % [
			Units.format_distance(from_back if back else float(spot["v"]), units), "back" if back else "front", to]
	var u := float(spot["u"])
	var first := u <= extent.x - u
	return "Panel on the %s wall, %s from the %s corner: stops the first bounce to %s" % [
		surface, Units.format_distance(u if first else extent.x - u, units), WALL_ENDS[surface][0 if first else 1], to]


## A panel at the drummer's ear height that stops `echo`: on the first wall
## of a flutter at the point nearest the drummer, on the ceiling above them,
## or for a slap-back, a big one on the front wall at x = 0. When that place
## is taken it slides along the surface to the nearest free one, and joins
## `taken`; with none free there is no tip ({}).
static func _echo_tip(ctx: Dictionary, echo: Dictionary, drummer: Vector3, taken: Array[AABB]) -> Dictionary:
	var env: Dictionary = ctx["env"]
	var surfaces: PackedStringArray = echo["surfaces"]
	var spot: Dictionary
	var text: String
	if echo["kind"] == "slap":
		spot = _free_spot(ctx, "front", RoomGeometry.surface_uv(env, "front", Vector3(0.0, drummer.y, 0.0)), BIG_PANEL, taken)
		text = "Slap-back from the front wall: panels at ear height on it stop the echo"
	elif surfaces[0] == "floor":
		spot = _free_spot(ctx, "ceiling", RoomGeometry.surface_uv(env, "ceiling", drummer), ECHO_PANEL, taken)
		text = "Flutter echo between the floor and the ceiling: a panel on the ceiling above you stops it"
	else:
		var wall := surfaces[0]
		spot = _free_spot(ctx, wall, Vector2(RoomGeometry.surface_uv(env, wall, drummer).x, drummer.y), ECHO_PANEL, taken)
		text = "Flutter echo between the %s and %s walls: a panel at ear height on the %s wall stops it" % [wall, surfaces[1], wall]
	if spot.is_empty():
		return {}
	taken.append(_piece(env, spot)["box"])
	return {"kind": "echo", "text": text, "spot": spot, "add": _panel_spec(spot)}


## A trap for each corner with no room piece in it where a trap fits, back
## corners first, naming the lowest marked booms.
static func _trap_tips(ctx: Dictionary, booms: Array) -> Array:
	var doc: Dictionary = ctx["doc"]
	var named := PackedStringArray()
	for b in booms:
		if b["marked"] and named.size() < TRAP_BOOMS and not named.has(str(b["freq"])):
			named.append(str(b["freq"]))
	var tames := "the booms at %s Hz" % _and(named) if not named.is_empty() else "the low ringing"
	var taken := {}
	for it in doc["items"]:
		if it["placement"]["kind"] == "corner":
			taken[it["placement"]["corner"]] = true
	var out := []
	for corner in RoomGeometry.CORNERS:
		if not taken.has(corner) and not _blocked(ctx, _trap_piece(ctx["env"], corner)):
			out.append({"kind": "trap", "text": "Bass trap in the %s corner: tames %s" % [corner.replace("_", " "), tames],
				"spot": {"corner": corner}, "add": {"type": "bass_trap", "params": {}, "placement": KitDoc.corner_placement(corner)}})
	return out


## "43", "43 and 86", "43, 57 and 86".
static func _and(words: PackedStringArray) -> String:
	if words.size() <= 1:
		return "".join(words)
	return ", ".join(words.slice(0, words.size() - 1)) + " and " + words[words.size() - 1]
