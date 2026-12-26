class_name StageSurface
## The tops pieces stand on: environment.surface, which StageRules.sync works
## out from the decks and keeps in the kit. A top is {"x0", "z0", "x1", "z1":
## its rectangle, "y": its height, "base": the height it stands on, "name":
## what warnings call it, "id": its piece ("" for the Floor's riser box),
## "stand": whether pieces stand on it}. A piece stands on the highest top
## under it, indoors and out. No nodes: it tests headless.

## Metres a point can lie past a top's edge and still be on it: a deck's
## size is single precision (an 8 ft edge is 2.43840003 m).
const EDGE := 1e-6
## The pieces that make tops, by type id: {"name", "stand", "rect":
## Callable(item) -> Rect2 on the ground, "y": Callable(item) -> its top's
## height}. A deck built for the riser is "the riser". Nothing stands on
## the stairs, the ramp, the truss, its towers or the canopy, but they are
## part of the stage's outline, so the hall grows round them too: a truss
## piece over the rectangle round its footprint, up to its top; a tower
## over all it stands on, up to its height; the canopy over the rectangle
## round its footprint, up to its ridge.
static var SOURCES := {
	"stage_deck": {"name": "the stage", "stand": true, "rect": _deck_rect, "y": _height},
	"pa_wing": {"name": "the PA wing", "stand": true, "rect": _top_rect, "y": _height},
	"loading_dock": {"name": "the loading dock", "stand": true, "rect": _top_rect, "y": _height},
	"stage_stairs": {"name": "the stairs", "stand": false, "rect": _stairs_rect, "y": _height},
	"loading_ramp": {"name": "the ramp", "stand": false, "rect": _ramp_rect, "y": _height},
	"box_truss": {"name": "the truss", "stand": false, "rect": _truss_rect, "y": _truss_top},
	"truss_corner": {"name": "the truss", "stand": false, "rect": _truss_rect, "y": _truss_top},
	"truss_tower": {"name": "the truss", "stand": false, "rect": _tower_rect, "y": _height},
	"roof_canopy": {"name": "the canopy", "stand": false, "rect": _canopy_rect, "y": _canopy_top},
}
## Metres on a side of a cell of the index top_at looks in (a full deck's
## length), and where the cells start, off the deck grids so a deck's edge
## seldom lies on a cell's.
const _CELL := 2.0
const _CELL_AT := 0.37
## The surface the index was made for (a surface is never changed in place:
## sync writes a new one), and the index: {"cells": {Vector2i: top indices,
## highest first}, "size"}.
static var _indexed: Array = []
static var _index := {}
## The surface the outlines were worked out for, its size then, and its
## outlines by the names asked for: the hall, its panels and the sound ask
## for them again and again.
static var _outlined: Array = []
static var _outlined_size := -1
static var _outlines := {}


## The tops of `doc`'s setting. In Floor the riser, when it is on, is one top
## standing on the ground. On a stage every piece of SOURCES on the floor is
## one, in item order; the riser is its decks.
static func tops(doc: Dictionary) -> Array[Dictionary]:
	var env: Dictionary = doc["environment"]
	var out: Array[Dictionary] = []
	if not Setting.has_stage(env):
		var riser: Dictionary = env["riser"]
		if riser["enabled"]:
			var x := float(riser["x"])
			var z := float(riser["z"])
			var w := float(riser["width"]) * 0.5
			var d := float(riser["depth"]) * 0.5
			out.append(_top(x - w, z - d, x + w, z + d, float(riser["height"]), 0.0, "the riser", "", true))
		return out
	for it: Dictionary in doc["items"]:
		var src: Dictionary = SOURCES.get(it["type"], {})
		if src.is_empty() or it["placement"]["kind"] != "floor":
			continue
		var r := rect_of(it)
		var name: String = "the riser" if it.get("built", "") == "riser" else src["name"]
		out.append(_top(r.position.x, r.position.y, r.end.x, r.end.y, top_of(it),
			float(it["params"].get("base", 0.0)), name, it["id"], src["stand"]))
	return out


## The top (x, z) of `it`, a piece of SOURCES on the floor: its "rect".
static func rect_of(it: Dictionary) -> Rect2:
	match it["type"]:
		"stage_deck":
			return _deck_rect(it)
		"pa_wing", "loading_dock":
			return _top_rect(it)
	return (SOURCES[it["type"]]["rect"] as Callable).call(it)


## The height of the top of `it`, a piece of SOURCES on the floor: its "y".
static func top_of(it: Dictionary) -> float:
	match it["type"]:
		"stage_deck", "pa_wing", "loading_dock":
			return _height(it)
	return (SOURCES[it["type"]]["y"] as Callable).call(it)


## The highest standing top of `env`'s surface with (x, z) on it, or {}.
static func top_at(env: Dictionary, x: float, z: float) -> Dictionary:
	var surface: Array = env["surface"]
	var i := _highest(surface, x, z, INF)
	return surface[i] if i >= 0 else {}


## The height something with its top at `top` stands on at (x, z): the
## highest standing top of `surface` there lower than `top` by at least a
## deck's thickness (StageDecks.THICKNESS), else the ground, 0. With no
## `top`, the highest there is.
static func under(surface: Array, x: float, z: float, top: float = INF) -> float:
	# A whole micrometre's slack: a 0.1 m riser on a 0.6 m stage is 0.7 high.
	var i := _highest(surface, x, z, top - StageDecks.THICKNESS + EDGE)
	return float(surface[i]["y"]) if i >= 0 else 0.0


## The bounds of `env`'s tops (only those named in `names`, when it isn't
## empty) across X and Z, from the ground up to the highest of them;
## AABB() when there are none.
static func outline(env: Dictionary, names: Array = []) -> AABB:
	var surface: Array = env["surface"]
	if not is_same(surface, _outlined) or _outlined_size != surface.size():
		_outlined = surface
		_outlined_size = surface.size()
		_outlines = {}
	var key := str(names)
	if _outlines.has(key):
		return _outlines[key]
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	var y := 0.0
	var any := false
	for top: Dictionary in surface:
		if not names.is_empty() and not names.has(top["name"]):
			continue
		any = true
		lo = lo.min(Vector2(top["x0"], top["z0"]))
		hi = hi.max(Vector2(top["x1"], top["z1"]))
		y = maxf(y, float(top["y"]))
	var box := AABB(Vector3(lo.x, 0.0, lo.y), Vector3(hi.x - lo.x, y, hi.y - lo.y)) if any else AABB()
	_outlines[key] = box
	return box


## Whether (x, z) is on `top`, edges included.
static func contains(top: Dictionary, x: float, z: float) -> bool:
	return x >= float(top["x0"]) - EDGE and x <= float(top["x1"]) + EDGE \
		and z >= float(top["z0"]) - EDGE and z <= float(top["z1"]) + EDGE


static func _top(x0: float, z0: float, x1: float, z1: float, y: float, base: float, name: String, id: String, stand: bool) -> Dictionary:
	return {"x0": x0, "z0": z0, "x1": x1, "z1": z1, "y": y, "base": base, "name": name, "id": id, "stand": stand}


static func _deck_rect(it: Dictionary) -> Rect2:
	return _turned(it, StageDecks.size_of(it["params"]["size"]))


## A PA wing's or the loading dock's top: its width × depth (the dock's
## plate is a bridge to the truck, not a top).
static func _top_rect(it: Dictionary) -> Rect2:
	return _turned(it, Vector2(float(it["params"]["width"]), float(it["params"]["depth"])))


static func _stairs_rect(it: Dictionary) -> Rect2:
	return _turned(it, Vector2(float(it["params"]["width"]), StageStairs.run(float(it["params"]["height"]))))


static func _ramp_rect(it: Dictionary) -> Rect2:
	return _turned(it, Vector2(float(it["params"]["width"]), LoadingRamp.run(float(it["params"]["height"]))))


## The rectangle a piece `size` (along its own X × Z) covers where `it` is placed.
static func _turned(it: Dictionary, size: Vector2) -> Rect2:
	var p: Dictionary = it["placement"]
	return StageDecks.footprint(float(p["x"]), float(p["z"]), float(p["rot_y"]), size)


static func _height(it: Dictionary) -> float:
	return float(it["params"]["height"])


static func _truss_rect(it: Dictionary) -> Rect2:
	return TrussCommon.bounds(TrussCommon.corners(it, TrussCommon.size_of(it)))


static func _truss_top(it: Dictionary) -> float:
	return float(it["params"]["trim"]) + TrussCommon.SIZE


static func _tower_rect(it: Dictionary) -> Rect2:
	return TrussTower.reach(it)


static func _canopy_rect(it: Dictionary) -> Rect2:
	return TrussCommon.bounds(RoofCanopy.footprint(it))


static func _canopy_top(it: Dictionary) -> float:
	return RoofCanopy.top(it["params"])


## The standing tops of `surface` in the cells of the index top_at looks in
## that `r` (x, z) meets: every standing top reaching into `r` or within EDGE
## of it, and some beside it; each once, in no set order.
static func standing_near(surface: Array, r: Rect2) -> Array:
	var out := []
	if surface.is_empty():
		return out
	var cells := _cells(surface)
	var seen := PackedByteArray()
	seen.resize(surface.size())
	for cx in range(_cell(r.position.x), _cell(r.end.x) + 1):
		for cz in range(_cell(r.position.y), _cell(r.end.y) + 1):
			for i: int in cells.get(Vector2i(cx, cz), []):
				if seen[i] == 0:
					seen[i] = 1
					out.append(surface[i])
	return out


## The index in `surface` of the highest standing top with (x, z) on it
## whose height is at most `limit`, or -1.
static func _highest(surface: Array, x: float, z: float, limit: float) -> int:
	if surface.is_empty():
		return -1
	for i: int in _cells(surface).get(Vector2i(_cell(x), _cell(z)), []):
		var top: Dictionary = surface[i]
		if float(top["y"]) <= limit and contains(top, x, z):
			return i
	return -1


## `surface`'s standing tops by the cells they cover (with EDGE round them),
## each cell's highest first: worked out once for each surface.
static func _cells(surface: Array) -> Dictionary:
	if is_same(surface, _indexed) and _index.get("size", -1) == surface.size():
		return _index["cells"]
	# Highest first, in surface order within a height: by level, as there are
	# only a few heights.
	var levels := {}
	for i in surface.size():
		var top: Dictionary = surface[i]
		if top["stand"]:
			(levels.get_or_add(float(top["y"]), []) as Array).append(i)
	var ys := levels.keys()
	ys.sort()
	ys.reverse()
	var cells := {}
	for y: float in ys:
		for i: int in levels[y]:
			var top: Dictionary = surface[i]
			for cx in range(_cell(float(top["x0"]) - EDGE), _cell(float(top["x1"]) + EDGE) + 1):
				for cz in range(_cell(float(top["z0"]) - EDGE), _cell(float(top["z1"]) + EDGE) + 1):
					(cells.get_or_add(Vector2i(cx, cz), []) as Array).append(i)
	_indexed = surface
	_index = {"cells": cells, "size": surface.size()}
	return cells


static func _cell(v: float) -> int:
	return floori((v - _CELL_AT) / _CELL)
