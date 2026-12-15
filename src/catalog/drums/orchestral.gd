class_name OrchestralDrum
extends PartType
## Orchestral drums some kit players add, one class with two configs:
## timpani (a copper bowl on struts and a pedal base, head at `head_height`)
## and a concert bass drum on a tilting frame (heads face the drummer and the
## audience at tilt 0, straight up at 90). Origin on the floor.

const COPPER := Color(0.78, 0.45, 0.28)


func _init(type_id: String = "timpani") -> void:
	id = type_id
	category = "drums"
	subcategory = "Orchestral"
	mounts_on = PackedStringArray(["floor"])
	if id == "timpani":
		name = "Timpani"
		description = "Kettle drum with a pedal, 20–32 in, on its own base."
		params = [
			ParamDef.number("diameter", "Diameter", "in", 20, 32, 26).in_group("Size"),
			ParamDef.number("head_height", "Head height", "cm", 70, 95, 85),
			ParamDef.choice("top_head", "Head", DrumCommon.HEAD_OPTIONS, "clear").in_group("Heads"),
			HardwareCommon.finish_param(),
		]
	else:
		name = "Concert bass drum"
		description = "Large double-headed bass drum on a tilting frame, 28–40 in."
		params = [
			ParamDef.number("diameter", "Diameter", "in", 28, 40, 32).in_group("Size"),
			ParamDef.number("depth", "Depth", "in", 14, 22, 18).in_group("Size"),
			ParamDef.number("tilt", "Tilt (0 = heads face the drummer)", "deg", 0, 90, 15),
			ParamDef.number("centre_height", "Centre height", "cm", 70, 110, 85),
		]
		params.append_array(DrumCommon.finish_params("coated", "coated", "Batter head", "Resonant head"))


func _r(p: Dictionary) -> float:
	return Units.to_m(p["diameter"], "in") * 0.5


# --- concert bass drum frame ----------------------------------------------------

func _axis(p: Dictionary) -> Vector3:
	var t := deg_to_rad(float(p["tilt"]))
	return Vector3(0, sin(t), cos(t))


func _centre(p: Dictionary) -> Vector3:
	var t := deg_to_rad(float(p["tilt"]))
	var need := _r(p) * cos(t) + Units.to_m(p["depth"], "in") * 0.5 * sin(t) + 0.08
	return Vector3(0, maxf(Units.to_m(p["centre_height"], "cm"), need), 0)


func _drum_basis(p: Dictionary) -> Basis:
	return Basis(Vector3.RIGHT, PI * 0.5 - deg_to_rad(float(p["tilt"])))


func build(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "Timpani" if id == "timpani" else "ConcertBassDrum"
	var hw := Materials.hardware(p.get("hardware", "chrome"))
	if Detail.high():
		if id == "timpani":
			_high_timpani(root, p, hw)
		else:
			_high_concert_bass(root, p, hw)
		return root
	if id == "timpani":
		_timpani(root, p, hw)
	else:
		_concert_bass(root, p, hw)
	return root


func _timpani(root: Node3D, p: Dictionary, hw: Material) -> void:
	var r := _r(p)
	var hh := Units.to_m(p["head_height"], "cm")
	var copper: StandardMaterial3D = Pbr.surface("copper") if Detail.high() else StandardMaterial3D.new()
	if not Detail.high():
		copper.albedo_color = COPPER
		copper.metallic = 0.9
		copper.roughness = 0.3
	var bowl := PackedVector2Array([Vector2(r, hh - 0.01), Vector2(r * 0.97, hh - r * 0.18), Vector2(r * 0.86, hh - r * 0.38), Vector2(r * 0.62, hh - r * 0.53), Vector2(r * 0.25, hh - r * 0.6), Vector2(0.0, hh - r * 0.61)])
	root.add_child(MeshKit.lathe_instance(bowl, copper, 48))
	root.add_child(MeshKit.lathe_instance(PackedVector2Array([Vector2(0, hh + 0.0012), Vector2(r - 0.003, hh + 0.0012)]), Materials.head(p.get("top_head", "clear")), 48))
	var hoop := MeshKit.ring(r + 0.004, 0.008, hw, 48)
	hoop.position = Vector3(0, hh - 0.004, 0)
	root.add_child(hoop)
	var base_y := 0.12
	var base := MeshKit.ring(r * 0.75, 0.012, hw, 36)
	base.position = Vector3(0, base_y, 0)
	root.add_child(base)
	for i in 3:
		var a := TAU * i / 3.0 + PI
		var dir := Vector3(sin(a), 0, cos(a))
		root.add_child(MeshKit.tube(dir * (r + 0.03) + Vector3(0, hh - 0.03, 0), dir * r * 0.75 + Vector3(0, base_y, 0), 0.011, hw, 10))
		root.add_child(MeshKit.tube(dir * r * 0.75 + Vector3(0, base_y, 0), dir * (r * 0.85) + Vector3(0, 0.04, 0), 0.012, hw, 10))
		var wheel := MeshKit.sphere(0.035, Materials.rubber(), 12)
		wheel.position = dir * (r * 0.85) + Vector3(0, 0.035, 0)
		root.add_child(wheel)
	for i in 8:
		var a := TAU * (i + 0.5) / 8.0
		var dir := Vector3(sin(a), 0, cos(a))
		root.add_child(MeshKit.tube(dir * (r + 0.012) + Vector3(0, hh - 0.006, 0), dir * (r + 0.012) + Vector3(0, hh - 0.07, 0), 0.004, hw, 6))
	var pedal := MeshKit.box(Vector3(0.12, 0.03, 0.26), Materials.hardware("black"))
	pedal.transform = Transform3D(Basis(Vector3.RIGHT, -0.2), Vector3(0, 0.06, r * 0.75 + 0.1))
	root.add_child(pedal)


func _concert_bass(root: Node3D, p: Dictionary, hw: Material) -> void:
	var r := _r(p)
	var c := _centre(p)
	var shell := DrumShell.build(p["diameter"], p["depth"], DrumCommon.shell_opts(p))
	shell.transform = Transform3D(_drum_basis(p), c)
	root.add_child(shell)
	var cradle := MeshKit.ring(r + 0.035, 0.01, hw, 48)
	cradle.transform = Transform3D(_drum_basis(p), c)
	root.add_child(cradle)
	var depth := Units.to_m(p["depth"], "in")
	for side in [1.0, -1.0]:
		var pivot := Vector3(side * (r + 0.06), c.y, 0)
		root.add_child(MeshKit.tube(Vector3(side * (r + 0.035), c.y, 0), pivot, 0.012, hw, 10))
		var knob := MeshKit.sphere(0.022, hw, 12)
		knob.position = pivot
		root.add_child(knob)
		root.add_child(MeshKit.tube(pivot, Vector3(side * (r + 0.06), 0.06, 0), 0.016, hw, 12))
		var foot := MeshKit.box(Vector3(0.05, 0.03, depth + 0.3), hw)
		foot.position = Vector3(side * (r + 0.06), 0.045, 0)
		root.add_child(foot)
		for z in [-1.0, 1.0]:
			var wheel := MeshKit.sphere(0.03, Materials.rubber(), 12)
			wheel.position = Vector3(side * (r + 0.06), 0.03, z * (depth * 0.5 + 0.12))
			root.add_child(wheel)
	root.add_child(MeshKit.tube(Vector3(-(r + 0.06), 0.06, 0), Vector3(r + 0.06, 0.06, 0), 0.014, hw, 10))


# --- High detail (spec §8.3) ----------------------------------------------------------

## A smooth copper bowl with a rolled lip; the head's collar under a counter
## hoop; eight tuning rods with T-handles through ears on the hoop, down to
## brackets on the bowl; struts, base ring and legs on twin-wheel casters; a
## grip-faced pedal.
func _high_timpani(root: Node3D, p: Dictionary, hw: Material) -> void:
	var r := _r(p)
	var hh := Units.to_m(p["head_height"], "cm")
	var finish: String = p.get("hardware", "chrome")
	var copper := Pbr.surface("copper")
	var bowl := MeshKit.spline_2d(PackedVector2Array([Vector2(r, hh - 0.01), Vector2(r * 0.97, hh - r * 0.18), Vector2(r * 0.86, hh - r * 0.38),
		Vector2(r * 0.62, hh - r * 0.53), Vector2(r * 0.25, hh - r * 0.6), Vector2(0.0, hh - r * 0.61)]), 8)
	var body := MeshKit.lathe_instance(bowl, copper, 64)
	body.name = "Bowl"
	root.add_child(body)
	var lip := MeshKit.lathe_instance(MeshKit.rounded_outline(r - 0.003, r + 0.0035, hh - 0.019, hh - 0.009, 0.0028), copper, 64)
	lip.name = "Lip"
	root.add_child(Detail.tag(lip, "bowl_lip"))
	var head := Materials.head(p.get("top_head", "clear"))
	root.add_child(MeshKit.lathe_instance(PackedVector2Array([Vector2(0, hh + 0.0012), Vector2(r - 0.003, hh + 0.0012)]), head, 48))
	root.add_child(MeshKit.lathe_instance(PackedVector2Array([Vector2(r - 0.003, hh + 0.0012), Vector2(r - 0.0012, hh + 0.0004),
		Vector2(r + 0.0002, hh - 0.0015), Vector2(r + 0.0006, hh - 0.008)]), head, 48))
	var hoop := MeshKit.lathe_instance(MeshKit.rounded_outline(r - 0.002, r + 0.012, hh - 0.012, hh + 0.004, 0.0022), hw, 64)
	hoop.name = "CounterHoop"
	root.add_child(hoop)
	var rod_r := r + 0.017
	var rod_top := hh + 0.004
	var rod_bottom := hh - 0.07
	var rod := MeshKit.rod_mesh(rod_top - rod_bottom, 0.0035, 10)
	var ear := MeshKit.rounded_box(Vector3(0.016, 0.008, 0.016), 0.002, 2)
	var rb := MeshKit.radius_at(bowl, rod_bottom - 0.008)
	var bracket := MeshKit.rounded_box(Vector3(0.018, 0.016, rod_r + 0.01 - rb), 0.002, 2)
	for i in 8:
		var a := TAU * (i + 0.5) / 8.0
		var dir := Vector3(sin(a), 0, cos(a))
		var turn := Basis(Vector3.UP, a)
		root.add_child(MeshKit.instance(ear, hw, Transform3D(turn, dir * (r + 0.015) + Vector3(0, hh - 0.008, 0))))
		root.add_child(MeshKit.along(rod, dir * rod_r + Vector3(0, rod_bottom, 0), dir * rod_r + Vector3(0, rod_top, 0), Pbr.threaded(finish)))
		root.add_child(MeshKit.instance(bracket, hw, Transform3D(turn, dir * ((rb + rod_r + 0.01) * 0.5) + Vector3(0, rod_bottom - 0.008, 0))))
		var handle := Node3D.new()
		handle.name = "THandle"
		handle.add_child(MeshKit.tube(dir * rod_r + Vector3(0, rod_top, 0), dir * rod_r + Vector3(0, hh + 0.012, 0), 0.0045, hw, 10))
		var across := Vector3(dir.z, 0, -dir.x)
		var mid := dir * rod_r + Vector3(0, hh + 0.012, 0)
		handle.add_child(MeshKit.tube(mid - across * 0.021, mid + across * 0.021, 0.0035, hw, 10))
		for e in [-1.0, 1.0]:
			var ball := MeshKit.sphere(0.0045, hw, 10)
			ball.position = mid + across * (0.021 * e)
			handle.add_child(ball)
		root.add_child(Detail.tag(handle, "t_handle"))
	var base_y := 0.12
	var base := MeshKit.ring(r * 0.75, 0.012, hw, 36)
	base.position = Vector3(0, base_y, 0)
	root.add_child(base)
	for i in 3:
		var a := TAU * i / 3.0 + PI
		var dir := Vector3(sin(a), 0, cos(a))
		var strut_top := dir * (r + 0.03) + Vector3(0, hh - 0.03, 0)
		root.add_child(MeshKit.tube(strut_top, dir * r * 0.75 + Vector3(0, base_y, 0), 0.011, hw, 10))
		var rb_s := MeshKit.radius_at(bowl, hh - 0.03)
		root.add_child(MeshKit.instance(MeshKit.rounded_box(Vector3(0.03, 0.03, r + 0.042 - rb_s), 0.003, 2), hw,
			Transform3D(Basis(Vector3.UP, a), dir * ((rb_s + r + 0.042) * 0.5) + Vector3(0, hh - 0.03, 0))))
		var foot := dir * (r * 0.85)
		root.add_child(MeshKit.tube(dir * r * 0.75 + Vector3(0, base_y, 0), foot + Vector3(0, 0.07, 0), 0.012, hw, 10))
		root.add_child(_caster(foot, dir, 0.028, 0.075, finish))
	var pedal_xf := Transform3D(Basis(Vector3.RIGHT, -0.2), Vector3(0, 0.06, r * 0.75 + 0.1))
	root.add_child(MeshKit.instance(MeshKit.rounded_box(Vector3(0.11, 0.022, 0.25), 0.004), Materials.hardware("black"), pedal_xf * MeshKit.at(Vector3(0, -0.004, 0))))
	root.add_child(PedalKit.footboard(pedal_xf * MeshKit.at(Vector3(0, 0.011, 0)), Vector2(0.12, 0.26), finish))


## The concert bass drum's frame: a cradle ring, lobed knobs on its tilt
## pivots, posts on rounded feet on twin-wheel casters.
func _high_concert_bass(root: Node3D, p: Dictionary, hw: Material) -> void:
	var r := _r(p)
	var c := _centre(p)
	var finish: String = p.get("hardware", "chrome")
	var shell := DrumShell.build(p["diameter"], p["depth"], DrumCommon.shell_opts(p))
	shell.transform = Transform3D(_drum_basis(p), c)
	root.add_child(shell)
	var cradle := MeshKit.ring(r + 0.035, 0.01, hw, 48)
	cradle.transform = Transform3D(_drum_basis(p), c)
	root.add_child(cradle)
	var depth := Units.to_m(p["depth"], "in")
	var foot_mesh := MeshKit.rounded_box(Vector3(0.05, 0.03, depth + 0.3), 0.005)
	for side in [1.0, -1.0]:
		var pivot := Vector3(side * (r + 0.06), c.y, 0)
		root.add_child(MeshKit.tube(Vector3(side * (r + 0.035), c.y, 0), pivot, 0.012, hw, 10))
		root.add_child(_tilt_knob(pivot, Vector3(side, 0, 0), hw))
		root.add_child(MeshKit.tube(pivot, Vector3(side * (r + 0.06), 0.06, 0), 0.016, hw, 12))
		root.add_child(MeshKit.instance(foot_mesh, hw, MeshKit.at(Vector3(side * (r + 0.06), 0.045, 0))))
		for z in [-1.0, 1.0]:
			root.add_child(_caster(Vector3(side * (r + 0.06), 0, z * (depth * 0.5 + 0.12)), Vector3.BACK, 0.014, 0.03, finish))
	root.add_child(MeshKit.tube(Vector3(-(r + 0.06), 0.06, 0), Vector3(r + 0.06, 0.06, 0), 0.014, hw, 10))


## A hand knob on a pivot at `at`, its axis out along `out`: a hub with five
## rounded lobes round its outer end.
func _tilt_knob(at: Vector3, out: Vector3, hw: Material) -> Node3D:
	var n := Node3D.new()
	n.name = "TiltKnob"
	n.transform = Socket.frame(at, out)
	n.add_child(MeshKit.lathe_instance(PackedVector2Array([Vector2(0, 0.014), Vector2(0.009, 0.014), Vector2(0.0115, 0.011),
		Vector2(0.0115, 0.002), Vector2(0.008, 0.0), Vector2(0, 0.0)]), Pbr.plastic(Color(0.05, 0.05, 0.05), 0.45), 24))
	for i in 5:
		var a := TAU * i / 5.0
		var lobe := MeshKit.sphere(0.0072, Pbr.plastic(Color(0.05, 0.05, 0.05), 0.45), 12)
		lobe.position = Vector3(sin(a) * 0.0135, 0.008, cos(a) * 0.0135)
		n.add_child(lobe)
	var cap := MeshKit.cylinder(0.006, 0.002, hw, 16)
	cap.position = Vector3(0, 0.0148, 0)
	n.add_child(cap)
	return Detail.tag(n, "tilt_knob")


## A twin-wheel caster standing on the floor at `at` (y ignored), rolling
## along `roll`: two tyres of `wheel_r` either side of a body up to `top_y`.
func _caster(at: Vector3, roll: Vector3, wheel_r: float, top_y: float, finish: String) -> Node3D:
	var n := Node3D.new()
	n.name = "Caster"
	var fwd := Vector3(roll.x, 0, roll.z).normalized()
	var axle := Vector3.UP.cross(fwd).normalized()
	n.transform = Transform3D(Basis(axle, Vector3.UP, fwd), Vector3(at.x, 0, at.z))
	var width := wheel_r * 0.75
	var tyre := MeshKit.shared("caster_tyre:%.4f" % wheel_r, func() -> Mesh:
		return MeshKit.lathe(MeshKit.rounded_outline(wheel_r * 0.35, wheel_r, -width * 0.5, width * 0.5, width * 0.3), 24))
	var body_w := wheel_r * 0.6
	for s in [-1.0, 1.0]:
		var x: float = s * (body_w * 0.5 + width * 0.5 + 0.001)
		n.add_child(MeshKit.instance(tyre, Materials.rubber(), Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(x, wheel_r, 0))))
		var hub := MeshKit.cylinder(wheel_r * 0.36, width * 1.05, Materials.hardware(finish), 16)
		hub.transform = Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(x, wheel_r, 0))
		n.add_child(hub)
	var body := MeshKit.instance(MeshKit.rounded_box(Vector3(body_w, top_y - wheel_r * 0.6, wheel_r * 1.4), minf(0.004, body_w * 0.3), 2),
		Materials.hardware("black"), MeshKit.at(Vector3(0, (top_y + wheel_r * 0.6) * 0.5, 0)))
	n.add_child(body)
	return Detail.tag(n, "caster")


func strike_points(p: Dictionary) -> Array[Dictionary]:
	if id == "timpani":
		return [DrumCommon.strike("head", "Head", Vector3(0, Units.to_m(p["head_height"], "cm"), 0), Vector3.UP, _r(p) * 0.35)]
	var n := _axis(p)
	return [DrumCommon.strike("batter", "Batter head", _centre(p) + n * Units.to_m(p["depth"], "in") * 0.5, n, _r(p) * 0.35)]


func collision_shapes(p: Dictionary) -> Array[Dictionary]:
	if id == "timpani":
		var hh := Units.to_m(p["head_height"], "cm")
		return [DrumCommon.upright_cylinder(Vector3(0, hh * 0.5, 0), _r(p) + 0.03, hh * 0.5)]
	return [{"type": "cylinder", "center": _centre(p), "axis": _axis(p), "radius": _r(p) + 0.03, "half_height": Units.to_m(p["depth"], "in") * 0.5}]


func parts_label(p: Dictionary, display: String) -> String:
	if id == "timpani":
		return "Timpani %s" % Units.format_param(p["diameter"], "in", display)
	return DrumCommon.label("Concert bass drum", p, display)
