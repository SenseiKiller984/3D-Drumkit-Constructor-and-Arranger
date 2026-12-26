class_name StageLayout
## What Built for you lays out from the stage's and the riser's settings: the
## pieces as item specs ({"type", "params", "placement", "built"}), for
## StageRules.relay to put in the kit. No nodes: it tests headless.

## The riser decks' top.
const RISER_TOP := "carpet"
## Metres on a side of a PA wing Built for you lays out.
const WING := 2.0
## Metres the roof canopy reaches past the stage and its PA wings on every
## side, and its clear height, as Built for you puts it up.
const CANOPY_MARGIN := 0.6
const CANOPY_CLEAR := 6.0
## The walls Built for you hangs a scrim on, and the scrim.
const CANOPY_WALLS := ["back_wall", "left_wall", "right_wall"]
const CANOPY_SCRIM := {"kind": "mesh", "colour": "#141414"}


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
## - the stairs: at the first of their spots (stairs_spots), never through
##   the ramp or a PA wing (StageRules.relay then moves them to the first
##   one clear of the kit, if that isn't);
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
	var ramp_at := _ramp_at(w, d, h)
	if stage["stairs"]:
		out.append({"type": "stage_stairs", "params": {"height": h}, "placement": stairs_spots(env)[0], "built": "stage"})
	if stage["ramp"]:
		out.append({"type": "loading_ramp", "params": {"height": h}, "placement": ramp_at, "built": "stage"})
	if stage["wings"]:
		for side in [-1.0, 1.0]:
			var at := KitDoc.floor_placement(side * (w * 0.5 + WING * 0.5), -d * 0.5 + WING * 0.5)
			out.append({"type": "pa_wing", "params": {"width": WING, "depth": WING, "height": h, "top": stage["top"]}, "placement": at, "built": "stage"})
	return out


## Where the loading ramp goes up to a stage `w` × `d` and `h` high: on the
## back edge, centred W / 4 right of centre, facing in.
static func _ramp_at(w: float, d: float, h: float) -> Dictionary:
	return KitDoc.floor_placement(w * 0.25, d * 0.5 + LoadingRamp.run(h) * 0.5, 180.0)


## The spots Built for you can put its stairs at on `env`'s stage (Setting.
## has_stage), facing in, clear of the PA wings and the ramp when they are
## on (_stairs_at), in the order it tries them; the first is where it lays
## them out.
static func stairs_spots(env: Dictionary) -> Array[Dictionary]:
	var stage: Dictionary = env["stage"]
	var w := float(stage["width"])
	var d := float(stage["depth"])
	var h := float(stage["height"])
	var blocks: Array[Rect2] = []
	if stage["wings"]:
		for side in [-1.0, 1.0]:
			blocks.append(Rect2(side * (w * 0.5 + WING * 0.5) - WING * 0.5, -d * 0.5, WING, WING))
	if stage["ramp"]:
		blocks.append(StageSurface.SOURCES["loading_ramp"]["rect"].call({"placement": _ramp_at(w, d, h), "params": _defaults("loading_ramp", h)}))
	return _stairs_at(w, d, h, blocks)


## The spots for stairs up to a stage `w` × `d` and `h` high, facing in,
## clear of `blocks` (the footprints of the PA wings and the ramp, when they
## are on), in this order:
## - against the left edge, centred D / 4 back;
## - on the back edge, centred W / 4 left of centre;
## - on the back edge, slid along it the least way to clear the ramp, the
##   whole flight still on the edge;
## - against the right edge, centred D / 4 back;
## - last, always, on the front edge, centred W / 4 left of centre, which
##   nothing Built for you lays out is ever in the way of.
static func _stairs_at(w: float, d: float, h: float, blocks: Array[Rect2]) -> Array[Dictionary]:
	var p := _defaults("stage_stairs", h)
	var run := StageStairs.run(h)
	var across := float(p["width"])
	var back := func(x: float) -> Dictionary: return KitDoc.floor_placement(x, d * 0.5 + run * 0.5, 180.0)
	var spots: Array[Dictionary] = [KitDoc.floor_placement(-w * 0.5 - run * 0.5, d * 0.25, 90.0), back.call(-w * 0.25)]
	# Along the back edge, a flight's width off each side of whatever it hits
	# there, nearest first.
	var slid: Array[float] = []
	var first: Rect2 = StageSurface.SOURCES["stage_stairs"]["rect"].call({"placement": spots[1], "params": p})
	for b: Rect2 in blocks:
		if _clash(first, b):
			slid.append_array([b.position.x - across * 0.5, b.end.x + across * 0.5])
	slid.sort_custom(func(a: float, b: float) -> bool: return absf(a + w * 0.25) < absf(b + w * 0.25))
	for x: float in slid:
		if x - across * 0.5 >= -w * 0.5 - StageSurface.EDGE and x + across * 0.5 <= w * 0.5 + StageSurface.EDGE:
			spots.append(back.call(x))
	spots.append(KitDoc.floor_placement(w * 0.5 + run * 0.5, d * 0.25, -90.0))
	var out: Array[Dictionary] = []
	for at: Dictionary in spots:
		var r: Rect2 = StageSurface.SOURCES["stage_stairs"]["rect"].call({"placement": at, "params": p})
		if not blocks.any(func(b: Rect2) -> bool: return _clash(r, b)):
			out.append(at)
	out.append(KitDoc.floor_placement(-w * 0.25, -d * 0.5 - run * 0.5, 0.0))
	return out


## Whether footprints `a` and `b` overlap by more than a micrometre each way.
static func _clash(a: Rect2, b: Rect2) -> bool:
	return minf(a.end.x, b.end.x) - maxf(a.position.x, b.position.x) > StageSurface.EDGE \
		and minf(a.end.y, b.end.y) - maxf(a.position.y, b.position.y) > StageSurface.EDGE


## Type `type_id`'s defaults at height `h`: the params Built for you lays it
## out with.
static func _defaults(type_id: String, h: float) -> Dictionary:
	return PartRegistry.get_type(type_id).defaults().merged({"height": h}, true)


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


## The roof canopy Built for you puts up over the stage `tops`
## (StageSurface.tops): centred on the stage's and the PA wings' tops,
## covering them with CANOPY_MARGIN to spare on every side, within its own
## limits (so a 24 m canopy covers the 20 m stage with its wings exactly),
## with no turn, CANOPY_CLEAR clear.
static func canopy(tops: Array) -> Dictionary:
	var t := PartRegistry.get_type("roof_canopy")
	var box := StageSurface.outline({"surface": tops}, ["the stage", "the PA wing"])
	var c := box.get_center()
	var params := {
		"width": t.param("width").clamp_value(box.size.x + CANOPY_MARGIN * 2.0, false),
		"depth": t.param("depth").clamp_value(box.size.z + CANOPY_MARGIN * 2.0, false),
		"clear": CANOPY_CLEAR,
	}
	return {"type": "roof_canopy", "params": params, "placement": KitDoc.floor_placement(c.x, c.z), "built": "canopy"}


## The scrims Built for you hangs on canopy `canopy_id`'s walls
## (CANOPY_WALLS) but those in `open`, each CANOPY_SCRIM: the user's, not
## built.
static func canopy_scrims(canopy_id: String, open: Array[String] = []) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for wall: String in CANOPY_WALLS:
		if open.has(wall):
			continue
		out.append({"type": "scrim_wall", "params": CANOPY_SCRIM.duplicate(), "built": "",
			"placement": KitDoc.mount_placement(canopy_id, wall, 0.5, RoofCanopy.WALLS[wall])})
	return out


## The walls of `canopy` that stairs or a loading ramp of `items` (on the
## floor) come through (RoofCanopy.walls_crossed): those a scrim would
## hang across them on. None with no canopy.
static func open_walls(canopy: Dictionary, items: Array) -> Array[String]:
	var out: Array[String] = []
	if canopy.is_empty():
		return out
	for it: Dictionary in items:
		if (it["type"] == "stage_stairs" or it["type"] == "loading_ramp") and it["placement"]["kind"] == "floor":
			var r: Rect2 = (StageSurface.SOURCES[it["type"]]["rect"] as Callable).call(it)
			for wall in RoofCanopy.walls_crossed(canopy, r):
				if not out.has(wall):
					out.append(wall)
	return out
