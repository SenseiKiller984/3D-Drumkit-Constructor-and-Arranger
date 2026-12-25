class_name StageLayout
## What Built for you lays out from the stage's and the riser's settings: the
## pieces as item specs ({"type", "params", "placement", "built"}), for
## StageRules.relay to put in the kit. No nodes: it tests headless.

## The riser decks' top.
const RISER_TOP := "carpet"


## The decks that tile a `width` × `depth` rectangle (whole grid steps of
## `deck_set`) centred on the origin, as crews lay them: rows one grid step
## deep from the front (-Z), every deck with no turn. Even rows (the front row
## is 0) are full decks from the left (-X), and a square at the right when the
## width is an odd number of steps; odd rows start with a square, then full
## decks, and a square at the right when it is even. So no join runs on from
## one row into the next. Each: {"size": size id, "x", "z": its centre,
## "rot_y": 0.0}.
static func grid(width: float, depth: float, deck_set: String) -> Array[Dictionary]:
	var g := StageDecks.grid(deck_set)
	var across := maxi(1, roundi(width / g))
	var rows := maxi(1, roundi(depth / g))
	var full := StageDecks.full(deck_set)
	var square := StageDecks.square(deck_set)
	var out: Array[Dictionary] = []
	for row in rows:
		# Centres from whole steps of the grid, never from summed deck sizes
		# (single precision), so imperial joins don't drift.
		var z := (row + 0.5 - rows * 0.5) * g
		var cell := 0
		if row % 2 == 1:
			out.append(_deck(square, cell, 1, across, z, g))
			cell += 1
		while cell + 2 <= across:
			out.append(_deck(full, cell, 2, across, z, g))
			cell += 2
		if cell < across:
			out.append(_deck(square, cell, 1, across, z, g))
	return out


## A deck `cells` steps wide from step `cell` of a row `across` steps wide.
static func _deck(size_id: String, cell: int, cells: int, across: int, z: float, g: float) -> Dictionary:
	return {"size": size_id, "x": (cell + cells * 0.5 - across * 0.5) * g, "z": z, "rot_y": 0.0}


## The stage Built for you lays out for the setting in use: its decks at the
## stage's height with the stage's top, standing on the ground. None in Floor.
static func stage_specs(env: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not Setting.has_stage(env):
		return out
	var stage: Dictionary = env["stage"]
	var params := {"height": float(stage["height"]), "top": stage["top"], "base": 0.0}
	for d in grid(float(stage["width"]), float(stage["depth"]), env["deck_set"]):
		out.append(_spec(d, 0.0, 0.0, params, "stage"))
	return out


## The riser's decks on a stage, laid out the same way over the riser's
## rectangle, all at one height: the riser's base plus its height, with a
## carpet top. None in Floor, where the riser is a plain box, nor when it is off.
static func riser_specs(env: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var riser: Dictionary = env["riser"]
	if not Setting.has_stage(env) or not riser["enabled"]:
		return out
	var base := riser_base(env)
	# A whole micrometre, so a leg is never a hair short of a leg rule's length.
	var height := roundf((base + float(riser["height"])) * 1e6) / 1e6
	var params := {"height": height, "top": RISER_TOP, "base": base}
	for d in grid(float(riser["width"]), float(riser["depth"]), env["deck_set"]):
		out.append(_spec(d, float(riser["x"]), float(riser["z"]), params, "riser"))
	return out


## What the riser stands on: on a stage, the stage's height when the riser's
## centre is over the stage, else the ground (as KitWorld.riser_base has it
## indoors).
static func riser_base(env: Dictionary) -> float:
	var stage: Dictionary = env["stage"]
	var riser: Dictionary = env["riser"]
	var over := absf(float(riser["x"])) <= float(stage["width"]) * 0.5 + 1e-9 \
		and absf(float(riser["z"])) <= float(stage["depth"]) * 0.5 + 1e-9
	return float(stage["height"]) if Setting.has_stage(env) and over else 0.0


## A deck of the grid `d`, moved by (dx, dz), as an item spec.
static func _spec(d: Dictionary, dx: float, dz: float, params: Dictionary, built: String) -> Dictionary:
	var p := params.duplicate()
	p["size"] = d["size"]
	return {"type": "stage_deck", "params": p, "placement": KitDoc.floor_placement(dx + d["x"], dz + d["z"], d["rot_y"]), "built": built}
