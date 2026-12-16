class_name CymbalMesh
## Cymbal profiles and meshes. The cymbal rests with the underside of its bell
## at the origin (where it sits on the felt); bell up +Y.

const HOLE_R := 0.0065
# kind: [bell diameter fraction, bell height (m at 18"), bow drop (m at 18"), upturn fraction, upturn height,
# and optionally a thickness factor over the weight's]
const SHAPES := {
	"ride": [0.27, 0.024, 0.026, 0.0, 0.0],
	"mega_ride": [0.40, 0.034, 0.024, 0.0, 0.0],
	"flat_ride": [0.0, 0.003, 0.012, 0.0, 0.0],
	"crash": [0.22, 0.019, 0.024, 0.0, 0.0],
	"crash_ride": [0.24, 0.021, 0.025, 0.0, 0.0],
	"china": [0.20, 0.026, 0.012, 0.2, 0.018],
	"pang": [0.22, 0.022, 0.012, 0.14, 0.009],
	"splash": [0.24, 0.013, 0.016, 0.0, 0.0],
	"bell": [0.55, 0.03, 0.01, 0.0, 0.0],
	"zil_bel": [0.64, 0.04, 0.006, 0.0, 0.0, 2.5],
	"ice_bell": [0.5, 0.034, 0.008, 0.0, 0.0],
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
## Placement (strike points, collisions, stacking) reads this one, whatever the
## detail level.
static func profile(kind: String, size_in: float, weight: String) -> PackedVector2Array:
	return _outline(kind, size_in, weight, 1.0, 1.0, false)


## The profile the cymbal is drawn with: in High detail the same curves, twice
## as finely stepped on top (1.25× underneath, for the triangle budget), with a
## rounded edge.
static func mesh_profile(kind: String, size_in: float, weight: String) -> PackedVector2Array:
	if not Detail.high():
		return profile(kind, size_in, weight)
	return _outline(kind, size_in, weight, 2.0, 1.25, true)


## Top surface from the hole out to the edge: a bell, then the bow (and upturn).
static func _surface(shape: Array, big_r: float, scale: float, steps: int, bow_steps: int) -> PackedVector2Array:
	var rb := maxf(big_r * shape[0], HOLE_R * 2.0)
	var bell_h: float = shape[1] * scale
	var drop: float = shape[2] * scale
	var up_frac: float = shape[3]
	var up_h: float = shape[4] * scale
	var top := PackedVector2Array()
	for i in steps + 1:
		var f := float(i) / steps
		var rr := lerpf(HOLE_R, rb, f)
		var y := bell_h * 0.5 * (1.0 + cos(f * PI))
		top.append(Vector2(rr, y))
	for i in range(1, bow_steps + 1):
		var f := float(i) / bow_steps
		var rr := lerpf(rb, big_r, f)
		var y := -drop * pow(f, 1.25)
		if up_frac > 0.0 and f > 1.0 - up_frac:
			var u := (f - (1.0 - up_frac)) / up_frac
			y += up_h * u * u
		top.append(Vector2(rr, y))
	return top


static func _outline(kind: String, size_in: float, weight: String, top_fine: float, under_fine: float, rounded: bool) -> PackedVector2Array:
	var shape: Array = SHAPES.get(kind, SHAPES["crash"])
	var big_r := Units.to_m(size_in, "in") * 0.5
	var scale := size_in / 18.0
	var te: float = edge_thickness(weight) * (shape[5] if shape.size() > 5 else 1.0)
	var tb := te * 2.2
	var top := _surface(shape, big_r, scale, roundi(10 * top_fine), roundi(24 * top_fine))
	var base := top if under_fine == top_fine else _surface(shape, big_r, scale, roundi(10 * under_fine), roundi(24 * under_fine))
	# Underside: same curve, thicker toward the bell.
	var under := PackedVector2Array()
	for i in range(base.size() - 1, -1, -1):
		var p := base[i]
		var f := clampf((p.x - HOLE_R) / (big_r - HOLE_R), 0.0, 1.0)
		under.append(Vector2(p.x, p.y - lerpf(tb, te, f)))
	var shift := -under[under.size() - 1].y
	var out := PackedVector2Array()
	for p in top:
		out.append(Vector2(p.x, p.y + shift))
	if rounded:
		# A half-round edge as thick as the edge, its outermost point at the rim.
		var half := te * 0.5
		var y_e := out[out.size() - 1].y
		out[out.size() - 1] = Vector2(big_r - half, y_e)
		var c := Vector2(big_r - half, y_e - half)
		for deg in [45.0, 90.0, 135.0]:
			out.append(c + Vector2(sin(deg_to_rad(deg)), cos(deg_to_rad(deg))) * half)
		under[0] = Vector2(big_r - half, under[0].y)
	for p in under:
		out.append(Vector2(p.x, p.y + shift))
	out.append(out[0])
	return out


## opts: rivets (bool), holes ("none", "o_zone", "trash", "perforated"; true
## means "o_zone"), low_volume (bool: perforated all over and grey), inverted
## (bool), hardware (finish for the wing nut), topper (bool, default true: top
## felt and wing nut above the bell). Holes are painted in Normal detail and
## cut through in High (CymbalHoles).
static func build(kind: String, size_in: float, weight: String, finish: String, opts: Dictionary = {}) -> Node3D:
	var root := Node3D.new()
	root.name = "Cymbal"
	var body := Node3D.new()
	root.add_child(body)
	var mat := Materials.cymbal(finish)
	var prof := mesh_profile(kind, size_in, weight)
	var holes := CymbalHoles.layout(hole_pattern(opts), size_in)
	var low_volume: bool = opts.get("low_volume", false)
	var high := Detail.high()
	var uv_mode := "metres" if high else "radial"
	if low_volume or (high and not holes.is_empty()):
		var lat := CymbalHoles.lattice(size_in) if low_volume else {}
		var look := CymbalHoles.LOW_VOLUME_LOOK if low_volume else CymbalHoles.look_of(mat as StandardMaterial3D)
		var surface := CymbalHoles.material(look, holes, lat, high)
		body.add_child(MeshKit.lathe_instance(prof, surface, 72, uv_mode, true))
		if high and CymbalHoles.has_walls(holes):
			var walls := MeshKit.instance(CymbalHoles.walls_mesh(prof, holes), CymbalHoles.low_volume_edge() if low_volume else mat)
			walls.name = "HoleWalls"
			body.add_child(walls)
	else:
		body.add_child(MeshKit.lathe_instance(prof, mat, 72, uv_mode))
		if not holes.is_empty():
			var spots := MeshKit.instance(CymbalHoles.spots_mesh(prof, holes), Materials.plastic(CymbalHoles.SPOT_COLOR, 0.8))
			spots.name = "HoleSpots"
			body.add_child(spots)
	var big_r := Units.to_m(size_in, "in") * 0.5
	if opts.get("rivets", false):
		var rivet_mat := Materials.hardware("brushed")
		for i in 6:
			var ang := TAU * i / 6
			var rr := big_r * 0.85
			var pos := Vector3(sin(ang) * rr, _surface_y(prof, rr) + 0.0004, cos(ang) * rr)
			body.add_child(_placed(MeshKit.sphere(0.0025, rivet_mat, 8), pos))
	if opts.get("inverted", false):
		body.transform = Transform3D(Basis(Vector3.RIGHT, PI), Vector3(0, _top_y(prof), 0))
	if not opts.get("topper", true):
		return root
	# Top felt and wing nut above the bell.
	var cap_y := _top_y(prof)
	if Detail.high():
		_high_topper(root, cap_y, Materials.hardware(opts.get("hardware", "chrome")))
		return root
	var felt := MeshKit.cylinder(0.017, 0.008, Materials.felt(), 16)
	felt.position = Vector3(0, cap_y + 0.004, 0)
	root.add_child(felt)
	var nut := MeshKit.box(Vector3(0.04, 0.012, 0.006), Materials.hardware(opts.get("hardware", "chrome")))
	nut.position = Vector3(0, cap_y + 0.016, 0)
	root.add_child(nut)
	return root


## A felt with rounded edges and a hole for the post (and its sleeve), from
## y = bottom to top.
static func felt(bottom: float, top: float, radius: float = 0.017) -> MeshInstance3D:
	var f := MeshKit.lathe_instance(MeshKit.rounded_outline(0.005, radius, bottom, top, minf(0.002, (top - bottom) * 0.3)), Materials.felt(), 24)
	f.name = "Felt"
	Detail.tag(f, "felt")
	return f


## High detail topper: a rounded felt and a wing nut (a hub with two rounded
## wings) where Normal's felt and nut are.
static func _high_topper(root: Node3D, cap_y: float, hw: Material) -> void:
	root.add_child(felt(cap_y, cap_y + 0.008))
	var nut := Node3D.new()
	nut.name = "WingNut"
	var hub := MeshKit.cylinder(0.0065, 0.009, hw, 16)
	hub.position = Vector3(0, cap_y + 0.0125, 0)
	nut.add_child(hub)
	for sx in [-1.0, 1.0]:
		var tilt := Basis(Vector3.FORWARD, sx * 0.25)  # wings lean up and out
		var wing := MeshKit.box(Vector3(0.011, 0.009, 0.0025), hw)
		wing.transform = Transform3D(tilt, Vector3(sx * 0.0115, cap_y + 0.014, 0))
		nut.add_child(wing)
		var ear := MeshKit.cylinder(0.005, 0.0025, hw, 14)
		ear.transform = Transform3D(tilt * Basis(Vector3.RIGHT, PI * 0.5), Vector3(sx * 0.0155, cap_y + 0.0165, 0))
		nut.add_child(ear)
	root.add_child(Detail.tiny(Detail.tag(nut, "wing_nut")))


## The hole pattern build() opts ask for: "holes" as a pattern name, or true
## for the O-Zone that older kits meant by it.
static func hole_pattern(opts: Dictionary) -> String:
	var h: Variant = opts.get("holes", "none")
	if h is bool:
		return "o_zone" if h else "none"
	return str(h)


static func _placed(n: Node3D, pos: Vector3) -> Node3D:
	n.position = pos
	return n


## Highest point of a profile (the top of the bell).
static func top_y(prof: PackedVector2Array) -> float:
	return _top_y(prof)


## Height of the top surface at radius r.
static func surface_y(prof: PackedVector2Array, r: float) -> float:
	return _surface_y(prof, r)


## Height of the underside at radius r.
static func underside_y(prof: PackedVector2Array, r: float) -> float:
	var i := 1
	while i < prof.size() and prof[i].x >= prof[i - 1].x:
		i += 1
	for j in range(i, prof.size()):
		var a := prof[j - 1]
		var b := prof[j]
		if b.x > a.x:
			break
		if r <= a.x and r >= b.x and a.x > b.x:
			return lerpf(a.y, b.y, (a.x - r) / (a.x - b.x))
	return 0.0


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
