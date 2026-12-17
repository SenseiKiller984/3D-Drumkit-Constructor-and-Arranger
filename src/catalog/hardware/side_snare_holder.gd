class_name SideSnareHolder
extends PartType
## Short arm for a clamp that holds a side snare: a rod `angle` down from
## straight up toward local -Z, a short post up from its tip, and the snare
## stand's tilting basket on top, leaning toward the arm's reach (PlanAdd
## turns the reach toward the drummer).

const POST := 0.03


func _init() -> void:
	id = "side_snare_holder"
	name = "Side snare holder"
	category = "hardware"
	subcategory = "Clamps & arms"
	description = "Short arm with a tilting snare basket, on a multi-clamp, for a side snare."
	mounts_on = PackedStringArray([Socket.CLAMP_OUT])
	params = [
		ParamDef.number("length", "Length", "cm", 10, 30, 15),
		ParamDef.number("angle", "Angle (0 = up, 90 = level)", "deg", 0, 135, 90),
		ParamDef.number("tilt", "Tilt", "deg", 0, 30, 8),
		ParamDef.number("basket", "Basket size", "in", 8, 15, 10),
		HardwareCommon.finish_param(),
	]


func _tip(p: Dictionary) -> Vector3:
	return HardwareCommon.arm_dir(p["angle"], 0.0) * Units.to_m(p["length"], "cm")


func _axis(p: Dictionary) -> Vector3:
	return HardwareCommon.tilted_axis(p["tilt"], 180.0)


func sockets(p: Dictionary) -> Array[Socket]:
	return [Socket.at("basket", Socket.SNARE_BASKET, "Basket", _tip(p) + Vector3(0, POST + SnareStand.BASKET_RISE, 0), _axis(p))]


func build(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "SideSnareHolder"
	var finish: String = p.get("hardware", "chrome")
	var hw := Materials.hardware(finish)
	var tip := _tip(p)
	root.add_child(MeshKit.tube(Vector3(0, -0.02, 0), Vector3.ZERO, 0.009, hw, 10))
	root.add_child(MeshKit.sphere(0.013, hw, 10))
	root.add_child(MeshKit.tube(Vector3.ZERO, tip, 0.0085, hw, 10))
	var knuckle := MeshKit.sphere(0.012, hw, 10)
	knuckle.position = tip
	root.add_child(knuckle)
	var joint := tip + Vector3(0, POST, 0)
	root.add_child(MeshKit.tube(tip, joint, 0.0085, hw, 10))
	if Detail.high():
		root.add_child(StandKit.memory_lock(tip + Vector3(0, 0.014, 0), Vector3.UP, 0.0085, finish))
	SnareStand.add_basket(root, joint, _axis(p), float(p["basket"]), finish)
	return root


func parts_label(_p: Dictionary, _display: String) -> String:
	return name
