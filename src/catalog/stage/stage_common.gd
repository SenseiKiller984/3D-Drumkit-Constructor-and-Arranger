class_name StageCommon
## What the stage pieces share: their materials (aluminium, the birch edge
## of a deck's plywood, the deck tops), a deck top in its frame, and the legs
## under it with their foot plates and cross braces by the leg rules
## (StageDecks). Local space is metres, y 0 the ground the piece stands on.

## A deck top's choices, and their names in the parts list.
const TOPS := [["phenolic", "Phenolic hexa"], ["black", "Black paint"], ["carpet", "Carpet"]]
const TOP_NAMES := {"phenolic": "phenolic hexa", "black": "black paint", "carpet": "carpet"}
## Metres. The aluminium frame's extrusion is FRAME wide, round the edge of
## a BOARD thick birch top faced with a FILM thick top surface.
const FRAME := 0.04
const BOARD := 0.021
const FILM := 0.002
## A leg's square section, how far in from the deck's edges its outer faces
## stand, and its foot plate's size and thickness.
const LEG := 0.05
const LEG_INSET := 0.04
const FOOT := 0.12
const FOOT_THICK := 0.008
## A scaffold upright's and a cross brace's tube radius (0.048 and 0.025 tube).
const UPRIGHT_R := 0.024
const BRACE_R := 0.0125
## How far a brace's ends stand in from the ends of its legs.
const BRACE_END := 0.08
const BIRCH := Color8(214, 186, 142)
const PHENOLIC := Color8(64, 44, 33)
const BLACK_PAINT := Color8(20, 20, 21)
const CARPET := Color8(38, 38, 41)


## The frames, legs and braces: brushed aluminium.
static func aluminium() -> StandardMaterial3D:
	if Detail.high():
		return Pbr.surface("aluminium")
	return Materials.hardware("brushed")


## The plywood's edge, seen between the frame and the top surface.
static func birch() -> StandardMaterial3D:
	if Detail.high():
		return Pbr.surface("wood", BIRCH)
	return Materials.plastic(BIRCH, 0.7)


## A deck's top surface: "phenolic", "black" or "carpet".
static func top(kind: String) -> StandardMaterial3D:
	match kind:
		"phenolic":
			return Pbr.surface("phenolic") if Detail.high() else Materials.plastic(PHENOLIC, 0.5)
		"carpet":
			return Pbr.surface("carpet", CARPET) if Detail.high() else Materials.plastic(CARPET, 1.0)
	return Pbr.surface("black_paint") if Detail.high() else Materials.plastic(BLACK_PAINT, 0.75)


## A deck top over `rect` (local XZ), its top surface at `height`: the
## `top_kind` surface on a birch board, in an aluminium frame running
## StageDecks.THICKNESS down from the top. `frame` is the frame's material.
static func deck_top(root: Node3D, rect: Rect2, height: float, top_kind: String, frame: Material) -> void:
	var c := rect.get_center()
	var w := rect.size.x
	var d := rect.size.y
	var film := MeshKit.box(Vector3(w, FILM, d), top(top_kind))
	film.name = "Top"
	film.position = Vector3(c.x, height - FILM * 0.5, c.y)
	root.add_child(film)
	var board := MeshKit.box(Vector3(w, BOARD - FILM, d), birch())
	board.name = "Board"
	board.position = Vector3(c.x, height - FILM - (BOARD - FILM) * 0.5, c.y)
	root.add_child(board)
	var fh := StageDecks.THICKNESS - BOARD
	var fy := height - StageDecks.THICKNESS + fh * 0.5
	for k in 2:
		var side := -1.0 if k == 0 else 1.0
		var along_x := MeshKit.box(Vector3(w, fh, FRAME), frame)
		along_x.name = "FrameX%d" % k
		along_x.position = Vector3(c.x, fy, c.y + side * (d - FRAME) * 0.5)
		root.add_child(along_x)
		var along_z := MeshKit.box(Vector3(FRAME, fh, maxf(d - FRAME * 2.0, 0.001)), frame)
		along_z.name = "FrameZ%d" % k
		along_z.position = Vector3(c.x + side * (w - FRAME) * 0.5, fy, c.y)
		root.add_child(along_z)


## `t`'s defaults with `keys` (such as "height" and "top") taken from the
## stage's settings in `doc`, within `t`'s limits: a piece from the catalog
## comes the way the stage is built.
static func stage_defaults(t: PartType, doc: Dictionary, keys: Array) -> Dictionary:
	var p := t.defaults()
	var stage: Dictionary = doc.get("environment", {}).get("stage", {})
	for k: String in keys:
		p[k] = stage.get(k, p[k])
	return ParamDef.sanitize(t.params, p, false)


## A solid whose outline across it is `zy`, a convex polygon of (z, y)
## points in order round it, running along X from `x0` to `x1`: a ramp's
## plate, its side rails.
static func prism(zy: PackedVector2Array, x0: float, x1: float, mat: Material) -> MeshInstance3D:
	var quads := []
	var mid := Vector2.ZERO
	for q in zy:
		mid += q
	mid /= zy.size()
	var at := func(q: Vector2, x: float) -> Vector3: return Vector3(x, q.y, q.x)
	for i in zy.size():
		var a := zy[i]
		var b := zy[(i + 1) % zy.size()]
		var out := Vector2(b.y - a.y, a.x - b.x).normalized()
		if out.dot((a + b) * 0.5 - mid) < 0.0:
			out = -out
		var n := Vector3(0.0, out.y, out.x)
		quads.append([at.call(a, x0), at.call(b, x0), at.call(b, x1), at.call(a, x1), n, n, n, n])
	# Each end fanned from the first point, as quads with a repeated corner.
	for i in range(1, zy.size() - 1):
		for end: Array in [[x0, Vector3.LEFT], [x1, Vector3.RIGHT]]:
			var x: float = end[0]
			var n: Vector3 = end[1]
			quads.append([at.call(zy[0], x), at.call(zy[i], x), at.call(zy[i + 1], x), at.call(zy[i + 1], x), n, n, n, n])
	return MeshKit.instance(MeshKit.quads_mesh(quads), mat)


## The four legs under a deck top over `rect` (local XZ) at `height`,
## standing on `base`: square legs in from each corner on foot plates, or
## scaffold uprights when they are that long, with cross braces by the leg
## rules (StageDecks.braced_sides). Nothing when the legs would be too short
## to be there. `mat` is their material (aluminium when null).
static func legs(root: Node3D, rect: Rect2, height: float, base: float, mat: Material = null) -> void:
	var length := StageDecks.leg_length(height, base)
	if not StageDecks.has_legs(length):
		return
	var m: Material = mat if mat != null else aluminium()
	var top_y := height - StageDecks.THICKNESS
	var inset := LEG_INSET + LEG * 0.5
	var x0 := rect.position.x + inset
	var x1 := rect.end.x - inset
	var z0 := rect.position.y + inset
	var z1 := rect.end.y - inset
	var scaffold := StageDecks.is_scaffold(length)
	var corners := [Vector2(x0, z0), Vector2(x1, z0), Vector2(x1, z1), Vector2(x0, z1)]
	for i in corners.size():
		var c: Vector2 = corners[i]
		var leg: MeshInstance3D
		if scaffold:
			leg = MeshKit.tube(Vector3(c.x, base, c.y), Vector3(c.x, top_y, c.y), UPRIGHT_R, m, 12)
		else:
			leg = MeshKit.box(Vector3(LEG, length, LEG), m)
			leg.position = Vector3(c.x, base + length * 0.5, c.y)
		leg.name = "Leg%d" % i
		root.add_child(leg)
		var foot := MeshKit.box(Vector3(FOOT, FOOT_THICK, FOOT), m)
		foot.name = "Foot%d" % i
		foot.position = Vector3(c.x, base + FOOT_THICK * 0.5, c.y)
		root.add_child(foot)
	# Each brace runs corner to corner across the legs' outer faces, the two
	# on opposite sides leaning opposite ways.
	var out := LEG * 0.5 + BRACE_R
	var low := base + BRACE_END
	var high := top_y - BRACE_END
	for side in StageDecks.braced_sides(length, rect.size):
		for k in 2:
			var a: Vector3
			var b: Vector3
			if side == "x":
				var z := z0 - out if k == 0 else z1 + out
				a = Vector3(x0, low if k == 0 else high, z)
				b = Vector3(x1, high if k == 0 else low, z)
			else:
				var x := x0 - out if k == 0 else x1 + out
				a = Vector3(x, low if k == 0 else high, z0)
				b = Vector3(x, high if k == 0 else low, z1)
			var brace := MeshKit.tube(a, b, BRACE_R, m, 8)
			brace.name = "Brace%s%d" % [side.to_upper(), k]
			root.add_child(brace)
