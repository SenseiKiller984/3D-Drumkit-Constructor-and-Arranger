class_name SpiralStacker
extends PartType
## A spiral-cut cymbal lying on a cymbal of the same size or bigger, on one
## post: a centre plate on a felt on the base cymbal's bell, and from it a
## strip three turns long winding out to the spiral's edge, sagging in a
## shallow helix from the plate down onto the base's bow.

const IN := 0.0254
const PLATE_R := 1.25 * IN
const STRIP_T := 0.0009
const FELT_H := 0.006
const GAP := 0.25 * IN
## Lift above the base falls as (1 - u)^SAG from the plate (u = 0) to the edge.
const SAG := 4.0
const CLEAR := 0.0003


func _init() -> void:
	id = "spiral_stacker"
	name = "Spiral stacker"
	category = "cymbals"
	subcategory = "Stacks"
	description = "Spiral-cut cymbal lying on a china, crash or splash of the same size or bigger, on one post."
	mounts_on = PackedStringArray([Socket.CYMBAL_POST])
	default_holder = "boom_cymbal_stand"
	params = [
		ParamDef.number("spiral_size", "Spiral size", "in", 10, 12, 10, 2.0),
		ParamDef.choice("base_kind", "Base cymbal", [["china", "China"], ["crash", "Crash"], ["splash", "Splash"]], "china"),
		ParamDef.number("base_size", "Base size", "in", 10, 24, 14, 1.0),
		ParamDef.choice("finish", "Finish", Materials.CYMBAL_FINISHES, "traditional").in_group("Finish"),
	]


## The base cymbal is drawn at least as big as the spiral.
static func base_size(p: Dictionary) -> float:
	return maxf(float(p["base_size"]), float(p["spiral_size"]))


static func _base(p: Dictionary) -> PackedVector2Array:
	return CymbalMesh.profile(p["base_kind"], base_size(p), "medium")


## Height of the plate's underside, on its felt over the base's bell.
static func plate_y(p: Dictionary) -> float:
	return CymbalMesh.top_y(_base(p)) + FELT_H


## Height of the strip's underside at radius r.
static func strip_y(p: Dictionary, r: float) -> float:
	var base := _base(p)
	var big_r: float = p["spiral_size"] * IN * 0.5
	var lift0 := plate_y(p) - CymbalMesh.surface_y(base, PLATE_R) - CLEAR
	var u := clampf((r - PLATE_R) / (big_r - PLATE_R), 0.0, 1.0)
	return CymbalMesh.surface_y(base, r) + CLEAR + lift0 * pow(1.0 - u, SAG)


func build(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "SpiralStacker"
	var high := Detail.high()
	var mat := Materials.cymbal(p["finish"])
	root.add_child(CymbalMesh.build(p["base_kind"], base_size(p), "medium", p["finish"], {"topper": false}))
	var top := CymbalMesh.top_y(_base(p))
	var py := plate_y(p)
	if high:
		root.add_child(CymbalMesh.felt(top, py, 0.016))
	else:
		var felt := MeshKit.cylinder(0.016, FELT_H, Materials.felt(), 16)
		felt.position = Vector3(0, (top + py) * 0.5, 0)
		root.add_child(felt)
	var plate := MeshKit.lathe_instance(PackedVector2Array([Vector2(CymbalMesh.HOLE_R, py + STRIP_T), Vector2(PLATE_R, py + STRIP_T),
		Vector2(PLATE_R, py), Vector2(CymbalMesh.HOLE_R, py), Vector2(CymbalMesh.HOLE_R, py + STRIP_T)]), mat, 48, "metres" if high else "radial")
	plate.name = "SpiralPlate"
	root.add_child(plate)
	var strip := MeshKit.instance(_strip_mesh(p, 96 if high else 40), mat)
	strip.name = "Spiral"
	root.add_child(strip)
	CymbalMesh.topper(root, py + STRIP_T, "chrome")
	return root


## The strip: inner edge at PLATE_R + pitch·θ/2π, GAP narrower than the pitch,
## ending where its outer edge reaches the spiral's edge; each edge at its own
## radius's height.
func _strip_mesh(p: Dictionary, per_turn: int) -> ArrayMesh:
	var big_r: float = p["spiral_size"] * IN * 0.5
	var pitch := (big_r - PLATE_R) / 3.0
	var w := pitch - GAP
	var end := TAU * (big_r - PLATE_R - w) / pitch
	var steps := ceili(end / TAU * per_turn)
	var rows: Array = []  # [inner bottom, outer bottom, dir]
	for i in steps + 1:
		var th := end * i / steps
		var dir := Vector3(sin(th), 0, cos(th))
		var ri := PLATE_R + pitch * th / TAU
		var ro := ri + w
		rows.append([dir * ri + Vector3.UP * strip_y(p, ri), dir * ro + Vector3.UP * strip_y(p, ro), dir])
	var up := Vector3.UP * STRIP_T
	var quads: Array = []
	for i in steps:
		var a: Array = rows[i]
		var b: Array = rows[i + 1]
		var ai: Vector3 = a[0]
		var ao: Vector3 = a[1]
		var bi: Vector3 = b[0]
		var bo: Vector3 = b[1]
		var da: Vector3 = a[2]
		var db: Vector3 = b[2]
		quads.append([ai + up, bi + up, bo + up, ao + up, Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP])
		quads.append([ai, ao, bo, bi, Vector3.DOWN, Vector3.DOWN, Vector3.DOWN, Vector3.DOWN])
		quads.append([ao, bo, bo + up, ao + up, da, db, db, da])
		quads.append([ai, ai + up, bi + up, bi, -da, -da, -db, -db])
	return MeshKit.quads_mesh(quads)


func strike_points(p: Dictionary) -> Array[Dictionary]:
	var r: float = p["spiral_size"] * IN * 0.5 * 0.7
	return [{"id": "spiral", "label": "Spiral", "limb": "hand", "pos": Vector3(0, strip_y(p, r) + STRIP_T, 0), "normal": Vector3.UP, "ring": r, "radius": p["spiral_size"] * IN * 0.5}]


## "Spiral stacker 10 in on a 14 in china".
func parts_label(p: Dictionary, display: String) -> String:
	return "Spiral stacker %s on a %s %s" % [Units.format_param(p["spiral_size"], "in", display), Units.format_param(base_size(p), "in", display), p["base_kind"]]
