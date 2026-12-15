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
	var throw_off := MeshKit.box(Vector3(0.03, minf(0.05, h * 0.7), 0.02), hw)
	throw_off.transform = Transform3D(Basis(Vector3.UP, atan2(dir.x, dir.z)), dir * (r + 0.012))
	root.add_child(throw_off)
	var butt := MeshKit.box(Vector3(0.026, minf(0.03, h * 0.5), 0.016), hw)
	butt.transform = Transform3D(Basis(Vector3.UP, atan2(dir.x, dir.z)), -dir * (r + 0.01) + Vector3(0, -h * 0.25, 0))
	root.add_child(butt)
	var wires := MeshKit.box(Vector3(0.075, 0.0015, r * 1.7), Materials.hardware("brushed"))
	wires.transform = Transform3D(Basis(Vector3.UP, atan2(dir.x, dir.z)), Vector3(0, -h * 0.5 - 0.0035, 0))
	root.add_child(wires)
	return root


func strike_points(p: Dictionary) -> Array[Dictionary]:
	var r := Units.to_m(p["diameter"], "in") * 0.5
	var h := Units.to_m(p["depth"], "in")
	return [DrumCommon.batter_strike(Vector3(0, h * 0.5, 0), r)]


func collision_shapes(p: Dictionary) -> Array[Dictionary]:
	var r := Units.to_m(p["diameter"], "in") * 0.5
	var h := Units.to_m(p["depth"], "in")
	return [DrumCommon.upright_cylinder(Vector3.ZERO, r + 0.015, h * 0.5 + 0.008)]


func parts_label(p: Dictionary, display: String) -> String:
	return DrumCommon.label("Snare", p, display)
