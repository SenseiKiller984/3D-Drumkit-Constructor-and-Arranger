class_name Throne
extends PartType
## Drum throne: tripod base, threaded spindle, round or saddle seat. The
## drummer sits on it facing -Z; the kit's mirror line runs through it.


func _init() -> void:
	id = "throne"
	name = "Throne"
	category = "hardware"
	subcategory = "Thrones"
	description = "Drummer's seat, round or saddle, 46–74 cm high."
	mounts_on = PackedStringArray(["floor"])
	params = [
		ParamDef.choice("seat", "Seat", [["round", "Round"], ["saddle", "Saddle"]], "round"),
		ParamDef.number("seat_height", "Seat height", "cm", 46, 74, 56),
		ParamDef.number("seat_diameter", "Seat diameter", "cm", 30, 40, 35),
		ParamDef.boolean("backrest", "Backrest", false),
		HardwareCommon.finish_param(),
	]
	params.append_array(HardwareCommon.leg_params(45, 65, 55))


func build(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "Throne"
	var finish: String = p.get("hardware", "chrome")
	var hw := Materials.hardware(finish)
	var seat_h := Units.to_m(p["seat_height"], "cm")
	var r := Units.to_m(p["seat_diameter"], "cm") * 0.5
	var base_cm := 24.0
	var tri := StandKit.tripod(float(p.get("leg_spread", 55.0)), base_cm, finish, p.get("braced", "double"))
	root.add_child(tri)
	var cushion_h := 0.09
	var top_of_tube := seat_h - cushion_h - 0.015
	root.add_child(MeshKit.tube(Vector3(0, 0.1, 0), Vector3(0, top_of_tube, 0), 0.016, hw, 16))
	if Detail.high():
		_high_spindle(root, top_of_tube, finish)
	else:
		var spindle := MeshKit.cylinder(0.011, 0.05, Materials.hardware("brushed"), 12)
		spindle.position = Vector3(0, top_of_tube + 0.01, 0)
		root.add_child(spindle)
	var plate := MeshKit.cylinder(r * 0.6, 0.012, Materials.hardware("black"), 24)
	plate.position = Vector3(0, seat_h - cushion_h - 0.006, 0)
	root.add_child(plate)
	var vinyl := Pbr.surface("vinyl", Color(0.05, 0.05, 0.055)) if Detail.high() else Materials.plastic(Color(0.05, 0.05, 0.055), 0.55)
	if Detail.high():
		_high_seat(root, p.get("seat", "round") == "saddle", seat_h, r, cushion_h, vinyl)
	elif p.get("seat", "round") == "saddle":
		# A saddle: wide at the back (+Z), narrow horn at the front, dipped in the middle.
		var prof := PackedVector2Array([Vector2(0, cushion_h), Vector2(r * 0.8, cushion_h - 0.004), Vector2(r, cushion_h * 0.75), Vector2(r, 0.0), Vector2(0, 0.0)])
		var body := MeshKit.lathe_instance(prof, vinyl, 40)
		body.scale = Vector3(1.0, 1.0, 1.15)
		body.position = Vector3(0, seat_h - cushion_h, 0.03)
		root.add_child(body)
		var rim := MeshKit.box(Vector3(r * 2.0, 0.025, 0.05), vinyl)
		rim.position = Vector3(0, seat_h - 0.012, r * 0.9)
		root.add_child(rim)
	else:
		var prof := PackedVector2Array([Vector2(0, cushion_h), Vector2(r * 0.85, cushion_h), Vector2(r, cushion_h * 0.7), Vector2(r, cushion_h * 0.15), Vector2(r * 0.94, 0.0), Vector2(0, 0.0)])
		var cushion := MeshKit.lathe_instance(prof, vinyl, 40)
		cushion.position = Vector3(0, seat_h - cushion_h, 0)
		root.add_child(cushion)
	if p.get("backrest", false):
		root.add_child(MeshKit.tube(Vector3(0, seat_h - cushion_h, r * 0.7), Vector3(0, seat_h + 0.25, r + 0.06), 0.01, hw, 10))
		var pad := MeshKit.box(Vector3(0.24, 0.16, 0.05), vinyl)
		pad.transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-12)), Vector3(0, seat_h + 0.25, r + 0.07))
		root.add_child(pad)
	return root


## High detail spindle: threaded, entering the tube through a height lock
## (a clamping collar with a wing bolt).
func _high_spindle(root: Node3D, top_of_tube: float, finish: String) -> void:
	var a := Vector3(0, top_of_tube - 0.015, 0)
	var b := Vector3(0, top_of_tube + 0.035, 0)
	root.add_child(MeshKit.along(MeshKit.rod_mesh(0.05, 0.011, 24), a, b, Pbr.threaded("brushed")))
	var lock := Node3D.new()
	lock.name = "HeightLock"
	var y := top_of_tube
	lock.add_child(MeshKit.lathe_instance(PackedVector2Array([Vector2(0.0112, y + 0.002), Vector2(0.02, y + 0.002),
		Vector2(0.022, y), Vector2(0.022, y - 0.026), Vector2(0.0205, y - 0.028), Vector2(0.016, y - 0.028)]), Materials.hardware(finish), 40))
	lock.add_child(StandKit.wing_bolt(finish, Vector3(0, y - 0.013, 0.021), Vector3(0, 0, 1)))
	root.add_child(Detail.tag(lock, "height_lock"))


## High detail seat: the top sewn from six puffed panels, a side band, piping
## round the top edge (and the bottom edge of a round seat), and a saddle's
## padded rear roll. The shapes follow Normal's profiles; a saddle is
## stretched 1.15× front to back and set 3 cm back, as in Normal.
func _high_seat(root: Node3D, saddle: bool, seat_h: float, r: float, ch: float, vinyl: Material) -> void:
	var y0 := seat_h - ch
	var zs := 1.15 if saddle else 1.0
	var zo := 0.03 if saddle else 0.0
	var top: PackedVector2Array
	var band: PackedVector2Array
	if saddle:
		top = PackedVector2Array([Vector2(0, ch), Vector2(r * 0.75, ch - 0.004), Vector2(r * 0.88, ch - 0.008), Vector2(r * 0.96, ch * 0.86), Vector2(r, ch * 0.75)])
		band = PackedVector2Array([Vector2(r, ch * 0.75), Vector2(r, ch * 0.06), Vector2(r * 0.97, 0.0), Vector2(0, 0.0)])
	else:
		top = PackedVector2Array([Vector2(0, ch), Vector2(r * 0.8, ch), Vector2(r * 0.9, ch * 0.97), Vector2(r * 0.97, ch * 0.88), Vector2(r, ch * 0.7)])
		band = PackedVector2Array([Vector2(r, ch * 0.7), Vector2(r, ch * 0.15), Vector2(r * 0.94, 0.0), Vector2(0, 0.0)])
	var place := func(q: Vector2, a: float) -> Vector3:
		return Vector3(q.x * cos(a), y0 + q.y, q.x * sin(a) * zs + zo)
	const PANELS := 6
	for k in PANELS:
		var a0 := TAU * k / PANELS
		var f := func(u: float, v: float) -> Vector3:
			var puff := 0.006 * sin(PI * u) * sin(PI * minf(v * 1.15, 1.0))
			return place.call(_poly_at(top, v), a0 + u * TAU / PANELS) + Vector3(0, puff, 0)
		var panel := MeshInstance3D.new()
		panel.mesh = MeshKit.surface_grid(f, 10, 12)
		panel.material_override = vinyl
		panel.name = "SeatPanel"
		root.add_child(Detail.tag(panel, "seat_panel"))
	var side := MeshInstance3D.new()
	side.mesh = MeshKit.surface_grid(func(u: float, v: float) -> Vector3: return place.call(_poly_at(band, v), TAU * u), 96, 12, false, true)
	side.material_override = vinyl
	side.name = "SideBand"
	root.add_child(side)
	var edges: Array[Vector2] = [top[top.size() - 1] + Vector2(0.0012, 0)]
	if not saddle:
		edges.append(band[1] + Vector2(0.0012, 0))
	for e in edges:
		var piping := MeshInstance3D.new()
		piping.mesh = MeshKit.sweep(func(u: float) -> Vector3: return place.call(e, TAU * u), 0.0032, 96, 8, true)
		piping.material_override = vinyl
		piping.name = "Piping"
		root.add_child(Detail.tag(piping, "piping"))
	if saddle:
		# The padded roll across the back of a saddle (Normal's back rim).
		var roll_at := Vector2(r * 0.9, ch - 0.012)
		var a_from := 0.3
		var a_to := PI - 0.3
		var roll := MeshInstance3D.new()
		roll.mesh = MeshKit.sweep(func(u: float) -> Vector3: return place.call(roll_at, lerpf(a_from, a_to, u)), 0.0125, 40, 12)
		roll.material_override = vinyl
		roll.name = "Roll"
		root.add_child(Detail.tag(roll, "seat_roll"))
		for a in [a_from, a_to]:
			var end := MeshKit.sphere(0.0125, vinyl, 16)
			end.position = place.call(roll_at, a)
			root.add_child(end)


## The point a fraction `s` of the way along a polyline, by length.
static func _poly_at(pts: PackedVector2Array, s: float) -> Vector2:
	var total := 0.0
	for i in range(1, pts.size()):
		total += pts[i - 1].distance_to(pts[i])
	var want := clampf(s, 0.0, 1.0) * total
	for i in range(1, pts.size()):
		var seg := pts[i - 1].distance_to(pts[i])
		if want <= seg or i == pts.size() - 1:
			return pts[i - 1].lerp(pts[i], clampf(want / maxf(seg, 1e-9), 0.0, 1.0))
		want -= seg
	return pts[pts.size() - 1]


func collision_shapes(p: Dictionary) -> Array[Dictionary]:
	var seat_h := Units.to_m(p["seat_height"], "cm")
	return [{"type": "cylinder", "center": Vector3(0, seat_h - 0.045, 0), "axis": Vector3.UP, "radius": Units.to_m(p["seat_diameter"], "cm") * 0.5, "half_height": 0.045}]


func parts_label(p: Dictionary, _display: String) -> String:
	var s := "Throne, %s seat" % ("saddle" if p.get("seat", "round") == "saddle" else "round")
	return s + (" with backrest" if p.get("backrest", false) else "")
