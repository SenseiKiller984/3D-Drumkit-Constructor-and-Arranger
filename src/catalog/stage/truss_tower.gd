class_name TrussTower
extends PartType
## A ground-standing truss tower, true to scale: an upright of 29 cm box
## truss (TrussCommon) on a PLATE square base plate, four outriggers
## OUTRIGGER long running out at 45° from the plate's corners, ballast
## plates on their ends (outdoors from the catalog), and a sleeve block on
## the upright that carries a truss beam. A truss end flush against one of
## the block's faces (StageSnap) rests in it: the app keeps `sleeve` at that
## truss's trim (StageRules.sync), else 0, which parks the block at PARK. It
## stands on the ground, never on the stage (StageRules.refusal). Local
## space: its centre on the ground.

## Metres: the base plate's side and thickness, an outrigger's length and
## its square bar's side, a ballast plate, the sleeve block (across, tall,
## deep), and where its bottom parks with no truss in it.
const PLATE := 0.8
const PLATE_THICK := 0.012
const OUTRIGGER := 1.2
const BAR := 0.06
const BALLAST := Vector3(0.4, 0.05, 0.4)
const SLEEVE := Vector3(0.45, 0.6, 0.45)
const PARK := 1.0


func _init() -> void:
	id = "truss_tower"
	name = "Truss tower"
	category = "stage"
	subcategory = "Truss & rigging"
	description = "A ground-standing truss tower on a base plate with four outriggers, and a sleeve block to carry a truss beam."
	mounts_on = PackedStringArray(["floor"])
	in_footprint = false
	on_ground = true
	overlap_inset = TrussCommon.INSET
	params = [
		ParamDef.number("height", "Height", "m", 2.0, 10.0, 6.0).in_group("Size"),
		ParamDef.boolean("ballast", "Ballast", false).in_group("Rigging"),
		ParamDef.boolean("sleeve_block", "Sleeve block", true).in_group("Rigging"),
		# The trim of the truss resting in its sleeve, or 0: the app's.
		ParamDef.number("sleeve", "Sleeve", "m", 0.0, 10.0, 0.0).hidden_from_ui(),
	]


## A tower from the catalog has its ballast plates outdoors.
func defaults_in(doc: Dictionary) -> Dictionary:
	var p := defaults()
	p["ballast"] = Setting.is_outdoor(doc.get("environment", {}))
	return p


## Metres up its sleeve block's bottom is: at its sleeve, or parked at PARK
## while that is 0, and always on the upright.
static func block_bottom(p: Dictionary) -> float:
	var y := float(p["sleeve"]) if float(p["sleeve"]) > 0.0 else PARK
	return clampf(y, PLATE_THICK, float(p["height"]) - SLEEVE.y)


## The faces of `tower`'s sleeve block a truss end can meet
## (TrussCommon.faces_at), one on each side; none without a sleeve block.
static func sleeve_faces(tower: Dictionary) -> Array[Dictionary]:
	if not tower["params"].get("sleeve_block", false):
		return []
	var h := SLEEVE.x * 0.5
	return TrussCommon.faces_at(tower, [[Vector2(-h, 0), Vector2(-1, 0)], [Vector2(h, 0), Vector2(1, 0)],
		[Vector2(0, -h), Vector2(0, -1)], [Vector2(0, h), Vector2(0, 1)]])


## The base plate's corners on (X, Z), turned with `tower`.
static func plate_corners(tower: Dictionary) -> PackedVector2Array:
	return TrussCommon.corners(tower, Vector2(PLATE, PLATE))


## The rectangle on (X, Z) round all `tower` stands on: its plate, its
## outriggers and their ballast plates.
static func reach(tower: Dictionary) -> Rect2:
	var p: Dictionary = tower["placement"]
	var c := Vector2(float(p["x"]), float(p["z"]))
	var r := BALLAST.x * 0.5
	var pts := plate_corners(tower)
	for o in _outriggers():
		var d: Vector2 = o[1]
		var side := Vector2(-d.y, d.x)
		for v in [o[2] + d * r + side * r, o[2] + d * r - side * r, o[2] - d * r + side * r, o[2] - d * r - side * r]:
			pts.append(c + TrussCommon.turn(v, float(p["rot_y"])))
	return TrussCommon.bounds(pts)


## Each outrigger, unturned: [its start at a corner of the plate, its
## direction out (on X, Z), its end].
static func _outriggers() -> Array:
	var out := []
	for s: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)]:
		var start := s * PLATE * 0.5
		var d := s.normalized()
		out.append([start, d, start + d * OUTRIGGER])
	return out


func build(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "TrussTower"
	var mat := TrussCommon.aluminium()
	var h := float(p["height"])
	var plate := MeshKit.box(Vector3(PLATE, PLATE_THICK, PLATE), mat)
	plate.name = "BasePlate"
	plate.position = Vector3(0, PLATE_THICK * 0.5, 0)
	root.add_child(plate)
	var upright := Node3D.new()
	upright.name = "Upright"
	root.add_child(upright)
	var length := h - PLATE_THICK
	TrussCommon.add_truss(upright, Transform3D(Basis.IDENTITY, Vector3(0, PLATE_THICK + length * 0.5, 0)), length, mat)
	var all := _outriggers()
	for i in all.size():
		var o: Array = all[i]
		var d: Vector2 = o[1]
		var turn := Basis(Vector3.UP, deg_to_rad(TrussCommon.heading(d)))
		var mid: Vector2 = (o[0] + o[2]) * 0.5
		var bar := MeshKit.box(Vector3(OUTRIGGER, BAR, BAR), mat)
		bar.name = "Outrigger%d" % i
		bar.transform = Transform3D(turn, Vector3(mid.x, BAR * 0.5, mid.y))
		root.add_child(bar)
		if p["ballast"]:
			var end: Vector2 = o[2]
			var weight := MeshKit.box(BALLAST, mat)
			weight.name = "Ballast%d" % i
			weight.transform = Transform3D(turn, Vector3(end.x, BAR + BALLAST.y * 0.5, end.y))
			root.add_child(weight)
	if p["sleeve_block"]:
		var block := MeshKit.box(SLEEVE, mat)
		block.name = "SleeveBlock"
		block.position = Vector3(0, block_bottom(p) + SLEEVE.y * 0.5, 0)
		root.add_child(block)
	return root


func parts_label(p: Dictionary, display: String) -> String:
	return "Truss tower, %s" % Units.format_short(float(p["height"]), display)


func parts_extras(p: Dictionary, _display: String) -> PackedStringArray:
	var out := PackedStringArray()
	for i in 4:
		out.append("Outrigger")
	if p["ballast"]:
		for i in 4:
			out.append("Ballast plate")
	return out
