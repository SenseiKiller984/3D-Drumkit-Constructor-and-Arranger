class_name StageChecks
## The stage's warnings, among the kit's others (KitWarnings): a piece whose
## legs stand on two levels, one half off the top it stands on, and indoors
## the rig through a ceiling lowered over it. They never block anything. No
## nodes: it tests headless.

## Metres a corner of a piece may stand higher or lower than its placement
## point and still be on one level with it.
const LEVEL_SLACK := 0.02
## How far a piece's corners are sampled toward its centre: its legs stand
## inside the rectangle round its shapes.
const CORNER_IN := 0.1
## The warning for the riser's decks not wholly on a top (riser_off), and
## the square metres of a deck that may hang past one without it.
const RISER_OFF := "The drum riser is half off the stage."
const AREA_SLACK := 1e-4


## On a stage (Setting.has_stage), a "level" warning for each floor piece
## that isn't the stage's, the room's or in the background (the rug) and
## whose legs aren't on one level, and one (RISER_OFF) for the riser's decks
## not wholly on a top (riser_off); on the indoor Stage, a "rig" warning for
## each truss piece, tower and hoist through the hall's ceiling
## (StageRig.through_ceiling). Each is {"kind", "ids": [the piece], "message"}.
## A piece stands at the height of what is under its placement point
## (KitWorld.surface_height); its legs are sampled at the four corners of
## the rectangle round its shapes (_corners):
## - a corner higher than that by more than LEVEL_SLACK: "{Subject}'s legs
##   stand on two levels.";
## - else one lower by more: "{Subject} is half off {the top it stands on}."
##   A piece on the ground has nothing to be half off.
static func check(doc: Dictionary, world: Dictionary) -> Array[Dictionary]:
	var out := levels(doc, world)
	var env: Dictionary = doc["environment"]
	if env["mode"] == "stage":
		for it: Dictionary in doc["items"]:
			if StageRig.RIG.has(it["type"]) and StageRig.through_ceiling(doc, it):
				var t := PartRegistry.get_type(it["type"])
				out.append({"kind": "rig", "ids": PackedStringArray([it["id"]]), "message": "%s goes through the ceiling." % subject(t)})
	return out


## The "level" warnings of check alone: what the app's own placing (Mic up,
## a tip's Fix) may never add, though a hand edit may.
static func levels(doc: Dictionary, world: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var env: Dictionary = doc["environment"]
	if not Setting.has_stage(env):
		return out
	var xforms: Dictionary = world["xforms"]
	for it: Dictionary in doc["items"]:
		var t := PartRegistry.get_type(it["type"])
		if t == null or it["placement"]["kind"] != "floor" or t.background or not xforms.has(it["id"]) \
				or Setting.is_stage_type(it["type"]) or RoomPieces.is_room_piece(it):
			continue
		var corners := _corners(it, t, xforms[it["id"]])
		if corners.is_empty():
			continue
		var x := float(it["placement"]["x"])
		var z := float(it["placement"]["z"])
		var stand := KitWorld.surface_height(env, x, z)
		var higher := false
		var lower := false
		for c: Vector2 in corners:
			var y := KitWorld.surface_height(env, c.x, c.y)
			higher = higher or y > stand + LEVEL_SLACK
			lower = lower or y < stand - LEVEL_SLACK
		var message := ""
		if higher:
			message = "%s's legs stand on two levels." % subject(t)
		elif lower:
			var top := StageSurface.top_at(env, x, z)
			if not top.is_empty():
				message = "%s is half off %s." % [subject(t), top["name"]]
		if message != "":
			out.append({"kind": "level", "ids": PackedStringArray([it["id"]]), "message": message})
	var off := riser_off(env)
	if not off.is_empty():
		out.append({"kind": "level", "ids": off, "message": RISER_OFF})
	return out


## The riser's decks of `env`'s surface (its "the riser" tops) that aren't
## wholly on a top: standing above the ground (their base), with less of
## their rectangle over the standing tops at their base (within
## LEVEL_SLACK) than all of it, by more than AREA_SLACK. Their ids, in
## surface order.
static func riser_off(env: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	var surface: Array = env.get("surface", [])
	var risers: Array = []
	var reach := Rect2()
	for top: Dictionary in surface:
		if top["name"] == "the riser" and float(top.get("base", 0.0)) > StageSurface.EDGE:
			var r := _rect(top)
			reach = r if risers.is_empty() else reach.merge(r)
			risers.append(top)
	if risers.is_empty():
		return out
	# Only a top that reaches under the riser can hold it up.
	var near: Array = surface.filter(func(t: Dictionary) -> bool:
		return t["stand"] and t["name"] != "the riser" and _rect(t).intersects(reach))
	for top: Dictionary in risers:
		var r := _rect(top)
		var base := float(top["base"])
		var held := 0.0
		for t: Dictionary in near:
			if absf(float(t["y"]) - base) <= LEVEL_SLACK:
				held += r.intersection(_rect(t)).get_area()
		if held < r.get_area() - AREA_SLACK:
			out.append(top["id"])
	return out


## The rectangle (x, z) of top `top`.
static func _rect(top: Dictionary) -> Rect2:
	return Rect2(float(top["x0"]), float(top["z0"]), float(top["x1"]) - float(top["x0"]), float(top["z1"]) - float(top["z0"]))


## A warning's key, its kind and the ids it names ("level:a,b"): how Mic up
## and a tip's Fix tell a warning they would add from one the kit has.
static func key_of(w: Dictionary) -> String:
	return "%s:%s" % [w["kind"], ",".join(w["ids"])]


## The four corners (x, z) of the rectangle round piece `it`'s shapes in the
## world (Overlap.shapes_of at `xform`, each shape's furthest point each way
## along X and Z: Overlap.support), taken CORNER_IN of the way in toward its
## centre; none when it has no shapes.
static func _corners(it: Dictionary, t: PartType, xform: Transform3D) -> PackedVector2Array:
	var out := PackedVector2Array()
	var shapes := Overlap.shapes_of(it, t, xform)
	if shapes.is_empty():
		return out
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for s: Dictionary in shapes:
		lo = lo.min(Vector2(Overlap.support(s, Vector3.LEFT).x, Overlap.support(s, Vector3.FORWARD).z))
		hi = hi.max(Vector2(Overlap.support(s, Vector3.RIGHT).x, Overlap.support(s, Vector3.BACK).z))
	var c := (lo + hi) * 0.5
	var k := 1.0 - CORNER_IN
	for p: Vector2 in [lo, Vector2(hi.x, lo.y), hi, Vector2(lo.x, hi.y)]:
		out.append(c + (p - c) * k)
	return out


## A piece of type `t` as a warning's subject: "The floor tom". A name that
## starts with capitals of its own keeps them ("The DI box").
static func subject(t: PartType) -> String:
	var name := t.name
	var first := name.get_slice(" ", 0)
	if first.length() < 2 or first.substr(1, 1) == first.substr(1, 1).to_lower():
		name = name.substr(0, 1).to_lower() + name.substr(1)
	return "The " + name
