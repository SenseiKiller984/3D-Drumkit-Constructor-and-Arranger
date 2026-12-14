class_name Cables
## Cables between linked pieces (remote hi-hat, electronics): the length a
## run needs, and the sagging curve drawn for it.

const RADIUS := 0.004
const SEGMENTS := 18


## Cable needed between two anchors: straight distance plus 15 % slack and
## 20 cm for routing.
static func required_length(a: Vector3, b: Vector3) -> float:
	return a.distance_to(b) * 1.15 + 0.2


## Points of a cable of `length` hanging from a to b: a parabola whose arc
## length roughly matches, never lower than `floor_y`. A cable shorter than
## the gap is drawn taut.
static func curve(a: Vector3, b: Vector3, length: float, floor_y: float = 0.01) -> PackedVector3Array:
	var d := a.distance_to(b)
	var sag := sqrt(3.0 * d * (length - d) / 8.0) if length > d and d > 0.0 else 0.0
	var out := PackedVector3Array()
	for i in SEGMENTS + 1:
		var t := float(i) / SEGMENTS
		var p := a.lerp(b, t) - Vector3(0, sag * 4.0 * t * (1.0 - t), 0)
		if i > 0 and i < SEGMENTS:
			p.y = maxf(p.y, floor_y)
		out.append(p)
	return out


## A black cable along `points`.
static func build(points: PackedVector3Array) -> Node3D:
	var root := Node3D.new()
	root.name = "Cable"
	var mat := Materials.rubber()
	for i in range(1, points.size()):
		root.add_child(MeshKit.tube(points[i - 1], points[i], RADIUS, mat, 6))
	return root
