class_name DrumRack
extends PartType
## Drum rack. Origin: floor under the centre of the front bar; the bar runs
## along X at `height`. Curved bars bow so their ends come `curve` toward the
## drummer (+Z). Wrap-around racks add wing bars from the ends, angled
## `wing_angle` back toward the drummer (0 = straight on, 90 = straight back).
## Front bars are two tubes from the centre outward; legs are vertical tubes.

const BAR_R := 0.019
const LEG_INSET := 0.08
const FOOT_LEN := 0.5
const CURVE_POINTS := 8


func _init() -> void:
	id = "drum_rack"
	name = "Drum rack"
	category = "hardware"
	subcategory = "Racks"
	description = "Tube rack for toms and cymbals on clamps: straight, curved or wrap-around."
	mounts_on = PackedStringArray(["floor"])
	params = [
		ParamDef.choice("shape", "Shape", [["straight", "Straight"], ["curved", "Curved"], ["wrap", "Wrap-around"]], "wrap"),
		ParamDef.number("height", "Bar height", "cm", 60, 120, 75),
		ParamDef.number("front_length", "Front bar length", "cm", 60, 150, 120),
		ParamDef.number("curve", "Curve (curved only)", "cm", 0, 30, 15),
		ParamDef.number("wing_length", "Wing length", "cm", 30, 120, 80).in_group("Wings"),
		ParamDef.number("wing_angle", "Wing angle (0 = in line, 90 = straight back)", "deg", 0, 90, 60).in_group("Wings"),
		HardwareCommon.finish_param(),
	]


func _h(p: Dictionary) -> float:
	return Units.to_m(p["height"], "cm")


func _half(p: Dictionary) -> float:
	return Units.to_m(p["front_length"], "cm") * 0.5


func _bow(p: Dictionary) -> float:
	return Units.to_m(p["curve"], "cm") if p["shape"] == "curved" else 0.0


## Front bar from the centre out to one end (side -1 = left, +1 = right).
func _front(p: Dictionary, side: float) -> PackedVector3Array:
	var pts := PackedVector3Array()
	var n := CURVE_POINTS if p["shape"] == "curved" else 1
	for i in n + 1:
		var u := float(i) / n
		pts.append(Vector3(side * u * _half(p), _h(p), _bow(p) * u * u))
	return pts


func _wing(p: Dictionary, side: float) -> PackedVector3Array:
	var start := _front(p, side)[-1]
	var a := deg_to_rad(float(p["wing_angle"]))
	var dir := Vector3(side * cos(a), 0, sin(a))
	return PackedVector3Array([start, start + dir * Units.to_m(p["wing_length"], "cm")])


## Leg positions on the floor: [id, x, z, foot direction] per leg.
func _legs(p: Dictionary) -> Array:
	var out := []
	for side in [-1.0, 1.0]:
		var name_side := "left" if side < 0 else "right"
		var front := _front(p, side)
		var end := front[-1]
		var back_one := front[-2]
		var front_leg := end + (back_one - end).normalized() * LEG_INSET
		out.append(["leg_%s_front" % name_side, front_leg, (back_one - end).normalized().cross(Vector3.UP)])
		if p["shape"] == "wrap":
			var w := _wing(p, side)
			var along := (w[0] - w[1]).normalized()
			out.append(["leg_%s_back" % name_side, w[1] + along * LEG_INSET, along.cross(Vector3.UP)])
	return out


func sockets(p: Dictionary) -> Array[Socket]:
	var out: Array[Socket] = [
		Socket.tube("front_left", "Front bar, left", _front(p, -1.0), BAR_R).with_mirror("front_right"),
		Socket.tube("front_right", "Front bar, right", _front(p, 1.0), BAR_R).with_mirror("front_left"),
	]
	if p["shape"] == "wrap":
		out.append(Socket.tube("wing_left", "Left wing", _wing(p, -1.0), BAR_R).with_mirror("wing_right"))
		out.append(Socket.tube("wing_right", "Right wing", _wing(p, 1.0), BAR_R).with_mirror("wing_left"))
	for leg in _legs(p):
		var lid: String = leg[0]
		var at: Vector3 = leg[1]
		var other := lid.replace("left", "@").replace("right", "left").replace("@", "right")
		var words := lid.trim_prefix("leg_").replace("_", " ")
		var label := words[0].to_upper() + words.substr(1) + " leg"
		out.append(Socket.tube(lid, label, PackedVector3Array([Vector3(at.x, 0.1, at.z), Vector3(at.x, _h(p) - 0.06, at.z)]), BAR_R).with_mirror(other))
	return out


func build(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "DrumRack"
	var finish: String = p.get("hardware", "chrome")
	var hw := Materials.hardware(finish)
	var dark := Materials.hardware("black")
	var bars: Array[PackedVector3Array] = [_front(p, -1.0), _front(p, 1.0)]
	if p["shape"] == "wrap":
		bars.append(_wing(p, -1.0))
		bars.append(_wing(p, 1.0))
	for bar in bars:
		for i in range(1, bar.size()):
			root.add_child(MeshKit.tube(bar[i - 1], bar[i], BAR_R, hw, 16))
	var high := Detail.high()
	for bar in bars:
		if high:
			# End caps close the bar ends a corner clamp doesn't cover.
			if p["shape"] != "wrap" or bars.find(bar) >= 2:
				root.add_child(StandKit.end_cap(bar[-1], bar[-1] - bar[-2], BAR_R))
			continue
		var cap := MeshKit.sphere(BAR_R * 1.05, Materials.rubber(), 10)
		cap.position = bar[-1]
		root.add_child(cap)
	if p["shape"] == "wrap":
		for side in [-1.0, 1.0]:
			var corner_at: Vector3 = _front(p, side)[-1]
			if high:
				root.add_child(_clamp(corner_at, Vector3(0.07, 0.06, 0.07), Vector3(0, 0, 1), finish, dark))
				continue
			var corner := MeshKit.box(Vector3(0.07, 0.06, 0.07), dark)
			corner.position = corner_at
			root.add_child(corner)
	for leg in _legs(p):
		var at: Vector3 = leg[1]
		var across: Vector3 = (leg[2] as Vector3).normalized()
		root.add_child(MeshKit.tube(Vector3(at.x, 0.03, at.z), Vector3(at.x, _h(p) + 0.02, at.z), BAR_R, hw, 16))
		var a := Vector3(at.x, 0.025, at.z) - across * FOOT_LEN * 0.5
		var b := Vector3(at.x, 0.025, at.z) + across * FOOT_LEN * 0.5
		root.add_child(MeshKit.tube(a, b, BAR_R * 0.9, hw, 12))
		if high:
			# Leg clamp: T-bolt toward the drummer's side of the bar; foot
			# tee: T-bolt along the foot's normal, toward the rack's middle.
			var to_player := across if across.z >= 0.0 else -across
			root.add_child(_clamp(Vector3(at.x, _h(p), at.z), Vector3(0.06, 0.07, 0.06), to_player, finish, dark))
			var inward := across.cross(Vector3.UP).normalized()
			if inward.dot(Vector3(-at.x, 0, -at.z)) < 0.0:
				inward = -inward
			root.add_child(_clamp(Vector3(at.x, 0.03, at.z), Vector3(0.05, 0.05, 0.05), inward, finish, dark))
		else:
			var clamp := MeshKit.box(Vector3(0.06, 0.07, 0.06), dark)
			clamp.position = Vector3(at.x, _h(p), at.z)
			root.add_child(clamp)
			var tee := MeshKit.box(Vector3(0.05, 0.05, 0.05), dark)
			tee.position = Vector3(at.x, 0.03, at.z)
			root.add_child(tee)
		for end in [a, b]:
			var foot := MeshKit.sphere(0.022, Materials.rubber(), 10)
			foot.position = Vector3(end.x, 0.022, end.z)
			root.add_child(foot)
	return root


## A rack clamp the size of Normal's block at `at`: two cast jaws split
## across `bolt_dir`, a cap screw through each corner, and a T-bolt sticking
## out along `bolt_dir`.
func _clamp(at: Vector3, size: Vector3, bolt_dir: Vector3, finish: String, dark: Material) -> Node3D:
	var n := Node3D.new()
	n.name = "RackClamp"
	n.position = at
	var d := bolt_dir.normalized()
	var basis := Basis.looking_at(-d, Vector3.UP)  # local +Z along d
	var hw := Materials.hardware(finish)
	for s in [-1.0, 1.0]:
		var jaw := MeshKit.box(Vector3(size.x, size.y, size.z * 0.5 - 0.0015), dark)
		jaw.transform = Transform3D(basis, d * (s * (size.z * 0.25 + 0.00075)))
		n.add_child(jaw)
	for cx in [-1.0, 1.0]:
		for cy in [-1.0, 1.0]:
			var on_back := basis * Vector3(cx * size.x * 0.34, cy * size.y * 0.36, -size.z * 0.5)
			n.add_child(Detail.tiny(MeshKit.tube(on_back, on_back - d * 0.003, 0.0032, hw, 12)))
	n.add_child(StandKit.t_bolt(finish, d * (size.z * 0.5), d))
	return Detail.tag(n, "rack_clamp")


func collision_shapes(p: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for s in sockets(p):
		var pts := s.points()
		for i in range(1, pts.size()):
			out.append({"type": "capsule", "a": pts[i - 1], "b": pts[i], "radius": BAR_R})
	return out


func parts_label(p: Dictionary, _display: String) -> String:
	match p.get("shape", "wrap"):
		"straight":
			return "Drum rack (straight)"
		"curved":
			return "Drum rack (curved)"
	return "Drum rack (wrap-around)"
