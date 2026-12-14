class_name RackTom
extends PartType
## Rack tom, centred on its origin with the batter head up. It hangs from a
## tom post by the bracket on its -Z side, so the drum sits toward +Z.


func _init() -> void:
	id = "rack_tom"
	name = "Rack tom"
	category = "drums"
	subcategory = "Toms"
	description = "Mounted tom on a tom post. Sizes 6–18 in; single-headed makes a concert tom."
	mounts_on = PackedStringArray([Socket.TOM_POST])
	default_holder = "tom_stand"
	params = [
		ParamDef.number("diameter", "Diameter", "in", 6, 18, 12).in_group("Size"),
		ParamDef.number("depth", "Depth", "in", 5, 16, 9).in_group("Size"),
		ParamDef.boolean("single_headed", "Single-headed (concert tom)", false),
	]
	params.append_array(DrumCommon.finish_params("coated", "clear"))


func _radius(p: Dictionary) -> float:
	return Units.to_m(p["diameter"], "in") * 0.5


func mount_offset(p: Dictionary) -> Transform3D:
	return Transform3D(Basis(), Vector3(0, 0, _radius(p) + 0.03))


func build(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "RackTom"
	var r := _radius(p)
	var opts := DrumCommon.shell_opts(p)
	opts["single"] = p.get("single_headed", false)
	root.add_child(DrumShell.build(p["diameter"], p["depth"], opts))
	var hw := Materials.hardware(p.get("hardware", "chrome"))
	var bracket := MeshKit.box(Vector3(0.045, 0.06, 0.02), hw)
	bracket.position = Vector3(0, 0, -(r + 0.012))
	root.add_child(bracket)
	var receiver := MeshKit.cylinder(0.011, 0.06, hw, 16)
	receiver.position = Vector3(0, 0, -(r + 0.03))
	root.add_child(receiver)
	root.add_child(MeshKit.tube(Vector3(0, 0, -(r + 0.02)), Vector3(0, 0, -(r + 0.03)), 0.008, hw, 10))
	return root


func strike_points(p: Dictionary) -> Array[Dictionary]:
	return [DrumCommon.batter_strike(Vector3(0, Units.to_m(p["depth"], "in") * 0.5, 0), _radius(p))]


func collision_shapes(p: Dictionary) -> Array[Dictionary]:
	return [DrumCommon.upright_cylinder(Vector3.ZERO, _radius(p) + 0.015, Units.to_m(p["depth"], "in") * 0.5 + 0.008)]


func parts_label(p: Dictionary, display: String) -> String:
	return DrumCommon.label("Concert tom" if p.get("single_headed", false) else "Rack tom", p, display)
