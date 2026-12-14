class_name TubeToms
extends PartType
## A row of single-headed tubes on one bar, heads level at y = 0 and the tubes
## hanging down to their lengths, from shortest to longest. A bracket behind
## the middle of the bar (-Z side) takes the tom arm's rod. `order` puts the
## shortest tube on the left or the right (and swaps in a mirrored kit).

const SPACING := 0.02
const ROD_DROP := 0.14


func _init() -> void:
	id = "tube_toms"
	name = "Tube toms"
	category = "drums"
	subcategory = "Toms"
	description = "A set of 1–8 single-headed tube toms on one bar, about 6 in across, in rising lengths."
	mounts_on = PackedStringArray([Socket.TOM_POST])
	default_holder = "tom_stand"
	params = [
		ParamDef.number("count", "Tubes", "count", 1, 8, 4).in_group("Size"),
		ParamDef.number("diameter", "Diameter", "in", 5, 8, 6).in_group("Size"),
		ParamDef.number("shortest", "Shortest tube", "in", 8, 16, 11).in_group("Size"),
		ParamDef.number("longest", "Longest tube", "in", 14, 24, 23).in_group("Size"),
		ParamDef.choice("order", "Order", [["short_left", "Shortest on the left"], ["long_left", "Longest on the left"]], "short_left").mirrored("swap_enum"),
	]
	params.append_array(DrumCommon.single_head_params("lacquer", "clear"))


func _count(p: Dictionary) -> int:
	return clampi(int(round(float(p["count"]))), 1, 8)


func _r(p: Dictionary) -> float:
	return Units.to_m(p["diameter"], "in") * 0.5


## [x, length in inches] per tube, shortest first.
func _tubes(p: Dictionary) -> Array:
	var n := _count(p)
	var d := _r(p) * 2.0
	var width := n * d + (n - 1) * SPACING
	var flip := -1.0 if p.get("order", "short_left") == "long_left" else 1.0
	var out := []
	for i in n:
		var u := float(i) / (n - 1) if n > 1 else 0.0
		out.append([flip * (-width * 0.5 + d * 0.5 + i * (d + SPACING)), lerpf(float(p["shortest"]), float(p["longest"]), u)])
	return out


func _rod_end(p: Dictionary) -> Vector3:
	return Vector3(0, -ROD_DROP, -(_r(p) + 0.05))


func mount_offset(p: Dictionary) -> Transform3D:
	return Transform3D(Basis(), -_rod_end(p))


func build(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "TubeToms"
	var r := _r(p)
	var hw := Materials.hardware(p.get("hardware", "chrome"))
	var tubes := _tubes(p)
	var xs: Array[float] = []
	for tube in tubes:
		var len_m := Units.to_m(tube[1], "in")
		var shell := DrumShell.build(p["diameter"], tube[1], DrumCommon.single_opts(p))
		shell.position = Vector3(tube[0], -len_m * 0.5, 0)
		root.add_child(shell)
		var clamp := MeshKit.box(Vector3(0.03, 0.03, 0.025), hw)
		clamp.position = Vector3(tube[0], -0.03, -(r + 0.015))
		root.add_child(clamp)
		xs.append(tube[0])
	var lo: float = xs.min()
	var hi: float = xs.max()
	root.add_child(MeshKit.tube(Vector3(lo, -0.03, -(r + 0.03)), Vector3(hi, -0.03, -(r + 0.03)), 0.008, hw, 12))
	var block := MeshKit.box(Vector3(0.05, 0.05, 0.03), hw)
	block.position = Vector3(0, -0.02, -(r + 0.04))
	root.add_child(block)
	var receiver := MeshKit.cylinder(0.011, 0.06, hw, 16)
	receiver.position = Vector3(0, 0, -(r + 0.05))
	root.add_child(receiver)
	RackTom.add_rod(root, _rod_end(p), 0.03, hw)
	return root


func strike_points(p: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var i := 0
	for tube in _tubes(p):
		i += 1
		out.append(DrumCommon.strike("tube_%d" % i, "Tube %d" % i, Vector3(tube[0], 0, 0), Vector3.UP, _r(p) * 0.3))
	return out


func collision_shapes(p: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for tube in _tubes(p):
		var len_m := Units.to_m(tube[1], "in")
		out.append(DrumCommon.upright_cylinder(Vector3(tube[0], -len_m * 0.5, 0), _r(p) + 0.01, len_m * 0.5))
	return out


func parts_label(p: Dictionary, display: String) -> String:
	return "Tube toms (%d × %s)" % [_count(p), Units.format_param(p["diameter"], "in", display)]
