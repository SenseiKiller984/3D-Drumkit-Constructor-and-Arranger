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
			continue
		var legs := [Vector3.ZERO] if braced != "double" else [side * 0.0065, -side * 0.0065]
		for off in legs:
			root.add_child(MeshKit.tube(top + off, foot + off, 0.0075 if braced != "double" else 0.0055, mat, 8))
		var brace_to := top.lerp(foot, 0.55)
		for off in legs:
			root.add_child(MeshKit.tube(dir * 0.018 + Vector3(0, low_collar_y, 0) + off, brace_to + off, 0.0045, mat, 6))
		var pad := MeshKit.cylinder(0.013, 0.012, rubber, 12)
		pad.position = Vector3(foot.x, 0.006, foot.z)
		root.add_child(pad)
	return root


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
	return root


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
	if counterweight:
		var w := MeshKit.cylinder(0.017, 0.05, mat, 16)
		w.position = Vector3(0, -0.085, 0)
		root.add_child(w)
	return root


## A T-shaped wing bolt sticking out along `dir` from `pos`.
static func wing_bolt(finish: String, pos: Vector3, dir: Vector3) -> Node3D:
	var root := Node3D.new()
	var mat := Materials.hardware(finish)
	root.add_child(MeshKit.tube(pos, pos + dir * 0.02, 0.003, mat, 6))
	var wing := MeshKit.box(Vector3(0.028, 0.012, 0.004), mat)
	wing.transform = Transform3D(Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.9 else Vector3.FORWARD), pos + dir * 0.022)
	root.add_child(wing)
	return root
