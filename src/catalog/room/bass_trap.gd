class_name BassTrap
extends PartType
## A tall absorber standing in a corner of the room, where the booms build
## up: floor to ceiling or 120 cm tall, with a flat (triangular) or
## quarter-round front. Local space: the corner at the origin, Y up and the
## two walls along +X and +Z, so the trap fills the +X +Z quadrant.
## A floor-to-ceiling trap needs the room's height, which build() can't see:
## the hidden `fit_height` param holds the ceiling's height above the trap's
## base, and RoomRules.sync_trap_heights keeps it so.

## Metres each side runs along its wall.
const LEG := 0.6
## Metres tall, short of the ceiling.
const TALL := 1.2
## Segments round a whole circle of the rounded front (a quarter is used).
const ROUND_SEGMENTS := 48
## High detail: the darker band of fabric at the top and the bottom, metres.
const CAP := 0.012


func _init() -> void:
	id = "bass_trap"
	name = "Bass trap"
	category = "room"
	description = "A tall absorber for a corner of the room, where the booms build up."
	mounts_on = PackedStringArray(["corner"])
	in_footprint = false
	params = [
		ParamDef.choice("reach", "Height", [["ceiling", "Floor to ceiling"], ["120", "120 cm"]], "ceiling").in_group("Size"),
		ParamDef.choice("front", "Front", [["triangle", "Triangular"], ["rounded", "Rounded"]], "triangle").in_group("Size"),
		ParamDef.color("color", "Colour", "#3c4048").in_group("Finish"),
		ParamDef.number("fit_height", "Height to the ceiling", "m", 0.3, 30.0, 2.6).hidden_from_ui(),
	]


## Metres tall: up to the ceiling, or 120 cm when the ceiling is higher.
static func height_m(p: Dictionary) -> float:
	var fit := float(p.get("fit_height", 2.6))
	return fit if p.get("reach", "ceiling") == "ceiling" else minf(TALL, fit)


func build(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "BassTrap"
	var h := height_m(p)
	var c := DrumCommon.color_of(p)
	var front := _front(p.get("front", "triangle") == "rounded")
	if not Detail.high():
		var mat := StandardMaterial3D.new()
		mat.albedo_color = c
		mat.roughness = 1.0
		var body := MeshKit.instance(_prism(front, 0.0, h), mat)
		body.name = "Body"
		root.add_child(body)
		return root
	# The fabric body between a darker band at the top and the bottom.
	var cap := minf(CAP, h * 0.25)
	var body := MeshKit.instance(_prism(front, cap, h - cap), Pbr.surface("binding", c))
	body.name = "Body"
	root.add_child(body)
	var band := Pbr.surface("binding", c.darkened(0.35))
	for y in [[0.0, cap], [h - cap, h]]:
		var end := MeshKit.instance(_prism(front, y[0], y[1]), band)
		end.name = "Band"
		root.add_child(Detail.tag(end, "trap_band"))
	return root


## Points of the front across the floor (x, z), from the +X wall to the +Z
## wall, each with its outward normal there.
func _front(rounded: bool) -> Array:
	if not rounded:
		var n := Vector3(1, 0, 1).normalized()
		return [[Vector2(LEG, 0), n], [Vector2(0, LEG), n]]
	var steps := maxi(2, Detail.segments(ROUND_SEGMENTS, LEG, false) / 4)
	var out := []
	for k in steps + 1:
		var a := PI * 0.5 * float(k) / steps
		out.append([Vector2(cos(a), sin(a)) * LEG, Vector3(cos(a), 0, sin(a))])
	return out


## The trap's shape from y0 to y1: the front, the two sides against the
## walls, and the top and bottom fanned from the corner.
func _prism(front: Array, y0: float, y1: float) -> ArrayMesh:
	var quads: Array = []
	var at := func(q: Vector2, y: float) -> Vector3: return Vector3(q.x, y, q.y)
	for i in front.size() - 1:
		var a: Vector2 = front[i][0]
		var b: Vector2 = front[i + 1][0]
		var na: Vector3 = front[i][1]
		var nb: Vector3 = front[i + 1][1]
		quads.append([at.call(a, y0), at.call(b, y0), at.call(b, y1), at.call(a, y1), na, nb, nb, na])
		var c0 := Vector3(0, y0, 0)
		var c1 := Vector3(0, y1, 0)
		quads.append([c1, at.call(a, y1), at.call(b, y1), at.call(b, y1), Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP])
		quads.append([c0, at.call(b, y0), at.call(a, y0), at.call(a, y0), Vector3.DOWN, Vector3.DOWN, Vector3.DOWN, Vector3.DOWN])
	var l := Vector3.LEFT
	var f := Vector3.FORWARD
	quads.append([Vector3(0, y0, 0), Vector3(0, y0, LEG), Vector3(0, y1, LEG), Vector3(0, y1, 0), l, l, l, l])
	quads.append([Vector3(0, y0, 0), Vector3(0, y1, 0), Vector3(LEG, y1, 0), Vector3(LEG, y0, 0), f, f, f, f])
	return MeshKit.quads_mesh(quads)


## "Bass trap, triangular, floor to ceiling", "Bass trap, rounded, 120 cm".
func parts_label(p: Dictionary, display: String) -> String:
	var front := "rounded" if p.get("front", "triangle") == "rounded" else "triangular"
	var reach := "floor to ceiling" if p.get("reach", "ceiling") == "ceiling" else "%s %s" % [Units.trim(Units.from_m(TALL, display)), display]
	return "%s, %s, %s" % [name, front, reach]
