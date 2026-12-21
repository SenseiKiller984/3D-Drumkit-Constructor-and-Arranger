class_name DrumShellHigh
## The High detail drum body (spec §8.3 "Drums"): DrumShell's Normal outside,
## made of the parts a real drum has. A shell with 45° bearing edges and a raw
## wood interior; heads whose collars wrap over the edge into the hoop;
## triple-flange hoops with an ear at every rod, or rounded wood hoops; threaded
## rods with a washer and a square key head, or T-handles through claws on a
## bass drum; lug casings on a gasket held by two screws inside the shell, or
## tube lugs on shallow drums; a vent with a grommet beside a plain badge.
##
## Profiles are drawn in (radius, u): u runs outward from a head's plane, so
## one outline serves the top (side +1) and the bottom (side -1).

const LIP := DrumShell.HOOP_LIP
const CASING := 0.034  # separate lug casing length (Normal's lug length)
const ROD_R := 0.0022
## Triple-flange hoop outline, (radius - r, u): the top flange curls outward,
## the bottom flange flares out to carry the ears. Clockwise.
const FLANGE := [Vector2(-0.0002, 0.005), Vector2(0.0015, 0.0049), Vector2(0.0032, 0.0042),
	Vector2(0.0046, 0.0028), Vector2(0.0048, 0.0014), Vector2(0.004, 0.0004), Vector2(0.0012, 0.0),
	Vector2(0.0012, -0.0058), Vector2(0.004, -0.0066), Vector2(0.0042, -0.008), Vector2(-0.0008, -0.008),
	Vector2(-0.0008, 0.0035), Vector2(-0.0006, 0.0045), Vector2(-0.0002, 0.005)]
const EAR_TOP := -0.0062  # u of an ear's top face


static func build(diameter_in: float, depth_in: float, opts: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "DrumShell"
	var r := Units.to_m(diameter_in, "in") * 0.5
	var h := Units.to_m(depth_in, "in")
	var custom: Material = opts.get("shell_material", null)
	var shell_mat: Material = custom if custom != null else Materials.drum(opts.get("finish", "lacquer"), opts.get("color", Color(0.55, 0.1, 0.1)))
	var hw_finish: String = opts.get("hardware", "chrome")
	var hw := Materials.hardware(hw_finish)
	var wall := clampf(r * 0.04, 0.004, 0.009)
	var hoops: String = opts.get("hoops", "metal")
	var single: bool = opts.get("single", false)
	var sides: Array[float] = [1.0]
	if not single:
		sides.append(-1.0)
	if opts.get("shell", true):
		_shell(root, r, h, wall, shell_mat, custom)
	for side in sides:
		var kind: String = opts.get("top_head" if side > 0 else "bottom_head", "coated")
		if kind != "none":
			_head(root, r, side * h * 0.5, side, kind)
		_hoop(root, r, side * h * 0.5, side, hoops, hw, shell_mat)
	if opts.get("lugs", true):
		var g := {"r": r, "h": h, "wall": wall, "hw": hw, "thread": Pbr.threaded(hw_finish), "hoops": hoops,
			"claws": opts.get("claws", false), "meshes": {}}
		_lugs(root, g, DrumShell.lug_count(diameter_in), sides, single)
	if opts.get("vent", true):
		_vent(root, r, h, wall, hw)
	return root


## `profile` in (radius, u) placed at the head plane y on `side`; mirrored
## outlines are reversed so their outside still faces out.
static func _at(profile: PackedVector2Array, y: float, side: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in profile:
		out.append(Vector2(p.x, y + side * p.y))
	if side < 0:
		out.reverse()
	return out


static func _shell(root: Node3D, r: float, h: float, wall: float, shell_mat: Material, custom: Material) -> void:
	var ro := r - 0.0015
	var peak := ro - 0.001  # bearing edge peak, just in from the outside
	var ri := r - wall
	var cut := peak - ri  # the 45° cut drops as far as it runs in
	var top := h * 0.5
	var outside := MeshKit.lathe_instance(PackedVector2Array([Vector2(peak, top), Vector2(ro, top - 0.001),
		Vector2(ro, -top + 0.001), Vector2(peak, -top)]), shell_mat, 56, "length")
	outside.name = "Shell"
	root.add_child(outside)
	var inside := MeshKit.lathe_instance(PackedVector2Array([Vector2(peak, -top), Vector2(ri, -top + cut),
		Vector2(ri, top - cut), Vector2(peak, top)]), custom if custom != null else Pbr.surface("shell_interior"), 56, "length")
	inside.name = "Interior"
	root.add_child(Detail.tag(inside, "shell_interior"))


static func _head(root: Node3D, r: float, y: float, side: float, kind: String) -> void:
	var mat := Materials.head(kind)
	var lift := 0.0012
	var head := MeshKit.lathe_instance(_at(PackedVector2Array([Vector2(0, lift), Vector2(r - 0.0035, lift)]), y, side), mat, 48)
	head.name = "TopHead" if side > 0 else "BottomHead"
	root.add_child(head)
	# The film turns down over the bearing edge, between shell and hoop.
	var collar := MeshKit.lathe_instance(_at(PackedVector2Array([Vector2(r - 0.0035, lift), Vector2(r - 0.0022, lift - 0.0002),
		Vector2(r - 0.0013, lift - 0.0012), Vector2(r - 0.0011, lift - 0.0025), Vector2(r - 0.0011, -0.0073)]), y, side), mat, 48)
	collar.name = "Collar"
	root.add_child(Detail.tag(collar, "head_collar"))


static func _hoop(root: Node3D, r: float, y: float, side: float, kind: String, hw: Material, shell_mat: Material) -> void:
	if kind == "none":
		return
	var p: PackedVector2Array
	if kind == "wood":
		p = MeshKit.rounded_outline(r - 0.0008, r + 0.008, -0.012, LIP, 0.0025)
	else:
		for q: Vector2 in FLANGE:
			p.append(Vector2(r + q.x, q.y))
	var hoop := MeshKit.lathe_instance(_at(p, y, side), shell_mat if kind == "wood" else hw, 56)
	hoop.name = "Hoop"
	root.add_child(hoop)


static func _lugs(root: Node3D, g: Dictionary, count: int, sides: Array[float], single: bool) -> void:
	var r: float = g["r"]
	var h: float = g["h"]
	var wood: bool = g["hoops"] == "wood"
	var claws: bool = g["claws"]
	var hoop_out := r + (0.008 if wood else 0.0048)
	var hoop_low := -0.012 if wood else -0.008
	g["hoop_out"] = hoop_out
	g["claw_low"] = hoop_low + 0.003  # a claw's tab hangs at the hoop's lower edge
	g["rod_r"] = hoop_out + 0.0045 if claws else r + 0.0075
	var separate := single or h > Units.to_m(7.5, "in")
	var span := maxf(h - 0.03, 0.02)
	# u of a rod's lower end, where it meets its swivel nut.
	var nut_u := -0.021 if separate else span * 0.5 - h * 0.5
	var top_u: float = g["claw_low"] + 0.0008 if claws else EAR_TOP + 0.0008
	g["nut_u"] = nut_u
	g["rod"] = MeshKit.rod_mesh(top_u - nut_u, ROD_R, 8)
	g["top_u"] = top_u
	if separate:
		g["casing"] = _casing_mesh()
	for i in count:
		var ang := TAU * (float(i) + 0.5) / float(count)
		var dir := Vector3(sin(ang), 0, cos(ang))
		var face := Basis(Vector3.UP, ang)  # local +Z out along dir, +X along the shell
		if separate:
			for side in sides:
				_casing(root, g, dir, face, side)
		else:
			_tube_lug(root, g, dir, face, span)
		for side in sides:
			_rod(root, g, dir, face, side, separate)


## Where (radius ρ, u) is, along `dir` on `side`.
static func _pos(g: Dictionary, dir: Vector3, side: float, rho: float, u: float) -> Vector3:
	return dir * rho + Vector3(0, side * (g["h"] * 0.5 + u), 0)


## A new instance of a mesh shared by every part of the same shape on this
## drum: `make` builds the part once (a MeshKit instance) the first time.
static func _part(g: Dictionary, key: String, make: Callable) -> MeshInstance3D:
	var cache: Dictionary = g["meshes"]
	if not cache.has(key):
		var t: MeshInstance3D = make.call()
		cache[key] = [t.mesh, t.material_override]
		t.free()
	var mi := MeshInstance3D.new()
	mi.mesh = cache[key][0]
	mi.material_override = cache[key][1]
	return mi


static func _box(g: Dictionary, size: Vector3, mat: Material, basis: Basis, pos: Vector3) -> MeshInstance3D:
	var b := _part(g, "box:%s:%d" % [size, mat.get_instance_id()], func() -> MeshInstance3D: return MeshKit.box(size, mat))
	b.transform = Transform3D(basis, pos)
	return b


## A hardware cylinder along +Y at pos (radius, height, segments as MeshKit.cylinder).
static func _cyl(g: Dictionary, radius: float, height: float, segments: int, basis: Basis, pos: Vector3) -> MeshInstance3D:
	var c := _part(g, "cyl:%f:%f:%d" % [radius, height, segments], func() -> MeshInstance3D: return MeshKit.cylinder(radius, height, g["hw"], segments))
	c.transform = Transform3D(basis, pos)
	return c


## A hardware rod from a to b (as MeshKit.tube).
static func _tube(g: Dictionary, a: Vector3, b: Vector3, radius: float, segments: int) -> MeshInstance3D:
	var length := a.distance_to(b)
	var t := _part(g, "tube:%f:%f:%d" % [length, radius, segments], func() -> MeshInstance3D: return MeshKit.tube(Vector3.ZERO, Vector3.UP * length, radius, g["hw"], segments))
	t.transform = Transform3D(Socket.frame(Vector3.ZERO, (b - a).normalized()).basis, (a + b) * 0.5)
	return t


static func _casing_mesh() -> ArrayMesh:
	var l := CASING * 0.5
	return MeshKit.lathe(PackedVector2Array([Vector2(0, l), Vector2(0.003, l), Vector2(0.0048, l - 0.002),
		Vector2(0.0058, l - 0.007), Vector2(0.006, 0.0), Vector2(0.0058, -l + 0.007), Vector2(0.0048, -l + 0.002),
		Vector2(0.003, -l), Vector2(0, -l)]), 12)


## A cast lug casing on its gasket, at the rod's radius so the rod enters it
## straight, with its two mounting screws inside the shell.
static func _casing(root: Node3D, g: Dictionary, dir: Vector3, face: Basis, side: float) -> void:
	var rod_r: float = g["rod_r"]
	var uc := -0.015 - CASING * 0.5
	var lug := Node3D.new()
	lug.name = "Lug"
	var casing := MeshInstance3D.new()
	casing.mesh = g["casing"]
	casing.material_override = g["hw"]
	casing.position = _pos(g, dir, side, rod_r, uc)
	lug.add_child(casing)
	_mount(lug, g, dir, face, side, uc, CASING * 0.7)
	root.add_child(Detail.tag(lug, "lug_body"))
	for du in [CASING * 0.3, -CASING * 0.3]:
		_screw(root, g, dir, face, side, uc + du)


## The block joining a lug to the shell, on its rubber gasket.
static func _mount(lug: Node3D, g: Dictionary, dir: Vector3, face: Basis, side: float, u: float, tall: float) -> void:
	var r: float = g["r"]
	var rod_r: float = g["rod_r"]
	var inner := r - 0.0007
	lug.add_child(_box(g, Vector3(0.0075, tall, rod_r - inner), g["hw"], face, _pos(g, dir, side, (rod_r + inner) * 0.5, u)))
	lug.add_child(_box(g, Vector3(0.0105, tall * 1.2, 0.0008), Materials.rubber(), face, _pos(g, dir, side, r - 0.0011, u)))


static func _screw(root: Node3D, g: Dictionary, dir: Vector3, face: Basis, side: float, u: float) -> void:
	var s := _cyl(g, 0.0028, 0.0012, 10, face * Basis(Vector3.RIGHT, PI * 0.5), _pos(g, dir, side, g["r"] - g["wall"] - 0.0005, u))
	root.add_child(Detail.tiny(Detail.tag(s, "lug_screw")))


## A long tube lug on two posts (shallow drums), one rod in each end.
static func _tube_lug(root: Node3D, g: Dictionary, dir: Vector3, face: Basis, span: float) -> void:
	var rod_r: float = g["rod_r"]
	var lug := Node3D.new()
	lug.name = "Lug"
	lug.add_child(_tube(g, dir * rod_r + Vector3(0, -(span * 0.5 - 0.003), 0), dir * rod_r + Vector3(0, span * 0.5 - 0.003, 0), 0.004, 14))
	for side in [1.0, -1.0]:
		var u: float = g["nut_u"] - 0.009
		_mount(lug, g, dir, face, side, u, 0.008)
		_screw(root, g, dir, face, side, u)
	root.add_child(Detail.tag(lug, "lug_body"))


## One tension rod: threaded shaft from its head (on an ear, or on a claw's
## tab) down into a swivel nut in the lug, with a washer under the head.
static func _rod(root: Node3D, g: Dictionary, dir: Vector3, face: Basis, side: float, separate: bool) -> void:
	var rod_r: float = g["rod_r"]
	var hw: Material = g["hw"]
	var top_u: float = g["top_u"]
	var nut_u: float = g["nut_u"]
	var rod := Node3D.new()
	rod.name = "Rod"
	rod.add_child(MeshKit.along(g["rod"], _pos(g, dir, side, rod_r, top_u), _pos(g, dir, side, rod_r, nut_u), g["thread"]))
	if g["claws"]:
		# T-handle: a stem up beside the hoop and a bar along it, below the hoop's top.
		var bar_u := LIP - 0.0022
		rod.add_child(_tube(g, _pos(g, dir, side, rod_r, top_u), _pos(g, dir, side, rod_r, bar_u), 0.003, 10))
		var along := face * Vector3.RIGHT
		var bar := _pos(g, dir, side, rod_r, bar_u)
		rod.add_child(_tube(g, bar - along * 0.011, bar + along * 0.011, 0.0022, 10))
		root.add_child(Detail.tiny(Detail.tag(_claw(g, dir, face, side), "claw")))
	else:
		rod.add_child(_box(g, Vector3(0.0058, 0.006, 0.0058), hw, face, _pos(g, dir, side, rod_r, top_u + 0.003)))
		if g["hoops"] != "wood":
			root.add_child(Detail.tag(_ear(g, dir, face, side), "hoop_ear"))
	root.add_child(Detail.tag(rod, "tension_rod"))
	var washer := _cyl(g, 0.0042, 0.0008, 14, Basis(), _pos(g, dir, side, rod_r, top_u - 0.0004))
	root.add_child(Detail.tiny(Detail.tag(washer, "rod_washer")))
	var long := 0.006 if separate else 0.004
	var nut := _cyl(g, 0.0032 if separate else 0.0047, long, 12, Basis(), _pos(g, dir, side, rod_r, nut_u - long * 0.5))
	root.add_child(Detail.tiny(Detail.tag(nut, "swivel_nut")))


## A tab on the bottom flange, rounded at the rod.
static func _ear(g: Dictionary, dir: Vector3, face: Basis, side: float) -> Node3D:
	var r: float = g["r"]
	var rod_r: float = g["rod_r"]
	var u := EAR_TOP - 0.0009
	var ear := Node3D.new()
	ear.name = "Ear"
	ear.add_child(_box(g, Vector3(0.009, 0.0018, rod_r - (r + 0.003)), g["hw"], face, _pos(g, dir, side, (rod_r + r + 0.003) * 0.5, u)))
	ear.add_child(_cyl(g, 0.0045, 0.0018, 16, Basis(), _pos(g, dir, side, rod_r, u)))
	return ear


## A claw: hooks over the hoop's top edge, lies against its outside and
## carries the rod on a tab at its lower edge.
static func _claw(g: Dictionary, dir: Vector3, face: Basis, side: float) -> Node3D:
	var o: float = g["hoop_out"]
	var low: float = g["claw_low"]
	var hw: Material = g["hw"]
	var claw := Node3D.new()
	claw.name = "Claw"
	claw.add_child(_box(g, Vector3(0.012, 0.0015, 0.006), hw, face, _pos(g, dir, side, o - 0.0015, LIP + 0.00075)))
	var face_top := LIP + 0.0015
	var face_low := low - 0.0018
	claw.add_child(_box(g, Vector3(0.012, face_top - face_low, 0.0015), hw, face, _pos(g, dir, side, o + 0.00105, (face_top + face_low) * 0.5)))
	claw.add_child(_box(g, Vector3(0.01, 0.0018, 0.0082), hw, face, _pos(g, dir, side, o + 0.0003 + 0.0041, low - 0.0009)))
	return claw


static func _vent(root: Node3D, r: float, h: float, wall: float, hw: Material) -> void:
	var y := h * 0.15
	var ro := r - 0.0015
	var out := Basis(Vector3.RIGHT, PI * 0.5)  # a cylinder's axis out through the shell at angle 0
	var hole := MeshKit.cylinder(0.0042, wall + 0.0002, Materials.plastic(Color(0.01, 0.01, 0.01), 0.9), 16)
	hole.transform = Transform3D(out, Vector3(0, y, r - wall * 0.5 - 0.0004))
	root.add_child(hole)
	var grommet := MeshKit.ring(0.0053, 0.0011, hw, 20)
	grommet.transform = Transform3D(out, Vector3(0, y, ro + 0.0006))
	root.add_child(Detail.tag(grommet, "vent_grommet"))
	# A plain upright oval beside the vent, smaller on shallow drums.
	var bh := minf(0.011, h * 0.12)
	var a := (bh * 0.65 + 0.0095) / ro
	var badge := MeshKit.oval_disc(bh * 0.65, bh, 0.0012, Materials.hardware("brushed"), 32)
	badge.transform = Transform3D(Basis(Vector3.UP, a) * out, Vector3(sin(a), 0, cos(a)) * (ro + 0.0007) + Vector3(0, y, 0))
	root.add_child(Detail.tag(badge, "badge"))
