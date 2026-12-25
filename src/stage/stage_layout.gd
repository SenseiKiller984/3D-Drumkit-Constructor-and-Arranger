class_name StageLayout
## What Built for you lays out from the stage's and the riser's settings: the
## pieces as item specs ({"type", "params", "placement", "built"}), for
## StageRules.relay to put in the kit. No nodes: it tests headless.

## The riser decks' top.
const RISER_TOP := "carpet"
## Metres on a side of a PA wing Built for you lays out.
const WING := 2.0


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
## stage's height with the stage's top, standing on the ground, then the
## pieces its switches turn on, in this order (with W, D the stage's width
## and depth, -Z the audience and stage left -X):
## - the stairs: against the left edge, centred D / 4 back, facing in; or,
##   when the left PA wing would be in their way, on the back edge centred
##   W / 4 left of centre, facing in;
## - the loading ramp: on the back edge, centred W / 4 right of centre,
##   facing in;
## - two PA wings, WING on a side at the stage's height with its top,
##   against the side edges, their fronts flush with the stage's.
## None in Floor.
static func stage_specs(env: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not Setting.has_stage(env):
		return out
	var stage: Dictionary = env["stage"]
	var w := float(stage["width"])
	var d := float(stage["depth"])
	var h := float(stage["height"])
	var params := {"height": h, "top": stage["top"], "base": 0.0}
	for g in grid(w, d, env["deck_set"]):
		out.append(_spec(g, 0.0, 0.0, params, "stage"))
	if stage["stairs"]:
		var run := StageStairs.run(h)
		var across: float = PartRegistry.get_type("stage_stairs").param("width").default_value
		var at := KitDoc.floor_placement(-w * 0.5 - run * 0.5, d * 0.25, 90.0)
		var left_wing := Rect2(-w * 0.5 - WING, -d * 0.5, WING, WING)
		if stage["wings"] and Rect2(-w * 0.5 - run, d * 0.25 - across * 0.5, run, across).intersects(left_wing):
			at = KitDoc.floor_placement(-w * 0.25, d * 0.5 + run * 0.5, 180.0)
		out.append({"type": "stage_stairs", "params": {"height": h}, "placement": at, "built": "stage"})
	if stage["ramp"]:
		var at := KitDoc.floor_placement(w * 0.25, d * 0.5 + LoadingRamp.run(h) * 0.5, 180.0)
		out.append({"type": "loading_ramp", "params": {"height": h}, "placement": at, "built": "stage"})
	if stage["wings"]:
		for side in [-1.0, 1.0]:
			var at := KitDoc.floor_placement(side * (w * 0.5 + WING * 0.5), -d * 0.5 + WING * 0.5)
			out.append({"type": "pa_wing", "params": {"width": WING, "depth": WING, "height": h, "top": stage["top"]}, "placement": at, "built": "stage"})
	return out


## The riser's decks on a stage, laid out the same way over the riser's
## rectangle, all at one height: `base`, what the riser stands on
## (StageRules.relay works it out from the stage under it), plus the riser's
## height, with a carpet top. None in Floor, where the riser is a plain box,
## nor when it is off.
static func riser_specs(env: Dictionary, base: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var riser: Dictionary = env["riser"]
	if not Setting.has_stage(env) or not riser["enabled"]:
		return out
	# A whole micrometre, so a leg is never a hair short of a leg rule's length.
	var height := roundf((base + float(riser["height"])) * 1e6) / 1e6
	var params := {"height": height, "top": RISER_TOP, "base": base}
	for d in grid(float(riser["width"]), float(riser["depth"]), env["deck_set"]):
		out.append(_spec(d, float(riser["x"]), float(riser["z"]), params, "riser"))
	return out


## A deck of the grid `d`, moved by (dx, dz), as an item spec.
static func _spec(d: Dictionary, dx: float, dz: float, params: Dictionary, built: String) -> Dictionary:
	var p := params.duplicate()
	p["size"] = d["size"]
	return {"type": "stage_deck", "params": p, "placement": KitDoc.floor_placement(dx + d["x"], dz + d["z"], d["rot_y"]), "built": built}
