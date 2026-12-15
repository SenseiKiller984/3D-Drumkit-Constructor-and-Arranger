class_name RotoTom
extends PartType
## Roto tom: a head on a cast frame with no shell; turning the drum raises the
## head on its centre spindle by `raise`. Held from below at the centre on a
## tom post. Origin at the centre of the head.


func _init() -> void:
	id = "roto_tom"
	name = "Roto tom"
	category = "drums"
	subcategory = "Toms"
	description = "Shell-less tom on a frame, tuned by turning it. 6–18 in."
	mounts_on = PackedStringArray([Socket.TOM_POST])
	default_holder = "tom_stand"
	params = [
		ParamDef.number("diameter", "Diameter", "in", 6, 18, 10).in_group("Size"),
		ParamDef.number("raise", "Head raised", "cm", 0, 8, 3),
		ParamDef.choice("top_head", "Head", DrumCommon.HEAD_OPTIONS, "clear").in_group("Heads"),
		HardwareCommon.finish_param(),
	]


func _r(p: Dictionary) -> float:
	return Units.to_m(p["diameter"], "in") * 0.5


func _hub_y(p: Dictionary) -> float:
	return -(Units.to_m(p["raise"], "cm") + 0.06)


func _rod_end(p: Dictionary) -> Vector3:
	return Vector3(0, _hub_y(p) - 0.07, 0)


func mount_offset(p: Dictionary) -> Transform3D:
	return Transform3D(Basis(), -_rod_end(p))


func build(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "RotoTom"
	var r := _r(p)
	var hw := Materials.hardware(p.get("hardware", "chrome"))
	var head := MeshKit.lathe_instance(PackedVector2Array([Vector2(0, 0.0012), Vector2(r - 0.002, 0.0012)]), Materials.head(p.get("top_head", "clear")), 48)
	root.add_child(head)
	var hoop := MeshKit.ring(r, 0.005, hw, 48)
	hoop.position = Vector3(0, -0.002, 0)
	root.add_child(hoop)
	var frame_y := -0.03
	var frame := MeshKit.ring(r * 0.92, 0.006, hw, 40)
	frame.position = Vector3(0, frame_y, 0)
	root.add_child(frame)
	var hub_y := _hub_y(p)
	var count := DrumShell.lug_count(p["diameter"])
	for i in count:
		var a := TAU * (i + 0.5) / count
		var dir := Vector3(sin(a), 0, cos(a))
		root.add_child(MeshKit.tube(dir * r + Vector3(0, -0.004, 0), dir * r * 0.92 + Vector3(0, frame_y, 0), 0.0025, hw, 6))
	for i in 5:
		var a := TAU * i / 5.0
		var dir := Vector3(sin(a), 0, cos(a))
		root.add_child(MeshKit.tube(dir * r * 0.92 + Vector3(0, frame_y, 0), Vector3(0, hub_y, 0) + dir * 0.02, 0.005, hw, 8))
	var hub := MeshKit.cylinder(0.024, 0.03, hw, 20)
	hub.position = Vector3(0, hub_y, 0)
	root.add_child(hub)
	if Detail.high():
		# The threaded spindle the head rides up and down on.
		var spindle := MeshKit.along(MeshKit.rod_mesh(-0.006 - hub_y, 0.008, 14), Vector3(0, hub_y, 0), Vector3(0, -0.006, 0), Pbr.threaded(p.get("hardware", "chrome")))
		root.add_child(Detail.tag(spindle, "spindle"))
	else:
		root.add_child(MeshKit.tube(Vector3(0, hub_y, 0), Vector3(0, -0.006, 0), 0.008, hw, 10))
	root.add_child(MeshKit.tube(_rod_end(p), Vector3(0, hub_y, 0), 0.0085, hw, 10))
	return root


func strike_points(p: Dictionary) -> Array[Dictionary]:
	return [DrumCommon.batter_strike(Vector3.ZERO, _r(p))]


func collision_shapes(p: Dictionary) -> Array[Dictionary]:
	var hub_y := _hub_y(p)
	return [DrumCommon.upright_cylinder(Vector3(0, hub_y * 0.5, 0), _r(p) + 0.01, -hub_y * 0.5 + 0.01)]


func parts_label(p: Dictionary, display: String) -> String:
	return "Roto tom %s" % Units.format_param(p["diameter"], "in", display)
