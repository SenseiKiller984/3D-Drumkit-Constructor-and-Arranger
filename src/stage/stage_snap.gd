class_name StageSnap
## Where a stage piece goes when it is placed by the decks:
## - a deck turns to the nearest quarter turn, and its edges go to the
##   nearest edges of the other decks within DECK_REACH, on X and on Z apart;
## - stairs, the loading ramp and the loading dock meet the nearest free
##   edge with their local +Z end, facing in, and a PA wing's side goes
##   flush with one;
## - a box truss's or a corner's end face goes flush against the nearest
##   free face of other truss, or of a tower's sleeve, within TRUSS_REACH.
## A free edge is a run along one line of the sides of standing tops
## (environment.surface) of one height, with the ground beyond it: a join
## between two decks is no edge, and an edge runs on across the joins along
## it. A piece slides along its edge only as far as the edge's free run
## goes. No nodes: it tests headless.

## Metres a piece's footprint can be from a free edge and still go to it.
const REACH := 0.5
## Metres past an edge where the ground is looked for.
const BEYOND := 0.01
## Metres a deck's edge can be from another deck's and still go to it.
const DECK_REACH := 0.15
## Metres (on X, Z) a truss piece's end face can be from a free face and
## still go to it.
const TRUSS_REACH := 0.3
## The pieces that meet an edge with their local +Z end, facing in.
const FACING := ["stage_stairs", "loading_ramp", "loading_dock"]
## Of those, the ones that climb to the deck: they take its top as `height`.
const CLIMBING := ["stage_stairs", "loading_ramp"]
## The outward normals of a top's four sides, on (X, Z).
const SIDES := [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)]


## Whether pieces of `type_id` go where snap puts them: decks, the pieces
## that go to a deck's edge, and truss pieces.
static func snaps(type_id: String) -> bool:
	return type_id == "stage_deck" or type_id == "pa_wing" or FACING.has(type_id) or TrussCommon.PIECES.has(type_id)


## Where `item` goes when placed at (x, z) turned `rot_y` in `doc`:
## {"x", "z", "rot_y", "params"}.
## - A deck: turned to the nearest quarter turn, then moved on X so the
##   nearest pair of its edge and another deck's edge (within DECK_REACH)
##   meet, and the same on Z.
## - Stairs, ramp and dock whose footprint is within REACH of a free edge:
##   their +Z end flush against the nearest (by the point (x, z)), facing
##   in, slid along it to (x, z) as far as its free run lets the whole
##   piece go. Stairs and ramp take that top's height; the dock keeps its
##   own.
## - A PA wing within REACH of one: turned to the nearest quarter turn, its
##   side facing the edge flush with it, slid along it the same way.
## - A box truss or a corner: by its end faces (_truss).
## - Anything else, or nothing in reach, as given.
## Of two edges as near, the one whose free run holds the piece wins, then
## the one whose line is nearer (x, z).
##
## `reach`: metres a piece can be from a free edge and still go to it.
static func snap(doc: Dictionary, item: Dictionary, x: float, z: float, rot_y: float, reach: float = REACH) -> Dictionary:
	var out := {"x": x, "z": z, "rot_y": rot_y, "params": (item["params"] as Dictionary).duplicate(true)}
	var type_id: String = item["type"]
	if type_id == "stage_deck":
		return _deck(doc, item, out)
	if TrussCommon.PIECES.has(type_id):
		return _truss(doc, item, out)
	if not snaps(type_id):
		return out
	var rect_of: Callable = StageSurface.SOURCES[type_id]["rect"]
	var at := func(r: float) -> Rect2:
		return rect_of.call({"params": out["params"], "placement": KitDoc.floor_placement(0, 0, r)})
	var here: Rect2 = rect_of.call({"params": item["params"], "placement": KitDoc.floor_placement(x, z, rot_y)})
	var facing := FACING.has(type_id)
	var quarter := roundf(rot_y / 90.0) * 90.0
	# Its length along an edge with outward normal n: a facing piece's own X
	# (its width); a wing's side as it lies, turned to the quarter.
	var unturned: Rect2 = at.call(0.0)
	var turned: Rect2 = at.call(quarter)
	var along := func(n: Vector2) -> float:
		if facing:
			return unturned.size.x
		return turned.size.y if n.x != 0.0 else turned.size.x
	var run := _nearest(_runs(_standing(doc, item.get("id", "")), here, reach), Vector2(x, z), along)
	if run.is_empty():
		return out
	var n: Vector2 = run["n"]
	var depth: float
	if facing:
		# Turned so local +Z, (sin, cos) of rot_y on (X, Z), points in: -n.
		out["rot_y"] = (90.0 if n.x < 0.0 else -90.0) if n.x != 0.0 else (180.0 if n.y > 0.0 else 0.0)
		if CLIMBING.has(type_id):
			var params: Dictionary = out["params"]
			params["height"] = float(run["y"])
			out["params"] = ParamDef.sanitize(PartRegistry.get_type(type_id).params, params, doc.get("free_mode", false))
		# From its +Z end to its centre: half its length along its own Z.
		depth = (at.call(0.0) as Rect2).size.y * 0.5
	else:
		out["rot_y"] = quarter
		depth = (turned.size.x if n.x != 0.0 else turned.size.y) * 0.5
	var line: float = run["line"]
	if n.x != 0.0:
		out["x"] = line + n.x * depth
		out["z"] = _slide(z, run, along.call(n))
	else:
		out["z"] = line + n.y * depth
		out["x"] = _slide(x, run, along.call(n))
	return out


## Where `item` may go when a catalog click adds it at (x, z), the view's
## centre, turned `rot_y`: each a snap result, to try in order (the store's
## checks decide: DropPlan.click_specs).
## - A deck: there, then edge to edge beside the outline of the decks at its
##   level (StageRules.at_level), past its +X, -X, +Z and -Z sides
##   (StageDecks.beside); each snapped.
## - Stairs, a ramp, a dock or a PA wing: at the nearest free edge, however
##   far.
## - Anything else: as snap has it.
static func click_spots(doc: Dictionary, item: Dictionary, x: float, z: float, rot_y: float) -> Array[Dictionary]:
	var type_id: String = item["type"]
	if FACING.has(type_id) or type_id == "pa_wing":
		return [snap(doc, item, x, z, rot_y, INF)]
	var out: Array[Dictionary] = [snap(doc, item, x, z, rot_y)]
	if type_id != "stage_deck":
		return out
	var quarter := roundf(rot_y / 90.0) * 90.0
	var deck := {"type": type_id, "params": item["params"], "placement": KitDoc.floor_placement(x, z, quarter)}
	var outline := Rect2()
	var any := false
	for it: Dictionary in doc["items"]:
		if it["type"] == "stage_deck" and it["placement"]["kind"] == "floor" and it["id"] != item.get("id", "") \
				and StageRules.at_level(it, deck):
			outline = outline.merge(StageDecks.footprint_of(it)) if any else StageDecks.footprint_of(it)
			any = true
	if any:
		for at in StageDecks.beside(outline, StageDecks.footprint_of(deck).size, Vector2(x, z)):
			out.append(snap(doc, item, at.x, at.y, quarter))
	return out


## A deck at `out`'s spot: turned to the nearest quarter turn, then each way
## (X, Z) moved by the smallest step, at most DECK_REACH, that puts one of its
## edges on an edge of another deck in reach.
static func _deck(doc: Dictionary, item: Dictionary, out: Dictionary) -> Dictionary:
	out["rot_y"] = roundf(float(out["rot_y"]) / 90.0) * 90.0
	var here := StageDecks.footprint(out["x"], out["z"], out["rot_y"], StageDecks.size_of(item["params"]["size"]))
	var own: String = item.get("id", "")
	var step := [INF, INF]
	for it: Dictionary in doc["items"]:
		if it["type"] != "stage_deck" or it["placement"]["kind"] != "floor" or (own != "" and it["id"] == own):
			continue
		var p: Dictionary = it["placement"]
		var there := StageDecks.footprint(float(p["x"]), float(p["z"]), float(p["rot_y"]), StageDecks.size_of(it["params"]["size"]))
		if _gap(here, there) > DECK_REACH + StageSurface.EDGE:
			continue
		for axis in 2:
			for mine: float in [here.position[axis], here.end[axis]]:
				for theirs: float in [there.position[axis], there.end[axis]]:
					var d := theirs - mine
					if absf(d) <= DECK_REACH + StageSurface.EDGE and absf(d) < absf(step[axis]):
						step[axis] = d
	if step[0] != INF:
		out["x"] = float(out["x"]) + step[0]
	if step[1] != INF:
		out["z"] = float(out["z"]) + step[1]
	return out


## A truss piece at `out`'s spot: of its end faces (TrussCommon.faces) and
## the free faces of `doc` (TrussCommon.free_faces), the nearest pair within
## TRUSS_REACH on (X, Z) meet flush, the piece turned to face the other. A
## box truss is the same either way round: of the two turns, the nearer
## the one it was put at. Against a truss piece it takes that piece's trim.
## Against a tower's sleeve it keeps its own, and the sleeve follows it
## (StageRules.sync); but a sleeve already carrying a truss carries one
## beam, at its height. Nothing in reach: `out` as given.
static func _truss(doc: Dictionary, item: Dictionary, out: Dictionary) -> Dictionary:
	var here := {"type": item["type"], "params": out["params"], "placement": KitDoc.floor_placement(out["x"], out["z"], out["rot_y"])}
	var targets := TrussCommon.free_faces(doc, item.get("id", ""))
	var mine := {}
	var there := {}
	var best := TRUSS_REACH + StageSurface.EDGE
	for a in TrussCommon.faces(here):
		for b in targets:
			var d := (a["at"] as Vector2).distance_to(b["at"])
			if d < best:
				best = d
				mine = a
				there = b
	if there.is_empty():
		return out
	var rot := TrussCommon.heading(-(there["out"] as Vector2)) - TrussCommon.heading(mine["normal"])
	if item["type"] == "box_truss" and _turn_gap(rot + 180.0, out["rot_y"]) < _turn_gap(rot, out["rot_y"]) - StageSurface.EDGE:
		# Its other end meets the face then: the same spot, turned round.
		rot += 180.0
		mine = {"offset": -(mine["offset"] as Vector2)}
	# In (-180, 180].
	rot = -wrapf(-rot, -180.0, 180.0)
	var at: Vector2 = (there["at"] as Vector2) - TrussCommon.turn(mine["offset"], rot)
	out["x"] = at.x
	out["z"] = at.y
	out["rot_y"] = rot
	var other: Dictionary = there["item"]
	var trim := -1.0
	if not there.get("sleeve", false):
		trim = float(other["params"]["trim"])
	elif float(other["params"].get("sleeve", 0.0)) > 0.0:
		trim = float(other["params"]["sleeve"])
	if trim >= 0.0:
		var params: Dictionary = out["params"]
		params["trim"] = trim
		out["params"] = ParamDef.sanitize(PartRegistry.get_type(item["type"]).params, params, doc.get("free_mode", false))
	return out


## Degrees between turns `a` and `b`, the short way round.
static func _turn_gap(a: float, b: float) -> float:
	return absf(wrapf(a - b, -180.0, 180.0))


## The standing tops of `doc`'s surface, but `own_id`'s.
static func _standing(doc: Dictionary, own_id: String) -> Array:
	return (doc["environment"].get("surface", []) as Array).filter(func(top: Dictionary) -> bool:
		return top["stand"] and (own_id == "" or top["id"] != own_id))


## The free runs of `tops` within `reach` of `here`, on the lines of the
## sides in reach: each {"n": the outward normal on (X, Z), "line": the
## line's X (n along X) or Z, "y": the height of its tops, "lo", "hi": its
## ends along the line}.
static func _runs(tops: Array, here: Rect2, reach: float) -> Array[Dictionary]:
	var lines: Array[Dictionary] = []
	var out: Array[Dictionary] = []
	for top: Dictionary in tops:
		var x0 := float(top["x0"])
		var z0 := float(top["z0"])
		if _gap(here, Rect2(x0, z0, float(top["x1"]) - x0, float(top["z1"]) - z0)) > reach + StageSurface.EDGE:
			continue
		var y := float(top["y"])
		for n: Vector2 in SIDES:
			var side := _side(top, n)
			if _gap(here, _on_line(n, side[0], side[1], side[2])) > reach + StageSurface.EDGE:
				continue
			if lines.any(func(l: Dictionary) -> bool:
					return l["n"] == n and absf(float(l["line"]) - side[0]) <= StageSurface.EDGE and absf(float(l["y"]) - y) <= StageSurface.EDGE):
				continue
			lines.append({"n": n, "line": side[0], "y": y})
			for run in _free(tops, n, side[0], y):
				if _gap(here, _on_line(n, run["line"], run["lo"], run["hi"])) <= reach + StageSurface.EDGE:
					out.append(run)
	return out


## The free runs along `line`: the sides facing `n` of the tops of `tops` at
## height `y` on it, joined end to end, less where a top is just beyond the
## line (BEYOND), at any height.
static func _free(tops: Array, n: Vector2, line: float, y: float) -> Array[Dictionary]:
	var sides: Array = []
	var cut: Array = []
	var beyond := line + (n.x + n.y) * BEYOND
	for top: Dictionary in tops:
		var side := _side(top, n)
		if absf(side[0] - line) <= StageSurface.EDGE and absf(float(top["y"]) - y) <= StageSurface.EDGE:
			sides.append([side[1], side[2]])
		# Its extent across the line.
		var lo := float(top["x0"] if n.x != 0.0 else top["z0"])
		var hi := float(top["x1"] if n.x != 0.0 else top["z1"])
		if beyond >= lo - StageSurface.EDGE and beyond <= hi + StageSurface.EDGE:
			cut.append([side[1], side[2]])
	cut = _joined(cut)
	var out: Array[Dictionary] = []
	for span: Array in _joined(sides):
		var lo: float = span[0]
		for c: Array in cut:
			if c[1] <= lo or c[0] >= span[1]:
				continue
			if c[0] - lo > StageSurface.EDGE:
				out.append({"n": n, "line": line, "y": y, "lo": lo, "hi": c[0]})
			lo = maxf(lo, c[1])
		if span[1] - lo > StageSurface.EDGE:
			out.append({"n": n, "line": line, "y": y, "lo": lo, "hi": span[1]})
	return out


## Spans [lo, hi] joined where they meet or overlap, in order.
static func _joined(spans: Array) -> Array:
	spans.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var out: Array = []
	for s: Array in spans:
		if not out.is_empty() and s[0] <= out[-1][1] + StageSurface.EDGE:
			out[-1][1] = maxf(out[-1][1], s[1])
		else:
			out.append([s[0], s[1]])
	return out


## The run of `runs` nearest `at`: by the distance from `at` to it; of runs
## as near, one at least `along.call(n)` long (it holds the piece), then the
## one whose line is nearer `at`. {} when there are none.
static func _nearest(runs: Array[Dictionary], at: Vector2, along: Callable) -> Dictionary:
	var best := {}
	var best_d := INF
	var best_holds := false
	var best_off := INF
	for run in runs:
		var n: Vector2 = run["n"]
		var on := float(at.y if n.x != 0.0 else at.x)
		var off := absf(float(at.x if n.x != 0.0 else at.y) - float(run["line"]))
		var slip := on - clampf(on, run["lo"], run["hi"])
		var d := sqrt(slip * slip + off * off)
		var holds: bool = float(run["hi"]) - float(run["lo"]) >= float(along.call(n)) - StageSurface.EDGE
		var better := d < best_d - StageSurface.EDGE
		if not better and absf(d - best_d) <= StageSurface.EDGE:
			better = (holds and not best_holds) or (holds == best_holds and off < best_off - StageSurface.EDGE)
		if better:
			best = run
			best_d = d
			best_holds = holds
			best_off = off
	return best


## Where along `run` the centre of a piece `length` long goes for `at`: at
## `at`, kept far enough in from the run's ends for the whole piece to be on
## it; in the run's middle when it is shorter than the piece.
static func _slide(at: float, run: Dictionary, length: float) -> float:
	var lo := float(run["lo"]) + length * 0.5
	var hi := float(run["hi"]) - length * 0.5
	if lo > hi:
		return (float(run["lo"]) + float(run["hi"])) * 0.5
	return clampf(at, lo, hi)


## The side of `top` facing `n`: [its line, its ends along it].
static func _side(top: Dictionary, n: Vector2) -> Array:
	if n.x != 0.0:
		return [float(top["x0"] if n.x < 0.0 else top["x1"]), float(top["z0"]), float(top["z1"])]
	return [float(top["z0"] if n.y < 0.0 else top["z1"]), float(top["x0"]), float(top["x1"])]


## The stretch from `lo` to `hi` of a line facing `n`, as a flat rectangle.
static func _on_line(n: Vector2, line: float, lo: float, hi: float) -> Rect2:
	return Rect2(line, lo, 0.0, hi - lo) if n.x != 0.0 else Rect2(lo, line, hi - lo, 0.0)


## Metres between two rectangles on (X, Z); 0 when they touch or overlap.
static func _gap(a: Rect2, b: Rect2) -> float:
	var dx := maxf(0.0, maxf(b.position.x - a.end.x, a.position.x - b.end.x))
	var dz := maxf(0.0, maxf(b.position.y - a.end.y, a.position.y - b.end.y))
	return sqrt(dx * dx + dz * dz)
