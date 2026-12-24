class_name SnareDrum
extends PartType
## Snare drum, centred on its origin with the batter head up. It sits in a
## snare basket by its bottom hoop.


func _init() -> void:
	id = "snare_drum"
	name = "Snare drum"
	category = "drums"
	subcategory = "Snares"
	description = "Snare with wires under the bottom head. Sizes 8–16 in, 3–9 in deep."
	mounts_on = PackedStringArray([Socket.SNARE_BASKET])
	default_holder = "snare_stand"
	params = [
		ParamDef.number("diameter", "Diameter", "in", 8, 16, 14).in_group("Size"),
		ParamDef.number("depth", "Depth", "in", 3, 9, 5.5).in_group("Size"),
		ParamDef.choice("shell", "Shell", DrumCommon.SHELL_MATERIALS, "wood"),
	]
	params.append_array(DrumCommon.finish_params("coated", "clear"))


## Which head the wires lie across: −1 under the bottom head (every snare
## drum), +1 on top of the batter head (a caixa with `wires` "top"). The
## wires, their end plates and straps, and the butt end mirror with it.
static func wire_side(p: Dictionary) -> float:
	return 1.0 if p.get("wires", "bottom") == "top" else -1.0


func mount_offset(p: Dictionary) -> Transform3D:
	return Transform3D(Basis(), Vector3(0, Units.to_m(p["depth"], "in") * 0.5 + 0.005, 0))


func build(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "SnareDrum"
	var r := Units.to_m(p["diameter"], "in") * 0.5
	var h := Units.to_m(p["depth"], "in")
	var opts := DrumCommon.shell_opts(p)
	var mat := DrumCommon.shell_material(str(p.get("shell", "wood")), p)
	if mat != null:
		opts["shell_material"] = mat
	root.add_child(DrumShell.build(p["diameter"], p["depth"], opts))
	var hw := Materials.hardware(p.get("hardware", "chrome"))
	# Throw-off and butt end sit in the gap between lugs at -45°, wires run between them.
	var dir := Vector3(-sin(PI * 0.25), 0, cos(PI * 0.25))
	var ws := -wire_side(p)  # 1 with the wires underneath, as every snare drum has them
	if Detail.high():
		_high_parts(root, p, r, h, dir, hw, mat)
		return root
	var throw_off := MeshKit.box(Vector3(0.03, minf(0.05, h * 0.7), 0.02), hw)
	throw_off.transform = Transform3D(Basis(Vector3.UP, atan2(dir.x, dir.z)), dir * (r + 0.012))
	root.add_child(throw_off)
	var butt := MeshKit.box(Vector3(0.026, minf(0.03, h * 0.5), 0.016), hw)
	butt.transform = Transform3D(Basis(Vector3.UP, atan2(dir.x, dir.z)), -dir * (r + 0.01) + Vector3(0, ws * (-h * 0.25), 0))
	root.add_child(butt)
	var wires := MeshKit.box(Vector3(0.075, 0.0015, r * 1.7), Materials.hardware("brushed"))
	wires.transform = Transform3D(Basis(Vector3.UP, atan2(dir.x, dir.z)), Vector3(0, ws * (-h * 0.5 - 0.0035), 0))
	root.add_child(Detail.tag(wires, "snare_wire"))
	return root


## High detail: throw-off with lever and tension knob, butt plate, 20 coiled
## wires between end plates, straps over the bottom hoop to both ends, and the
## rolled centre bead of a brass or steel shell.
func _high_parts(root: Node3D, p: Dictionary, r: float, h: float, dir: Vector3, hw: Material, shell_mat: Material) -> void:
	var ws := -wire_side(p)
	var face := Basis(Vector3.UP, atan2(dir.x, dir.z))  # local +Z out along dir
	var tall := minf(0.04, h * 0.42)  # leaves the knob clear of the top hoop
	var body := MeshKit.box(Vector3(0.024, tall, 0.012), hw)
	body.transform = Transform3D(face, dir * (r + 0.0055))
	root.add_child(body)
	var lever := MeshKit.box(Vector3(0.0055, tall * 0.9, 0.004), hw)
	lever.transform = Transform3D(face * Basis(Vector3.RIGHT, -0.12), dir * (r + 0.0145))
	root.add_child(Detail.tag(lever, "strainer_lever"))
	var stem := MeshKit.cylinder(0.0025, 0.003, hw, 10)
	stem.position = dir * (r + 0.0055) + Vector3(0, tall * 0.5 + 0.0015, 0)
	root.add_child(stem)
	var knob := MeshKit.cylinder(0.0065, 0.009, hw, 20)
	knob.position = dir * (r + 0.0055) + Vector3(0, tall * 0.5 + 0.0075, 0)
	root.add_child(Detail.tag(knob, "tension_knob"))
	var butt_tall := minf(0.026, h * 0.3)
	var butt_y := ws * (-h * 0.5 + 0.009 + butt_tall * 0.5)  # just inside the hoop on the wires' side
	var butt := MeshKit.box(Vector3(0.022, butt_tall, 0.009), hw)
	butt.transform = Transform3D(face, -dir * (r + 0.004) + Vector3(0, butt_y, 0))
	root.add_child(Detail.tag(butt, "butt_plate"))
	# Wires lie just under the bottom head (or on the batter), across a 7 cm band.
	var wire_y := ws * (-h * 0.5 - 0.0031)
	var wire_len := r * 1.45
	var across := face * Vector3.RIGHT
	var wire_mesh := MeshKit.rod_mesh(wire_len, 0.0006, 8)
	var coil := Pbr.threaded("brushed")
	for k in 20:
		var x := -0.035 + (k + 0.5) * 0.0035
		var mid := across * x + Vector3(0, wire_y, 0)
		var wire := MeshKit.along(wire_mesh, mid - dir * wire_len * 0.5, mid + dir * wire_len * 0.5, coil)
		root.add_child(Detail.tiny(Detail.tag(wire, "snare_wire")))
	var strap_mat := Materials.plastic(Color(0.03, 0.03, 0.03), 0.8)
	for end in [1.0, -1.0]:
		var d: Vector3 = dir * end
		var plate := MeshKit.box(Vector3(0.074, 0.0012, 0.012), Materials.hardware("brushed"))
		plate.transform = Transform3D(face, d * (wire_len * 0.5 + 0.006) + Vector3(0, wire_y, 0))
		root.add_child(Detail.tag(plate, "snare_end_plate"))
		# Strap: out from the plate, under the hoop's edge, up to the throw-off or butt.
		var under := ws * (-h * 0.5 - 0.0058)
		# With the wires on top the throw-off's strap stops on its knob.
		var reach_y := (-tall * 0.5 if ws > 0.0 else tall * 0.5 + 0.012) if end > 0 else butt_y - ws * butt_tall * 0.5
		var pts := [d * (wire_len * 0.5 + 0.012) + Vector3(0, wire_y, 0), d * (r - 0.003) + Vector3(0, under, 0),
			d * (r + 0.0058) + Vector3(0, under, 0), d * (r + 0.0058) + Vector3(0, reach_y, 0)]
		for i in 3:
			root.add_child(_strap(pts[i], pts[i + 1], across, strap_mat))
	if str(p.get("shell", "wood")) in ["brass", "steel"]:
		var bead := MeshKit.ring(r - 0.0015, 0.0022, shell_mat, 56)
		root.add_child(Detail.tag(bead, "shell_bead"))


## A flat strap from a to b, `across` its width.
static func _strap(a: Vector3, b: Vector3, across: Vector3, mat: Material) -> MeshInstance3D:
	var z := (b - a).normalized()
	var x := (across - z * across.dot(z)).normalized()
	var strap := MeshKit.box(Vector3(0.012, 0.0006, a.distance_to(b)), mat)
	strap.transform = Transform3D(Basis(x, z.cross(x), z), (a + b) * 0.5)
	return strap


func sockets(p: Dictionary) -> Array[Socket]:
	return DrumCommon.hoop_sockets(strike_points(p))


func strike_points(p: Dictionary) -> Array[Dictionary]:
	var r := Units.to_m(p["diameter"], "in") * 0.5
	var h := Units.to_m(p["depth"], "in")
	return [DrumCommon.batter_strike(Vector3(0, h * 0.5, 0), r)]


func parts_label(p: Dictionary, display: String) -> String:
	return DrumCommon.label("Snare", p, display)
