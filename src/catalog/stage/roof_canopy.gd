class_name RoofCanopy
extends PartType
## A ground-supported roof over an outdoor stage, true to scale: a tower of
## 29 cm box truss (TrussCommon) inside each corner, a grid of it whose
## bottom is at the clear height (the perimeter and one beam across the
## middle), and a PVC roof pitched PITCH each way to a ridge along X. Lights
## clamp on the front and back beams' bottom chords, and a scrim hangs on
## each of its back and side walls (ScrimWall), as long as the wall and
## down to the ground (StageRig keeps them so). Built for you sizes it round
## the stage (StageLayout.canopy). Local space: its centre on the ground,
## its width along X and depth along Z, the audience toward -Z.

## Degrees the roof is pitched each way, and metres it is thick.
const PITCH := 10.0
const ROOF_THICK := 0.02
## The roof's white PVC, and metres the most between its welded seams.
const ROOF_COLOUR := Color8(236, 236, 230)
const SEAM := 2.0
## Metres a seam strip is across and stands proud of the roof, and stops
## short of the roof's eave and ridge.
const SEAM_SIZE := Vector2(0.03, 0.004)
const SEAM_SHORT := 0.1
## The walls a scrim hangs on, and the turn (degrees) that lays a scrim
## along each: the back runs along X, the sides front to back.
const WALLS := {"back_wall": 0.0, "left_wall": 90.0, "right_wall": -90.0}


func _init() -> void:
	id = "roof_canopy"
	name = "Roof canopy"
	category = "stage"
	subcategory = "Canopy & scrim"
	description = "A ground-supported roof on four truss towers, with a pitched PVC roof over a truss grid."
	mounts_on = PackedStringArray(["floor"])
	in_footprint = false
	on_ground = true
	overlap_inset = TrussCommon.INSET
	params = [
		ParamDef.number("width", "Width", "m", 4.0, 24.0, 10.0).in_group("Size"),
		ParamDef.number("depth", "Depth", "m", 3.0, 18.0, 8.0).in_group("Size"),
		ParamDef.number("clear", "Clear height", "m", 4.0, 10.0, 6.0).in_group("Size"),
	]


## Metres from the ground to the top of its ridge.
static func top(p: Dictionary) -> float:
	var a := deg_to_rad(PITCH)
	return float(p["clear"]) + TrussCommon.SIZE + float(p["depth"]) * 0.5 * tan(a) + ROOF_THICK * cos(a)


## Its footprint's corners on (X, Z), in order round it, turned with it.
static func footprint(canopy: Dictionary) -> PackedVector2Array:
	var p: Dictionary = canopy["params"]
	return TrussCommon.corners(canopy, Vector2(float(p["width"]), float(p["depth"])))


## Whether (x, z) is under `canopy` (on the floor), edges included.
static func covers(canopy: Dictionary, x: float, z: float) -> bool:
	var at: Dictionary = canopy["placement"]
	var v := TrussCommon.turn(Vector2(x - float(at["x"]), z - float(at["z"])), -float(at["rot_y"]))
	var p: Dictionary = canopy["params"]
	return absf(v.x) <= float(p["width"]) * 0.5 + StageSurface.EDGE and absf(v.y) <= float(p["depth"]) * 0.5 + StageSurface.EDGE


## The walls (WALLS) of `canopy` (on the floor) whose line the rectangle
## `r` (on X, Z: a stair's or a ramp's footprint) crosses inside the
## wall's length, by more than a micrometre.
static func walls_crossed(canopy: Dictionary, r: Rect2) -> Array[String]:
	var at: Dictionary = canopy["placement"]
	var c := Vector2(float(at["x"]), float(at["z"]))
	var pts := PackedVector2Array()
	for q in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]:
		pts.append(TrussCommon.turn(q - c, -float(at["rot_y"])))
	var own := TrussCommon.bounds(pts)
	var w := float(canopy["params"]["width"]) * 0.5
	var d := float(canopy["params"]["depth"]) * 0.5
	var e := StageSurface.EDGE
	var along_x := minf(own.end.x, w) - maxf(own.position.x, -w) > e
	var along_z := minf(own.end.y, d) - maxf(own.position.y, -d) > e
	var through := func(lo: float, hi: float, line: float) -> bool: return lo < line - e and hi > line + e
	var out: Array[String] = []
	if along_x and through.call(own.position.y, own.end.y, d):
		out.append("back_wall")
	if along_z and through.call(own.position.x, own.end.x, -w):
		out.append("left_wall")
	if along_z and through.call(own.position.x, own.end.x, w):
		out.append("right_wall")
	return out


## Metres long the wall `socket_id` of a canopy with settings `p` is: its
## back the width, its sides the depth; 0 for no wall.
static func wall_length(p: Dictionary, socket_id: String) -> float:
	match socket_id:
		"back_wall":
			return float(p["width"])
		"left_wall", "right_wall":
			return float(p["depth"])
	return 0.0


## The front and back beams' bottom chords toward the stage, for lights'
## clamps, between the towers; and its walls along the grid's bottom outer
## edges, a scrim's half-thickness out, where one scrim each hangs. The
## beams and the back wall are their own mirror images the other way along,
## the sides each other's (a mirror of the kit leaves the canopy where it
## is: KitMirror).
func sockets(p: Dictionary) -> Array[Socket]:
	var s := TrussCommon.SIZE
	var w := float(p["width"]) * 0.5
	var d := float(p["depth"]) * 0.5
	var low := float(p["clear"]) + TrussCommon.CHORD_R
	var beam := d - s * 0.5 - TrussCommon.CHORD_AT
	var y := float(p["clear"])
	var out := w + ScrimWall.THICK * 0.5
	var back := d + ScrimWall.THICK * 0.5
	var run := func(a: Vector3, b: Vector3) -> PackedVector3Array: return PackedVector3Array([a, b])
	return [
		Socket.tube("front_beam", "Front beam", run.call(Vector3(-(w - s), low, -beam), Vector3(w - s, low, -beam)), TrussCommon.CHORD_R).with_mirror("front_beam"),
		Socket.tube("back_beam", "Back beam", run.call(Vector3(-(w - s), low, beam), Vector3(w - s, low, beam)), TrussCommon.CHORD_R).with_mirror("back_beam"),
		Socket.line("back_wall", Socket.SCRIM, "Back wall", run.call(Vector3(-w, y, back), Vector3(w, y, back)), Vector3.UP, 1).with_mirror("back_wall"),
		Socket.line("left_wall", Socket.SCRIM, "Left wall", run.call(Vector3(-out, y, -d), Vector3(-out, y, d)), Vector3.UP, 1).with_mirror("right_wall"),
		Socket.line("right_wall", Socket.SCRIM, "Right wall", run.call(Vector3(out, y, -d), Vector3(out, y, d)), Vector3.UP, 1).with_mirror("left_wall"),
	]


func build(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "RoofCanopy"
	var s := TrussCommon.SIZE
	var w := float(p["width"])
	var d := float(p["depth"])
	var c := float(p["clear"])
	var frame := TrussCommon.aluminium()
	# Each run of truss is one mesh, shared between runs as long: the towers
	# along +Y, the beams with the truss's +Y turned onto X or Z.
	var tower := TrussCommon.run_mesh(c + s)
	var across := TrussCommon.run_mesh(w - s * 2.0)
	var back := TrussCommon.run_mesh(d - s * 2.0)
	var tx := w * 0.5 - s * 0.5
	var tz := d * 0.5 - s * 0.5
	var i := 0
	for corner: Vector2 in [Vector2(-tx, -tz), Vector2(tx, -tz), Vector2(tx, tz), Vector2(-tx, tz)]:
		_run(root, "Tower%d" % i, tower, Transform3D(Basis.IDENTITY, Vector3(corner.x, (c + s) * 0.5, corner.y)), frame)
		i += 1
	var y := c + s * 0.5
	var along_x := Basis(Vector3.BACK, -PI * 0.5)
	var along_z := Basis(Vector3.RIGHT, PI * 0.5)
	_run(root, "FrontBeam", across, Transform3D(along_x, Vector3(0, y, -tz)), frame)
	_run(root, "MiddleBeam", across, Transform3D(along_x, Vector3(0, y, 0)), frame)
	_run(root, "BackBeam", across, Transform3D(along_x, Vector3(0, y, tz)), frame)
	_run(root, "LeftBeam", back, Transform3D(along_z, Vector3(-tx, y, 0)), frame)
	_run(root, "RightBeam", back, Transform3D(along_z, Vector3(tx, y, 0)), frame)
	_roof(root, w, d, c + s)
	return root


static func _run(root: Node3D, name: String, mesh: Mesh, xf: Transform3D, mat: Material) -> void:
	var mi := MeshKit.instance(mesh, mat, xf)
	mi.name = name
	root.add_child(mi)


## The roof's two halves, each from an eave on the grid's top at `eave` up
## to the ridge over the middle, its underside on the slope. In High the
## PVC is vinyl with welded seams across it.
static func _roof(root: Node3D, w: float, d: float, eave: float) -> void:
	var a := deg_to_rad(PITCH)
	var slope := d * 0.5 / cos(a)
	var mid := eave + d * 0.25 * tan(a)
	var mat := Pbr.surface("vinyl", ROOF_COLOUR) if Detail.high() else Materials.plastic(ROOF_COLOUR, 0.55)
	var panels := maxi(1, ceili(w / SEAM - 1e-6))
	var n := 0
	for half in [["RoofFront", -1.0], ["RoofBack", 1.0]]:
		var side: float = half[1]
		var basis := Basis(Vector3.RIGHT, a * side)
		var xf := Transform3D(basis, Vector3(0, mid, d * 0.25 * side) + basis.y * ROOF_THICK * 0.5)
		var box := BoxMesh.new()
		box.size = Vector3(w, ROOF_THICK, slope)
		var mi := MeshKit.instance(box, mat, xf)
		mi.name = half[0]
		root.add_child(mi)
		if not Detail.high():
			continue
		var seam := BoxMesh.new()
		seam.size = Vector3(SEAM_SIZE.x, SEAM_SIZE.y, slope - SEAM_SHORT * 2.0)
		for k in range(1, panels):
			var at := Vector3(-w * 0.5 + w * k / panels, (ROOF_THICK + SEAM_SIZE.y) * 0.5, 0)
			var strip := MeshKit.instance(seam, mat, xf * Transform3D(Basis.IDENTITY, at))
			strip.name = "Seam%d" % n
			root.add_child(strip)
			n += 1


func parts_label(p: Dictionary, display: String) -> String:
	return "Roof canopy, %s × %s" % [Units.format_short(float(p["width"]), display), Units.format_short(float(p["depth"]), display)]
