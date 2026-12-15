class_name CymbalMesh
## Cymbal profiles and meshes. The cymbal rests with the underside of its bell
## at the origin (where it sits on the felt); bell up +Y.

const HOLE_R := 0.0065
# kind: [bell diameter fraction, bell height (m at 18"), bow drop (m at 18"), upturn fraction, upturn height]
const SHAPES := {
	"ride": [0.27, 0.024, 0.026, 0.0, 0.0],
	"flat_ride": [0.0, 0.003, 0.012, 0.0, 0.0],
	"crash": [0.22, 0.019, 0.024, 0.0, 0.0],
	"crash_ride": [0.24, 0.021, 0.025, 0.0, 0.0],
	"china": [0.20, 0.026, 0.012, 0.2, 0.018],
	"splash": [0.24, 0.013, 0.016, 0.0, 0.0],
	"bell": [0.55, 0.03, 0.01, 0.0, 0.0],
	"effect": [0.2, 0.02, 0.014, 0.12, 0.01],
	"swish": [0.2, 0.022, 0.012, 0.22, 0.02],
	"hihat": [0.25, 0.017, 0.012, 0.0, 0.0],
}


static func edge_thickness(weight: String) -> float:
	match weight:
		"paper_thin":
			return 0.0006
		"thin":
			return 0.0009
		"heavy":
			return 0.0022
	return 0.0013


## Closed (radius, y) loop: top surface outward, edge, underside back to the hole.
static func profile(kind: String, size_in: float, weight: String) -> PackedVector2Array:
	var shape: Array = SHAPES.get(kind, SHAPES["crash"])
	var big_r := Units.to_m(size_in, "in") * 0.5
	var scale := size_in / 18.0
	var rb := maxf(big_r * shape[0], HOLE_R * 2.0)
	var bell_h: float = shape[1] * scale
	var drop: float = shape[2] * scale
	var up_frac: float = shape[3]
	var up_h: float = shape[4] * scale
	var te := edge_thickness(weight)
	var tb := te * 2.2
	var top := PackedVector2Array()
	var steps := 10
	for i in steps + 1:
		var f := float(i) / steps
		var rr := lerpf(HOLE_R, rb, f)
		var y := bell_h * 0.5 * (1.0 + cos(f * PI))
		top.append(Vector2(rr, y))
	var bow_steps := 24
	for i in range(1, bow_steps + 1):
		var f := float(i) / bow_steps
		var rr := lerpf(rb, big_r, f)
		var y := -drop * pow(f, 1.25)
		if up_frac > 0.0 and f > 1.0 - up_frac:
			var u := (f - (1.0 - up_frac)) / up_frac
			y += up_h * u * u
		top.append(Vector2(rr, y))
	var out := PackedVector2Array()
	var shift := 0.0
	# Underside: same curve, thicker toward the bell.
	var under := PackedVector2Array()
	for i in range(top.size() - 1, -1, -1):
		var p := top[i]
		var f := clampf((p.x - HOLE_R) / (big_r - HOLE_R), 0.0, 1.0)
		under.append(Vector2(p.x, p.y - lerpf(tb, te, f)))
	shift = -under[under.size() - 1].y
	for p in top:
		out.append(Vector2(p.x, p.y + shift))
	for p in under:
		out.append(Vector2(p.x, p.y + shift))
	out.append(out[0])
	return out


## opts: rivets (bool), holes (bool), inverted (bool), hardware (finish for the wing nut),
## topper (bool, default true: top felt and wing nut above the bell).
static func build(kind: String, size_in: float, weight: String, finish: String, opts: Dictionary = {}) -> Node3D:
	var root := Node3D.new()
	root.name = "Cymbal"
	var body := Node3D.new()
	root.add_child(body)
	var mat := Materials.cymbal(finish)
	var prof := profile(kind, size_in, weight)
	body.add_child(MeshKit.lathe_instance(prof, mat, 72))
	var big_r := Units.to_m(size_in, "in") * 0.5
	if opts.get("rivets", false) or opts.get("holes", false):
		var dark := Materials.plastic(Color(0.03, 0.03, 0.03), 0.8)
		var rivet_mat := Materials.hardware("brushed")
		var n := 6 if opts.get("rivets", false) else 5
		for i in n:
			var ang := TAU * i / n
			var rr := big_r * (0.85 if opts.get("rivets", false) else 0.55)
			var y := _surface_y(prof, rr)
			var pos := Vector3(sin(ang) * rr, y + 0.0004, cos(ang) * rr)
			if opts.get("rivets", false):
				body.add_child(_placed(MeshKit.sphere(0.0025, rivet_mat, 8), pos))
			else:
				body.add_child(_placed(MeshKit.cylinder(big_r * 0.09, 0.001, dark, 16), pos))
	if opts.get("inverted", false):
		body.transform = Transform3D(Basis(Vector3.RIGHT, PI), Vector3(0, _top_y(prof), 0))
	if not opts.get("topper", true):
		return root
	# Top felt and wing nut above the bell.
	var cap_y := _top_y(prof)
	var felt := MeshKit.cylinder(0.017, 0.008, Materials.felt(), 16)
	felt.position = Vector3(0, cap_y + 0.004, 0)
	root.add_child(felt)
	var nut := MeshKit.box(Vector3(0.04, 0.012, 0.006), Materials.hardware(opts.get("hardware", "chrome")))
	nut.position = Vector3(0, cap_y + 0.016, 0)
	root.add_child(nut)
	return root


static func _placed(n: Node3D, pos: Vector3) -> Node3D:
	n.position = pos
	return n


## Highest point of a profile (the top of the bell).
static func top_y(prof: PackedVector2Array) -> float:
	return _top_y(prof)


## Height of the top surface at radius r.
static func surface_y(prof: PackedVector2Array, r: float) -> float:
	return _surface_y(prof, r)


## [top, underside] heights of the outer edge.
static func edge_y(prof: PackedVector2Array) -> Vector2:
	var big := 0.0
	for p in prof:
		big = maxf(big, p.x)
	var hi := -INF
	var lo := INF
	for p in prof:
		if p.x >= big - 1e-7:
			hi = maxf(hi, p.y)
			lo = minf(lo, p.y)
	return Vector2(hi, lo)


static func _top_y(prof: PackedVector2Array) -> float:
	var m := -INF
	for p in prof:
		m = maxf(m, p.y)
	return m


## Height of the top surface at radius r.
static func _surface_y(prof: PackedVector2Array, r: float) -> float:
	for i in range(1, prof.size()):
		var a := prof[i - 1]
		var b := prof[i]
		if b.x < a.x:
			break
		if r >= a.x and r <= b.x and b.x > a.x:
			return lerpf(a.y, b.y, (r - a.x) / (b.x - a.x))
	return 0.0
