class_name StandKit
## Shared stand hardware pieces. Sizes in centimetres where named *_cm.

const TILTER_POST := 0.028  # height from the tilter knuckle to where a cymbal rests
const TUBE_R := [0.0125, 0.0105, 0.0085]


## Three legs meeting a collar at base_height_cm, feet on a circle of
## spread_cm diameter, legs at 0°, 120° and 240° measured from local +Z.
static func tripod(spread_cm: float, base_height_cm: float, finish: String, braced: String = "double", flat: bool = false) -> Node3D:
	var root := Node3D.new()
	root.name = "Tripod"
	var mat := Materials.hardware(finish)
	var rubber := Materials.rubber()
	var big_r := Units.to_m(spread_cm, "cm") * 0.5
	var base_h := Units.to_m(base_height_cm, "cm")
	var collar := MeshKit.cylinder(0.019, 0.04, mat, 20)
	collar.position = Vector3(0, base_h - 0.02, 0)
	root.add_child(collar)
	var low_collar_y := base_h * 0.42
	var low := MeshKit.cylinder(0.017, 0.025, mat, 20)
	low.position = Vector3(0, low_collar_y, 0)
	root.add_child(low)
	root.add_child(MeshKit.tube(Vector3(0, low_collar_y, 0), Vector3(0, base_h, 0), TUBE_R[0], mat))
	for i in 3:
		var ang := TAU * i / 3.0
		var dir := Vector3(sin(ang), 0, cos(ang))
		var side := Vector3(dir.z, 0, -dir.x)
		var top := dir * 0.022 + Vector3(0, base_h - 0.03, 0)
		var foot := dir * (big_r - 0.015) + Vector3(0, 0.012, 0)
		if flat:
			var knee := dir * (big_r * 0.35) + Vector3(0, base_h * 0.25, 0)
			root.add_child(MeshKit.tube(top, knee, 0.007, mat, 8))
			var flat_leg := MeshKit.box(Vector3(0.025, 0.008, big_r * 0.68), mat)
			flat_leg.transform = Transform3D(Basis.looking_at(-dir, Vector3.UP), dir * (big_r * 0.66) + Vector3(0, 0.006, 0))
			root.add_child(flat_leg)
			root.add_child(MeshKit.tube(knee, dir * (big_r * 0.45) + Vector3(0, 0.01, 0), 0.007, mat, 8))
			if Detail.high():
				root.add_child(Detail.tag(_hinge(dir, side, top + dir * 0.002, 0.02, 0.016, mat), "leg_hinge"))
				var shoe := MeshKit.box(Vector3(0.027, 0.011, 0.022), rubber)
				shoe.transform = Transform3D(Basis.looking_at(-dir, Vector3.UP), dir * (big_r - 0.011) + Vector3(0, 0.0055, 0))
				shoe.name = "RubberFoot"
				root.add_child(Detail.tag(shoe, "rubber_foot"))
			continue
		var legs := [Vector3.ZERO] if braced != "double" else [side * 0.0065, -side * 0.0065]
		var leg_r := 0.0075 if braced != "double" else 0.0055
		for off in legs:
			root.add_child(MeshKit.tube(top + off, foot + off, leg_r, mat, 8))
		var brace_to := top.lerp(foot, 0.55)
		var brace_from := dir * 0.018 + Vector3(0, low_collar_y, 0)
		for off in legs:
			root.add_child(MeshKit.tube(brace_from + off, brace_to + off, 0.0045, mat, 6))
		if Detail.high():
			var width := (0.0065 + leg_r) * 2.0 + 0.004 if braced == "double" else leg_r * 2.0 + 0.005
			root.add_child(Detail.tag(_hinge(dir, side, top + dir * 0.002, width, 0.016, mat), "leg_hinge"))
			root.add_child(Detail.tag(_hinge(dir, side, brace_from + dir * 0.002, width, 0.012, mat), "brace_hinge"))
			# The brace meets the leg on one more rivet, each side.
			var brace_w := width if braced == "double" else 0.0
			root.add_child(rivet(brace_to + side * (brace_w * 0.5 + 0.004), side, mat))
			root.add_child(rivet(brace_to - side * (brace_w * 0.5 + 0.004), -side, mat))
			root.add_child(rubber_foot(foot))
			continue
		var pad := MeshKit.cylinder(0.013, 0.012, rubber, 12)
		pad.position = Vector3(foot.x, 0.006, foot.z)
		root.add_child(pad)
	return root


## A bracket on a stand's collar holding a leg (or brace) on a riveted pin
## that runs along `side`: one rivet head on each cheek.
static func _hinge(dir: Vector3, side: Vector3, at: Vector3, width: float, height: float, mat: Material) -> Node3D:
	var n := Node3D.new()
	n.name = "Hinge"
	var b := MeshKit.box(Vector3(width, height, 0.014), mat)
	b.transform = Transform3D(Basis(side, Vector3.UP, dir), at)
	n.add_child(b)
	for s in [1.0, -1.0]:
		n.add_child(rivet(at + side * (s * width * 0.5), side * s, mat))
	return n


## A domed rivet head sitting on a face at `at`, facing `out`.
static func rivet(at: Vector3, out: Vector3, mat: Material) -> Node3D:
	var mesh := _shared("rivet", func() -> Mesh:
		return MeshKit.lathe(PackedVector2Array([Vector2(0, 0.0018), Vector2(0.0012, 0.0016), Vector2(0.0022, 0.0009),
			Vector2(0.0027, 0.0), Vector2(0.0027, -0.0007), Vector2(0, -0.0007)]), 12))
	var r := MeshInstance3D.new()
	r.mesh = mesh
	r.material_override = mat
	# The head's rim sits on the face; its shank (below y = 0) goes in.
	r.transform = Socket.frame(at, out)
	r.name = "Rivet"
	return Detail.tiny(Detail.tag(r, "rivet"))


## A moulded rubber foot standing on the floor under `at`.
static func rubber_foot(at: Vector3, radius := 0.014, height := 0.014) -> Node3D:
	var f := MeshKit.lathe_instance(PackedVector2Array([Vector2(0, height), Vector2(radius * 0.62, height),
		Vector2(radius * 0.8, height * 0.82), Vector2(radius * 0.97, height * 0.42), Vector2(radius, height * 0.18),
		Vector2(radius * 0.94, 0.0), Vector2(0, 0.0)]), Materials.rubber(), 24)
	f.position = Vector3(at.x, 0.0, at.z)
	f.name = "RubberFoot"
	return Detail.tag(f, "rubber_foot")


## One shared mesh per name, made by `make` the first time it is asked for.
## Only High detail asks, so each is built at High's segment counts.
static var _meshes: Dictionary = {}


static func _shared(key: String, make: Callable) -> Mesh:
	if not _meshes.has(key):
		_meshes[key] = make.call()
	return _meshes[key]


## Telescoping vertical tubes from the floor up to height_cm, with memory locks.
static func telescoping(height_cm: float, finish: String, sections: int = 3) -> Node3D:
	var root := Node3D.new()
	root.name = "Tubes"
	var mat := Materials.hardware(finish)
	var h := Units.to_m(height_cm, "cm")
	var n := 2 if h < 0.5 else clampi(sections, 1, 3)
	var bounds: Array[float] = [0.0]
	for i in range(1, n):
		bounds.append(h * float(i) / n + 0.03)
	bounds.append(h)
	for i in n:
		var a := maxf(bounds[i] - (0.04 if i > 0 else 0.0), 0.0)
		root.add_child(MeshKit.tube(Vector3(0, a, 0), Vector3(0, bounds[i + 1], 0), TUBE_R[i], mat, 14))
		if i > 0:
			var lock := MeshKit.cylinder(TUBE_R[i - 1] + 0.004, 0.026, mat, 16)
			lock.position = Vector3(0, bounds[i] - 0.013, 0)
			root.add_child(lock)
			root.add_child(wing_bolt(finish, Vector3(0, bounds[i] - 0.013, TUBE_R[i - 1] + 0.004), Vector3(0, 0, 1)))
			if Detail.high():
				# A nylon bushing where the inner tube leaves the joint, and a
				# memory lock resting on it.
				var bush := MeshKit.lathe_instance(PackedVector2Array([Vector2(TUBE_R[i], bounds[i] + 0.005),
					Vector2(TUBE_R[i] + 0.0012, bounds[i] + 0.005), Vector2(TUBE_R[i - 1] + 0.0015, bounds[i] + 0.001),
					Vector2(TUBE_R[i - 1] + 0.0015, bounds[i]), Vector2(TUBE_R[i], bounds[i])]), _nylon(), 32)
				bush.name = "Bushing"
				root.add_child(Detail.tag(bush, "bushing"))
				root.add_child(memory_lock(Vector3(0, bounds[i] + 0.005, 0), Vector3.UP, TUBE_R[i], finish))
	if Detail.high():
		root.add_child(end_cap(Vector3(0, h, 0), Vector3.UP, TUBE_R[n - 1]))
	return root


static func _nylon() -> Material:
	return Materials.plastic(Color(0.06, 0.06, 0.065), 0.45)


## A memory lock: a hinged collar clamped round a tube of `tube_r` by a key
## bolt, its bottom at `at`, the tube running along `axis`.
static func memory_lock(at: Vector3, axis: Vector3, tube_r: float, finish: String) -> Node3D:
	var n := Node3D.new()
	n.name = "MemoryLock"
	n.transform = Socket.frame(at, axis)
	var mat := Materials.hardware(finish)
	var o := tube_r + 0.0045
	var collar := MeshKit.lathe_instance(PackedVector2Array([Vector2(tube_r, 0.013), Vector2(o - 0.001, 0.013),
		Vector2(o, 0.012), Vector2(o, 0.001), Vector2(o - 0.001, 0.0), Vector2(tube_r, 0.0), Vector2(tube_r, 0.013)]), mat, 32)
	n.add_child(collar)
	# The hinge knuckle on one side, the clamping ears on the other.
	var knuckle := MeshKit.cylinder(0.0028, 0.013, mat, 10)
	knuckle.position = Vector3(-o, 0.0065, 0)
	n.add_child(knuckle)
	for s in [-1.0, 1.0]:
		var ear := MeshKit.box(Vector3(0.008, 0.011, 0.0028), mat)
		ear.position = Vector3(o + 0.003, 0.0065, s * 0.0024)
		n.add_child(ear)
	n.add_child(key_bolt(Vector3(o + 0.004, 0.0065, -0.0055), Vector3(0, 0, 1), finish))
	return Detail.tag(n, "memory_lock")


## A key bolt: a short threaded shaft along `dir` from `at` with a square
## drum-key head behind it, for clamps the drummer sets once.
static func key_bolt(at: Vector3, dir: Vector3, finish: String) -> Node3D:
	var n := Node3D.new()
	n.name = "KeyBolt"
	var d := dir.normalized()
	var shaft := _shared("key_shaft", func() -> Mesh: return MeshKit.rod_mesh(0.011, 0.0018, 8))
	n.add_child(MeshKit.along(shaft, at, at + d * 0.011, Pbr.threaded(finish)))
	var head := _shared("key_head", func() -> Mesh:
		var b := BoxMesh.new()
		b.size = Vector3(0.0042, 0.0045, 0.0042)
		return b)
	n.add_child(MeshKit.along(head, at - d * 0.0045, at, Materials.hardware(finish)))
	return Detail.tiny(Detail.tag(n, "key_bolt"))


## A moulded plastic cap closing a tube of `tube_r` whose end is at `at`,
## the tube running toward `at` along `axis`.
static func end_cap(at: Vector3, axis: Vector3, tube_r: float) -> Node3D:
	var r := tube_r + 0.0012
	var c := MeshKit.lathe_instance(PackedVector2Array([Vector2(0, 0.004), Vector2(r * 0.7, 0.004), Vector2(r - 0.0006, 0.0032),
		Vector2(r, 0.002), Vector2(r, -0.006), Vector2(tube_r, -0.006)]), _nylon(), 24)
	c.transform = Socket.frame(at, axis)
	c.name = "EndCap"
	return Detail.tag(c, "end_cap")


## A ratchet tilter: knuckle at the origin, post up +Y; a cymbal rests at TILTER_POST.
static func tilter(finish: String) -> Node3D:
	var root := Node3D.new()
	root.name = "Tilter"
	var mat := Materials.hardware(finish)
	root.add_child(MeshKit.sphere(0.011, mat, 12))
	var ratchet := MeshKit.cylinder(0.015, 0.014, mat, 16)
	ratchet.transform = Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3.ZERO)
	root.add_child(ratchet)
	if Detail.high():
		var teeth := ratchet_teeth(0.015, mat)
		teeth.transform = ratchet.transform
		root.add_child(teeth)
		_high_seat(root, finish, mat)
		return root
	root.add_child(MeshKit.tube(Vector3.ZERO, Vector3(0, TILTER_POST + 0.035, 0), 0.0035, mat, 8))
	var cup := MeshKit.cylinder(0.02, 0.004, mat, 16)
	cup.position = Vector3(0, TILTER_POST - 0.01, 0)
	root.add_child(cup)
	var felt := MeshKit.cylinder(0.017, 0.008, Materials.felt(), 16)
	felt.position = Vector3(0, TILTER_POST - 0.004, 0)
	root.add_child(felt)
	return root


## High detail cymbal seat: a threaded post, a cup washer, a felt and the
## plastic sleeve the cymbal's hole sits on.
static func _high_seat(root: Node3D, finish: String, mat: Material) -> void:
	var post_top := Vector3(0, TILTER_POST + 0.035, 0)
	root.add_child(MeshKit.along(MeshKit.rod_mesh(post_top.y, 0.0035, 10), Vector3.ZERO, post_top, Pbr.threaded(finish)))
	var y0 := TILTER_POST - 0.012
	var cup := MeshKit.lathe_instance(PackedVector2Array([Vector2(0.0045, y0 + 0.0012), Vector2(0.013, y0 + 0.0012),
		Vector2(0.0185, y0 + 0.0035), Vector2(0.0195, y0 + 0.004), Vector2(0.0205, y0 + 0.0035), Vector2(0.0195, y0 + 0.0024),
		Vector2(0.0135, y0), Vector2(0.0045, y0), Vector2(0.0045, y0 + 0.0012)]), mat, 32)
	cup.name = "CupWasher"
	root.add_child(Detail.tiny(Detail.tag(cup, "cup_washer")))
	root.add_child(CymbalMesh.felt(TILTER_POST - 0.0105, TILTER_POST))
	var sleeve := MeshKit.tube(Vector3(0, TILTER_POST - 0.002, 0), Vector3(0, TILTER_POST + 0.02, 0), 0.0048, Materials.plastic(Color(0.08, 0.08, 0.08), 0.5), 16)
	sleeve.name = "Sleeve"
	root.add_child(Detail.tag(sleeve, "sleeve"))


## A boom arm along +Y from its clamp at the origin.
static func boom(length_cm: float, finish: String, counterweight: bool = false) -> Node3D:
	var root := Node3D.new()
	root.name = "Boom"
	var mat := Materials.hardware(finish)
	var length := Units.to_m(length_cm, "cm")
	root.add_child(MeshKit.tube(Vector3(0, -0.06 if counterweight else -0.02, 0), Vector3(0, length, 0), 0.0085, mat, 12))
	var clamp := MeshKit.box(Vector3(0.035, 0.05, 0.035), mat)
	root.add_child(clamp)
	root.add_child(wing_bolt(finish, Vector3(0.018, 0, 0), Vector3(1, 0, 0)))
	if Detail.high():
		# The clamp tilts on a toothed ratchet face on its far side.
		var face := MeshKit.cylinder(0.017, 0.005, mat, 32)
		face.transform = Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(-0.0205, 0, 0))
		root.add_child(face)
		var teeth := ratchet_teeth(0.017, mat)
		teeth.transform = Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(-0.018, 0, 0))
		root.add_child(teeth)
		if not counterweight:
			root.add_child(end_cap(Vector3(0, -0.02, 0), Vector3.DOWN, 0.0085))
	if counterweight:
		var w := MeshKit.cylinder(0.017, 0.05, mat, 16)
		w.position = Vector3(0, -0.085, 0)
		root.add_child(w)
	return root


## A ring of ratchet teeth round the rim of a joint of `radius`, at the seam
## between its halves; the joint's axis is local +Y.
static func ratchet_teeth(radius: float, mat: Material, teeth: int = 20) -> Node3D:
	var n := Node3D.new()
	n.name = "RatchetTeeth"
	var mesh := _shared("tooth", func() -> Mesh:
		var b := PrismMesh.new()
		b.size = Vector3(0.003, 0.0028, 0.0035)
		return b)
	for i in teeth:
		var a := TAU * i / teeth
		var t := MeshInstance3D.new()
		t.mesh = mesh
		t.material_override = mat
		# A prism points along its local +Y: point it out from the axis.
		t.transform = Transform3D(Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, PI * 0.5), Vector3(sin(a), 0, cos(a)) * (radius - 0.0006))
		n.add_child(t)
	return Detail.tiny(Detail.tag(n, "ratchet_teeth"))


## A T-shaped wing bolt sticking out along `dir` from `pos`.
static func wing_bolt(finish: String, pos: Vector3, dir: Vector3) -> Node3D:
	var root := Node3D.new()
	var mat := Materials.hardware(finish)
	if Detail.high():
		_high_wing_bolt(root, finish, mat, pos, dir.normalized())
		return root
	root.add_child(MeshKit.tube(pos, pos + dir * 0.02, 0.003, mat, 6))
	var wing := MeshKit.box(Vector3(0.028, 0.012, 0.004), mat)
	wing.transform = Transform3D(Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.9 else Vector3.FORWARD), pos + dir * 0.022)
	root.add_child(wing)
	return root


## A wing bolt: a threaded shaft, a round hub and two rounded wings in the
## plane of the shaft, reaching as far across as Normal's T-bar.
static func _high_wing_bolt(root: Node3D, finish: String, mat: Material, pos: Vector3, d: Vector3) -> void:
	root.name = "WingBolt"
	var shaft_mesh := _shared("wing_shaft", func() -> Mesh: return MeshKit.rod_mesh(0.02, 0.003, 10))
	root.add_child(Detail.tiny(Detail.tag(MeshKit.along(shaft_mesh, pos, pos + d * 0.02, Pbr.threaded(finish)), "thread")))
	var hub_mesh := _shared("wing_hub", func() -> Mesh:
		return MeshKit.lathe(PackedVector2Array([Vector2(0, 0.0055), Vector2(0.0034, 0.0055), Vector2(0.0048, 0.004),
			Vector2(0.0052, -0.0045), Vector2(0.0046, -0.0055), Vector2(0, -0.0055)]), 20))
	root.add_child(MeshKit.along(hub_mesh, pos + d * 0.015, pos + d * 0.026, mat))
	var span := Basis.looking_at(d, Vector3.UP if absf(d.y) < 0.9 else Vector3.FORWARD).x
	var normal := d.cross(span)
	var wing_mesh := _shared("wing", func() -> Mesh:
		var mi := MeshKit.oval_disc(0.0052, 0.0062, 0.0026, null, 20)
		var m := mi.mesh
		mi.free()
		return m)
	for s in [-1.0, 1.0]:
		var w := MeshInstance3D.new()
		w.mesh = wing_mesh
		w.material_override = mat
		w.transform = Transform3D(Basis(span * s, normal, d * s), pos + d * 0.024 + span * (s * 0.0088))
		w.name = "Wing"
		root.add_child(Detail.tag(w, "wing"))


## A T-bolt: a threaded shaft from `pos` along `dir` with a T-handle, the
## rack and pedal clamps' tightener.
static func t_bolt(finish: String, pos: Vector3, dir: Vector3) -> Node3D:
	var n := Node3D.new()
	n.name = "TBolt"
	var d := dir.normalized()
	var mat := Materials.hardware(finish)
	var shaft := _shared("t_shaft", func() -> Mesh: return MeshKit.rod_mesh(0.024, 0.0035, 10))
	n.add_child(Detail.tiny(Detail.tag(MeshKit.along(shaft, pos, pos + d * 0.024, Pbr.threaded(finish)), "thread")))
	var hub := pos + d * 0.026
	var hub_mesh := _shared("t_hub", func() -> Mesh:
		return MeshKit.lathe(PackedVector2Array([Vector2(0, 0.004), Vector2(0.0045, 0.004), Vector2(0.0055, 0.0025),
			Vector2(0.0055, -0.004), Vector2(0, -0.004)]), 20))
	n.add_child(MeshKit.along(hub_mesh, hub - d * 0.004, hub + d * 0.004, mat))
	var across := Basis.looking_at(d, Vector3.UP if absf(d.y) < 0.9 else Vector3.FORWARD).x
	var bar := hub + d * 0.002
	var bar_mesh := _shared("t_bar", func() -> Mesh:
		return MeshKit.lathe(PackedVector2Array([Vector2(0, 0.0165), Vector2(0.0022, 0.0165), Vector2(0.0034, 0.015),
			Vector2(0.0032, 0.0), Vector2(0.0034, -0.015), Vector2(0.0022, -0.0165), Vector2(0, -0.0165)]), 14))
	n.add_child(MeshKit.along(bar_mesh, bar - across * 0.0165, bar + across * 0.0165, mat))
	return Detail.tag(n, "t_bolt")
