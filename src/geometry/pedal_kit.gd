class_name PedalKit
## High detail pedal parts shared by bass drum pedals and hi-hat stands: a
## footboard with a grip pattern on a heel hinge, the drive from the toe to
## the axle (chain over a sprocket, belt over a cam, or a direct link), the
## return spring, beaters and the double pedal's drive shaft.
## Drives work in the pedal's YZ plane: points there are written (z, y).

const CHAIN_PITCH := 0.0064
const BEATER_COLOURS := {"felt": Color(0.88, 0.86, 0.8), "plastic": Color(0.08, 0.08, 0.09), "wood": Color(0.55, 0.36, 0.18)}


## A footboard placed by `xf`, `size` = (width, length), its local +Z running
## to the heel: a grip-patterned plate with side rails and a toe stop.
static func footboard(xf: Transform3D, size: Vector2, finish: String) -> Node3D:
	var n := Node3D.new()
	n.name = "Footboard"
	n.transform = xf
	n.add_child(MeshKit.box(Vector3(size.x, 0.008, size.y), Pbr.surface("grip")))
	var hw := Materials.hardware(finish)
	for sx in [-1.0, 1.0]:
		var rail := MeshKit.box(Vector3(0.004, 0.003, size.y * 0.92), hw)
		rail.position = Vector3(sx * (size.x * 0.5 - 0.002), 0.0055, 0.0)
		n.add_child(rail)
	var toe := MeshKit.box(Vector3(size.x, 0.009, 0.008), hw)
	toe.position = Vector3(0, 0.0085, -size.y * 0.5 + 0.004)
	n.add_child(toe)
	return Detail.tag(n, "footboard")


## The heel hinge: knuckles on a pin across the pedal at `at`.
static func heel_hinge(at: Vector3, width: float, finish: String) -> Node3D:
	var n := Node3D.new()
	n.name = "HeelHinge"
	var hw := Materials.hardware(finish)
	n.add_child(MeshKit.tube(at - Vector3(width * 0.5, 0, 0), at + Vector3(width * 0.5, 0, 0), 0.0045, hw, 12))
	for k in 3:
		var x := (float(k) - 1.0) * width * 0.36
		n.add_child(MeshKit.tube(at + Vector3(x - width * 0.11, 0, 0), at + Vector3(x + width * 0.11, 0, 0), 0.0065, hw, 16))
	return Detail.tag(n, "heel_hinge")


## The drive from the footboard's toe (`toe`) to the wheel on the axle
## centred at `wheel`: "chain", "belt" or "direct".
static func drive(kind: String, toe: Vector3, wheel: Vector3, finish: String) -> Node3D:
	var n := Node3D.new()
	n.name = "Drive"
	var hw := Materials.hardware(finish)
	# A clamp on the toe holds the chain, belt or link.
	var clamp := MeshKit.box(Vector3(0.014, 0.008, 0.012), hw)
	clamp.position = toe + Vector3(0, 0.004, 0)
	n.add_child(clamp)
	match kind:
		"belt":
			n.add_child(_cam(wheel, 0.019, finish))
			n.add_child(_belt(toe + Vector3(0, 0.008, 0), wheel, 0.0205))
		"direct":
			n.add_child(_cam(wheel, 0.016, finish))
			n.add_child(_direct_link(toe + Vector3(0, 0.008, 0), wheel, finish))
		_:
			n.add_child(_sprocket(wheel, 0.0175, finish))
			n.add_child(chain(toe + Vector3(0, 0.008, 0), wheel, 0.0195, finish))
	return n


## Chain links from `from` up to a wheel at `wheel` of pitch radius `r`, round
## its top to the front. With r = 0, a straight chain from `from` to `wheel`.
static func chain(from: Vector3, wheel: Vector3, r: float, _finish: String) -> Node3D:
	var n := Node3D.new()
	n.name = "Chain"
	var steel := Materials.hardware("brushed")
	var pts := _wrap_path(Vector2(from.z, from.y), Vector2(wheel.z, wheel.y), r, PI + 0.35, CHAIN_PITCH)
	for k in pts.size() - 1:
		var a := Vector3(from.x, pts[k].y, pts[k].x)
		var b := Vector3(from.x, pts[k + 1].y, pts[k + 1].x)
		var outer := k % 2 == 0
		var link := MeshInstance3D.new()
		link.mesh = _link_mesh(outer)
		link.material_override = steel
		var z := (b - a).normalized()
		link.transform = Transform3D(Basis(Vector3.RIGHT, z.cross(Vector3.RIGHT), z), (a + b) * 0.5)
		link.name = "Link"
		n.add_child(Detail.tiny(Detail.tag(link, "chain_link")))
	return n


## Points every `pitch` along a straight run from `t` to where it meets a
## circle (centre `c`, radius `r`) on its upper side, then round the circle
## up and over to `end_angle` (radians from +z toward +y). r = 0: straight to c.
static func _wrap_path(t: Vector2, c: Vector2, r: float, end_angle: float, pitch: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var d := t - c
	var phi := d.angle() + acos(clampf(r / maxf(d.length(), 1e-6), -1.0, 1.0)) if r > 0.0 else 0.0
	var tp := c + Vector2(cos(phi), sin(phi)) * r
	var straight := t.distance_to(tp)
	var arc := maxf(end_angle - phi, 0.0) * r
	var total := straight + arc
	var count := maxi(2, roundi(total / pitch))
	for k in count + 1:
		var s := total * k / count
		if s <= straight:
			pts.append(t.lerp(tp, s / maxf(straight, 1e-6)))
		else:
			var a := phi + (s - straight) / r
			pts.append(c + Vector2(cos(a), sin(a)) * r)
	return pts


static var _meshes: Dictionary = {}


static func _link_mesh(outer: bool) -> Mesh:
	var key := "outer" if outer else "inner"
	if not _meshes.has(key):
		# Two side plates with rounded ends would be truer; at 6 mm a plate
		# pair reads as a box with its pins.
		var b := BoxMesh.new()
		b.size = Vector3(0.0078 if outer else 0.0058, 0.0042, CHAIN_PITCH * 1.12)
		_meshes[key] = b
	return _meshes[key]


static func _sprocket(at: Vector3, r: float, finish: String) -> Node3D:
	var n := Node3D.new()
	n.name = "Sprocket"
	n.transform = Socket.frame(at, Vector3.RIGHT)
	var hw := Materials.hardware(finish)
	n.add_child(MeshKit.cylinder(r, 0.005, hw, 40))
	var teeth := StandKit.ratchet_teeth(r + 0.001, hw, 22)
	teeth.set_meta("detail_part", "sprocket_teeth")
	n.add_child(teeth)
	var hub := MeshKit.cylinder(0.009, 0.014, hw, 24)
	n.add_child(hub)
	n.add_child(StandKit.key_bolt(Vector3(0.0, 0.0, 0.009), Vector3(0, 0, -1), finish))
	return Detail.tag(n, "sprocket")


## An oval cam on the axle (the belt or link pulls round it).
static func _cam(at: Vector3, r: float, finish: String) -> Node3D:
	var n := Node3D.new()
	n.name = "Cam"
	n.transform = Socket.frame(at, Vector3.RIGHT)
	n.add_child(MeshKit.oval_disc(r * 1.12, r, 0.008, Materials.hardware("brushed"), 40))
	n.add_child(MeshKit.cylinder(0.009, 0.014, Materials.hardware(finish), 24))
	return Detail.tag(n, "cam")


## A belt: a flat strap from `from` up to the cam, wrapped over its top.
static func _belt(from: Vector3, wheel: Vector3, r: float) -> Node3D:
	var n := Node3D.new()
	n.name = "Belt"
	var mat := Materials.plastic(Color(0.04, 0.04, 0.045), 0.6)
	var pts := _wrap_path(Vector2(from.z, from.y), Vector2(wheel.z, wheel.y), r, PI + 0.2, 0.006)
	for k in pts.size() - 1:
		var a := Vector3(from.x, pts[k].y, pts[k].x)
		var b := Vector3(from.x, pts[k + 1].y, pts[k + 1].x)
		var z := (b - a).normalized()
		var piece := MeshKit.box(Vector3(0.014, 0.0016, a.distance_to(b) + 0.0004), mat)
		piece.transform = Transform3D(Basis(Vector3.RIGHT, z.cross(Vector3.RIGHT), z), (a + b) * 0.5)
		n.add_child(piece)
	return Detail.tag(n, "belt")


## A direct drive: a rigid link from the toe to a lever behind the axle.
static func _direct_link(from: Vector3, wheel: Vector3, finish: String) -> Node3D:
	var n := Node3D.new()
	n.name = "DirectLink"
	var steel := Materials.hardware("brushed")
	var hw := Materials.hardware(finish)
	var lever := wheel + Vector3(0, -0.006, 0.024)
	var z := (lever - from).normalized()
	var bar := MeshKit.box(Vector3(0.009, 0.004, from.distance_to(lever)), steel)
	bar.transform = Transform3D(Basis(Vector3.RIGHT, z.cross(Vector3.RIGHT), z), (from + lever) * 0.5)
	n.add_child(bar)
	var arm := MeshKit.box(Vector3(0.008, 0.007, 0.026), hw)
	arm.transform = Transform3D(Basis.looking_at(wheel - lever, Vector3.UP), (wheel + lever) * 0.5)
	n.add_child(arm)
	for at in [from, lever]:
		n.add_child(MeshKit.tube(at - Vector3(0.007, 0, 0), at + Vector3(0.007, 0, 0), 0.003, hw, 10))
	return Detail.tag(n, "direct_link")


## A return spring from `bottom` to `top`, with a hook ring at each end.
static func spring(bottom: Vector3, top: Vector3, finish: String) -> Node3D:
	var n := Node3D.new()
	n.name = "Spring"
	var hw := Materials.hardware(finish)
	var length := bottom.distance_to(top)
	var key := "spring:%.4f" % length
	if not _meshes.has(key):
		_meshes[key] = MeshKit.coil(0.0062, 0.0011, length - 0.012, (length - 0.012) / 0.0032)
	var c := MeshInstance3D.new()
	c.mesh = _meshes[key]
	c.material_override = hw
	c.transform = Socket.frame(bottom + (top - bottom).normalized() * 0.006, top - bottom)
	n.add_child(c)
	for at in [bottom, top]:
		var hook := MeshKit.ring(0.004, 0.001, hw, 16)
		hook.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), at)
		n.add_child(hook)
	return Detail.tag(n, "spring_coil")


## A beater on the axle at `axle`: a hub clamping the shaft with a key bolt,
## the shaft, and a felt, plastic or wood head facing -Z at `head_pos`.
static func beater(axle: Vector3, head_pos: Vector3, kind: String, finish: String) -> Node3D:
	var n := Node3D.new()
	n.name = "Beater"
	var hw := Materials.hardware(finish)
	n.add_child(MeshKit.tube(axle - Vector3(0.012, 0, 0), axle + Vector3(0.012, 0, 0), 0.0105, hw, 20))
	n.add_child(StandKit.key_bolt(axle + Vector3(0, 0, 0.0105), Vector3(0, 0, -1), finish))
	n.add_child(MeshKit.tube(axle, head_pos + Vector3(0, 0, 0.02), 0.004, hw, 12))
	var mat: Material
	match kind:
		"plastic":
			mat = Pbr.plastic(BEATER_COLOURS["plastic"], 0.35)
		"wood":
			mat = Pbr.surface("wood", BEATER_COLOURS["wood"])
		_:
			mat = Pbr.felt(BEATER_COLOURS["felt"])
	var head := MeshKit.lathe_instance(PackedVector2Array([Vector2(0, 0.04), Vector2(0.02, 0.04), Vector2(0.0236, 0.039),
		Vector2(0.0248, 0.0365), Vector2(0.025, 0.033), Vector2(0.025, 0.007), Vector2(0.0248, 0.0035), Vector2(0.0236, 0.001),
		Vector2(0.02, 0.0), Vector2(0, 0.0)]), mat, 40)
	# Lathed along +Y, turned to face -Z: it spans z = head_pos.z .. +0.04.
	head.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), head_pos)
	head.name = "BeaterHead"
	n.add_child(Detail.tag(head, "beater_head"))
	# A collar where the shaft enters the head.
	var collar := MeshKit.tube(head_pos + Vector3(0, 0, 0.04), head_pos + Vector3(0, 0, 0.047), 0.0065, hw, 16)
	n.add_child(collar)
	return n


## A double pedal's drive shaft from `a` to `b`: telescoping tubes clamped by
## a key bolt, a universal joint at each end.
static func drive_shaft(a: Vector3, b: Vector3, finish: String) -> Node3D:
	var n := Node3D.new()
	n.name = "DriveShaft"
	var hw := Materials.hardware(finish)
	var d := (b - a).normalized()
	var ja := a + d * 0.014
	var jb := b - d * 0.014
	var mid := ja.lerp(jb, 0.55)
	n.add_child(MeshKit.tube(ja, mid, 0.0075, hw, 16))
	n.add_child(MeshKit.tube(mid - d * 0.02, jb, 0.0058, hw, 16))
	var collar := MeshKit.tube(mid - d * 0.004, mid + d * 0.008, 0.0095, hw, 20)
	n.add_child(collar)
	var side := d.cross(Vector3.UP).normalized() if absf(d.y) < 0.9 else Vector3.RIGHT
	n.add_child(StandKit.key_bolt(mid + d * 0.002 + side * 0.0095, side, finish))
	n.add_child(u_joint(a, d, finish))
	n.add_child(u_joint(b, d, finish))
	return n


## A universal joint at `at` on a shaft along `d`: two yokes and the cross.
static func u_joint(at: Vector3, d: Vector3, finish: String) -> Node3D:
	var n := Node3D.new()
	n.name = "UJoint"
	var hw := Materials.hardware(finish)
	var up := Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT
	var x := d.cross(up).normalized()
	var y := x.cross(d).normalized()
	for s in [-1.0, 1.0]:
		n.add_child(MeshKit.tube(at + d * (s * 0.006), at + d * (s * 0.014), 0.0085, hw, 20))
		# Each yoke's two ears hold one arm of the cross.
		var arm := x if s < 0.0 else y
		for e in [-1.0, 1.0]:
			var ear := MeshKit.box(Vector3(0.005, 0.005, 0.008), hw)
			ear.transform = Transform3D(Basis.looking_at(d, up), at + d * (s * 0.003) + arm * (e * 0.0065))
			n.add_child(ear)
	n.add_child(MeshKit.tube(at - x * 0.008, at + x * 0.008, 0.0022, hw, 10))
	n.add_child(MeshKit.tube(at - y * 0.008, at + y * 0.008, 0.0022, hw, 10))
	return Detail.tag(n, "u_joint")
