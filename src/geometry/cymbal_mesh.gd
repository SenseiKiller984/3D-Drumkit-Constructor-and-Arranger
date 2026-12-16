class_name CymbalMesh
## Cymbal profiles and meshes. The cymbal rests with the underside of its bell
## at the origin (where it sits on the felt); bell up +Y.

const HOLE_R := 0.0065
const RIVET_R := 0.0025
## Shapes drawn without lathe grooves, whatever the finish.
const UNLATHED := ["zil_bel"]
const JINGLE_D := 1.5 * 0.0254
const CHAIN_ANGLES := [90.0, 210.0]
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
	"clash": [0.2, 0.016, 0.014, 0.0, 0.0],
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
## means "o_zone"), low_volume (bool: perforated all over and grey), jingles
## (bool), chain (bool: a chain sizzler), inverted (bool), hardware (finish for
## the wing nut), topper (bool, default true: top felt and wing nut above the
## bell). Holes are painted in Normal detail and cut through in High
## (CymbalHoles). Jingles and the chain lie on whichever face is up.
static func build(kind: String, size_in: float, weight: String, finish: String, opts: Dictionary = {}) -> Node3D:
	var root := Node3D.new()
	root.name = "Cymbal"
	var body := Node3D.new()
	root.add_child(body)
	var mat := Materials.cymbal(finish, not UNLATHED.has(kind))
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
		var rr := big_r * 0.85
		for ang in rivet_angles(holes, rr):
			var pos := Vector3(sin(ang) * rr, _surface_y(prof, rr) + 0.0004, cos(ang) * rr)
			body.add_child(_placed(MeshKit.sphere(RIVET_R, rivet_mat, 8), pos))
	var inverted: bool = opts.get("inverted", false)
	if inverted:
		body.transform = Transform3D(Basis(Vector3.RIGHT, PI), Vector3(0, _top_y(prof), 0))
	if opts.get("jingles", false):
		_jingles(root, prof, size_in, inverted)
	if opts.get("chain", false):
		_chain(root, prof, big_r, inverted)
	if opts.get("topper", true):
		topper(root, _top_y(prof), opts.get("hardware", "chrome"))
	return root


## The top felt and wing nut on a post above cap_y (a cymbal's bell top).
static func topper(root: Node3D, cap_y: float, hardware: String) -> void:
	if Detail.high():
		_high_topper(root, cap_y, Materials.hardware(hardware))
		return
	var felt := MeshKit.cylinder(0.017, 0.008, Materials.felt(), 16)
	felt.position = Vector3(0, cap_y + 0.004, 0)
	root.add_child(felt)
	var nut := MeshKit.box(Vector3(0.04, 0.012, 0.006), Materials.hardware(hardware))
	nut.position = Vector3(0, cap_y + 0.016, 0)
	root.add_child(nut)


## Height of the face that is up at radius r: the top surface, or on an
## upside-down cymbal its underside turned over.
## The six rivets' angles on the ring of radius rr: evenly spaced, each moved
## along the ring, within its own sixth, to the nearest spot at least 1 mm
## clear of every hole's edge (it stays put if no such spot is found).
static func rivet_angles(holes: Array[Vector3], rr: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var step := deg_to_rad(1.0)
	var reach := int(floor(PI / 6.0 / step)) - 1
	for i in 6:
		var base := TAU * i / 6
		var best := base
		for k in reach * 2 + 1:
			var off := (k + 1) / 2 * step * (1.0 if k % 2 == 1 else -1.0)
			if _rivet_clear(holes, rr, base + off):
				best = base + off
				break
		out.append(best)
	return out


static func _rivet_clear(holes: Array[Vector3], rr: float, ang: float) -> bool:
	var p := Vector2(sin(ang), cos(ang)) * rr
	for h in holes:
		if p.distance_to(Vector2(h.x, h.y)) < h.z + RIVET_R + 0.001:
			return false
	return true


static func _upper_y(prof: PackedVector2Array, r: float, inverted: bool) -> float:
	return _top_y(prof) - underside_y(prof, r) if inverted else _surface_y(prof, r)


## Jingle pairs on pins through the bow at 0.84 R: 3 under 12 in, 4 under
## 18 in, else 6, evenly spaced and turned half a step from +Z, each pair
## lying along the bow and clear of it.
static func _jingles(root: Node3D, prof: PackedVector2Array, size_in: float, inverted: bool) -> void:
	var big_r := Units.to_m(size_in, "in") * 0.5
	var pairs := 3 if size_in < 12.0 else (4 if size_in < 18.0 else 6)
	var rr := 0.84 * big_r
	var jr := JINGLE_D * 0.5
	var hw := Materials.hardware("chrome")
	var high := Detail.high()
	var y := _upper_y(prof, rr, inverted)
	var slope := (_upper_y(prof, rr + 0.002, inverted) - _upper_y(prof, rr - 0.002, inverted)) / 0.004
	# How far the bow rises above the tangent across the jingle (an upturn).
	var rise := 0.0
	for d in [-jr, -jr * 0.5, jr * 0.5, jr]:
		var r := clampf(rr + d, HOLE_R, big_r - 0.0025)
		rise = maxf(rise, _upper_y(prof, r, inverted) - (y + slope * (r - rr)))
	var lift := rise + 0.001
	for i in pairs:
		var a := TAU * (i + 0.5) / pairs
		var dir := Vector3(sin(a), 0, cos(a))
		var up := (Vector3.UP - dir * slope).normalized()
		var tilt := Basis(Quaternion(Vector3.UP, up))
		var at := dir * rr + Vector3.UP * y
		if not high:
			var disc := MeshKit.cylinder(jr, 0.003, hw, 16)
			disc.transform = Transform3D(tilt, at + up * (lift + 0.003))
			disc.name = "Jingles"
			root.add_child(disc)
			continue
		var jingle := _jingle_mesh()
		var pin := MeshKit.shared("cymbal_jingle_pin", func() -> Mesh: return MeshKit.rod_mesh(0.011, 0.0009, 6))
		root.add_child(Detail.tiny(Detail.tag(MeshKit.instance(pin, hw, Transform3D(tilt, at + up * 0.0035)), "jingle_pin")))
		# A pair, cupped toward each other.
		var low := Transform3D(tilt * Basis(Vector3.RIGHT, PI), at + up * (lift + 0.0018))
		root.add_child(Detail.tag(MeshKit.instance(jingle, hw, low), "jingle"))
		root.add_child(Detail.tag(MeshKit.instance(jingle, hw, Transform3D(tilt, at + up * (lift + 0.0048))), "jingle"))


## A jingle JINGLE_D across: a dished disc with a centre hole, domed up.
static func _jingle_mesh() -> Mesh:
	return MeshKit.shared("cymbal_jingle", func() -> Mesh:
		var k := JINGLE_D * 0.5 / 0.018
		var pts := PackedVector2Array()
		for p in [Vector2(0.0025, 0.0018), Vector2(0.008, 0.0016), Vector2(0.014, 0.0008), Vector2(0.018, 0.0), Vector2(0.018, -0.0006),
				Vector2(0.014, 0.0002), Vector2(0.008, 0.001), Vector2(0.0025, 0.0012), Vector2(0.0025, 0.0018)]:
			pts.append(Vector2(p.x * k, p.y))
		return MeshKit.lathe(pts, 32))


## A chain sizzler: strands at CHAIN_ANGLES hung from the post under the wing
## nut, lying on the bow from 0.12 R to the edge and drooping 2 cm past it.
## Normal: a thin tube; High: ball chain beads (one shared bead, one mesh a
## strand, tiny).
static func _chain(root: Node3D, prof: PackedVector2Array, big_r: float, inverted: bool) -> void:
	var high := Detail.high()
	var rad := 0.0015 if high else 0.001
	var cap := _top_y(prof)
	var r0 := maxf(0.12 * big_r, 0.022)
	var r_end := big_r - 0.0025
	var hw := Materials.hardware("chrome")
	for deg in CHAIN_ANGLES:
		var a := deg_to_rad(deg)
		var dir := Vector3(sin(a), 0, cos(a))
		var path := PackedVector3Array()
		# From beside the post, over the felt, down to where it lands.
		var start := Vector2(0.007, cap + 0.009)
		var land := Vector2(r0, _upper_y(prof, r0, inverted) + rad)
		for i in 8:
			var f := i / 8.0
			var r := lerpf(start.x, land.x, f)
			var y := maxf(lerpf(start.y, land.y, f * f), _upper_y(prof, r, inverted) + rad)
			if r < 0.019:
				y = maxf(y, cap + 0.008 + rad)
			path.append(dir * r + Vector3.UP * y)
		var n := maxi(8, ceili((r_end - r0) / 0.006))
		for i in n + 1:
			var r := lerpf(r0, r_end, float(i) / n)
			path.append(dir * r + Vector3.UP * (_upper_y(prof, r, inverted) + rad))
		var ey := _upper_y(prof, r_end, inverted) + rad
		for d in [Vector2(0.0045, -0.003), Vector2(0.0065, -0.01), Vector2(0.0075, -0.02)]:
			path.append(dir * (big_r + d.x) + Vector3.UP * (ey + d.y))
		var strand: MeshInstance3D
		if high:
			strand = MeshKit.instance(_beads(path, 0.0036), hw)
			Detail.tiny(strand)
		else:
			strand = MeshKit.instance(MeshKit.tube_path(path, rad, 6), hw)
		strand.name = "Chain"
		root.add_child(Detail.tag(strand, "chain"))


## One mesh of ball-chain beads every `pitch` along `path`.
static func _beads(path: PackedVector3Array, pitch: float) -> ArrayMesh:
	var bead: Mesh = MeshKit.shared("chain_bead", func() -> Mesh:
		var sm := SphereMesh.new()
		sm.radius = 0.0015
		sm.height = 0.003
		sm.radial_segments = 8
		sm.rings = 4
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, sm.get_mesh_arrays())
		return m)
	var src := bead.surface_get_arrays(0)
	var sv: PackedVector3Array = src[Mesh.ARRAY_VERTEX]
	var sn: PackedVector3Array = src[Mesh.ARRAY_NORMAL]
	var st: PackedFloat32Array = src[Mesh.ARRAY_TANGENT]
	var su: PackedVector2Array = src[Mesh.ARRAY_TEX_UV]
	var si: PackedInt32Array = src[Mesh.ARRAY_INDEX]
	var centres := PackedVector3Array()
	var carry := 0.0
	centres.append(path[0])
	for i in range(1, path.size()):
		var seg := path[i] - path[i - 1]
		var length := seg.length()
		var at := pitch - carry
		while at <= length:
			centres.append(path[i - 1] + seg * (at / length))
			at += pitch
		carry = length - (at - pitch)
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var tans := PackedFloat32Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	for c in centres:
		var base := verts.size()
		for v in sv:
			verts.append(v + c)
		norms.append_array(sn)
		tans.append_array(st)
		uvs.append_array(su)
		for k in si:
			idx.append(base + k)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TANGENT] = tans
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.set_meta("tangents", true)
	return mesh


## A hi-hat jingle ring, 6.3 in across with 6 jingle pairs, centred on the
## clutch at height y on three spokes.
static func jingle_ring(y: float) -> Node3D:
	var ring := Node3D.new()
	ring.name = "JingleRing"
	ring.position = Vector3(0, y, 0)
	var high := Detail.high()
	var black := Materials.plastic(Color(0.08, 0.08, 0.09), 0.5)
	var hw := Materials.hardware("chrome")
	var ri := 0.052
	var ro := 0.062
	var jr := 0.018
	var frame := MeshKit.rounded_outline(ri, ro, -0.007, 0.007, 0.002) if high else PackedVector2Array([
		Vector2(ro, 0.007), Vector2(ro, -0.007), Vector2(ri, -0.007), Vector2(ri, 0.007), Vector2(ro, 0.007)])
	ring.add_child(MeshKit.lathe_instance(frame, black, 40))
	for i in 3:
		var a := TAU * (i + 1.0 / 12.0) / 3.0
		var dir := Vector3(sin(a), 0, cos(a))
		ring.add_child(MeshKit.tube(dir * 0.011, dir * (ri + 0.002), 0.003, black, 8))
	for i in 6:
		var a := TAU * (i + 0.5) / 6.0
		var at := Vector3(sin(a), 0, cos(a)) * (0.0800 - jr)
		if not high:
			ring.add_child(_placed(MeshKit.cylinder(jr, 0.004, hw, 16), at))
			continue
		var jingle := MeshKit.shared("jingle", func() -> Mesh:
			return MeshKit.lathe(PackedVector2Array([Vector2(0.0025, 0.0018), Vector2(0.008, 0.0016), Vector2(0.014, 0.0008),
				Vector2(0.018, 0.0), Vector2(0.018, -0.0006), Vector2(0.014, 0.0002), Vector2(0.008, 0.001),
				Vector2(0.0025, 0.0012), Vector2(0.0025, 0.0018)]), 32))
		var pin := MeshKit.shared("jingle_pin", func() -> Mesh: return MeshKit.rod_mesh(0.018, 0.0009, 6))
		ring.add_child(Detail.tiny(Detail.tag(MeshKit.instance(pin, hw, MeshKit.at(at)), "jingle_pin")))
		ring.add_child(Detail.tag(MeshKit.instance(jingle, hw, MeshKit.at(at + Vector3(0, 0.0012, 0))), "jingle"))
		ring.add_child(Detail.tag(MeshKit.instance(jingle, hw, Transform3D(Basis(Vector3.RIGHT, PI), at - Vector3(0, 0.0012, 0))), "jingle"))
	return ring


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
