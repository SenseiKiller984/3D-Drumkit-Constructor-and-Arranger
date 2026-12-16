class_name RemoteHihat
extends PartType
## Remote (cable) hi-hat, as two parts linked by a cable: the pedal on the
## floor ("remote_hihat_pedal") and the top unit on a clamp that holds the
## cymbals ("remote_hihat_top", which names its pedal).

const CONFIGS := {
	"remote_hihat_pedal": {"name": "Remote hi-hat pedal", "description": "Hi-hat pedal that works the cymbals through a cable, so they can sit anywhere."},
	"remote_hihat_top": {"name": "Remote hi-hat top", "description": "Cable-driven hi-hat top on a clamp; link it to a remote hi-hat pedal."},
}
const FOOT := Vector3(0, 0.05, 0.2)
const TOP_H := 0.2
## Centre height of the top unit's cable housing, just above a clamp receiver.
const HOUSING_Y := 0.06

var _pedal := true


func _init(type_id: String = "remote_hihat_pedal") -> void:
	var c: Dictionary = CONFIGS[type_id]
	id = type_id
	name = c["name"]
	description = c["description"]
	category = "hardware"
	subcategory = "Hi-hat stands"
	_pedal = type_id == "remote_hihat_pedal"
	if _pedal:
		mounts_on = PackedStringArray(["floor"])
		params = [ParamDef.number("cable_length", "Cable length", "cm", 100, 300, 150), HardwareCommon.finish_param()]
	else:
		mounts_on = PackedStringArray([Socket.CLAMP_OUT])
		params = [ParamDef.ref("pedal", "Pedal", PackedStringArray(["remote_hihat_pedal"])), HardwareCommon.finish_param()]


func sockets(_p: Dictionary) -> Array[Socket]:
	if _pedal:
		return []
	return [Socket.at("top", Socket.HIHAT, "Hi-hat seat", Vector3(0, TOP_H, 0), Vector3.UP)]


func cable_anchor(_p: Dictionary) -> Variant:
	return Vector3(0, 0.04, -0.04) if _pedal else Vector3(0, HOUSING_Y, 0)


func build(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "RemoteHihatPedal" if _pedal else "RemoteHihatTop"
	var hw := Materials.hardware(p.get("hardware", "chrome"))
	var dark := Materials.hardware("black")
	if _pedal:
		var plate := MeshKit.box(Vector3(0.1, 0.008, 0.36), dark)
		plate.position = Vector3(0, 0.004, 0.13)
		root.add_child(plate)
		var board := MeshKit.box(Vector3(0.09, 0.008, 0.25), Materials.hardware("brushed"))
		board.transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(14)), Vector3(0, 0.055, 0.17))
		root.add_child(board)
		var housing := MeshKit.box(Vector3(0.07, 0.07, 0.06), dark)
		housing.position = Vector3(0, 0.04, -0.01)
		root.add_child(housing)
		root.add_child(MeshKit.tube(Vector3(0, 0.04, -0.04), Vector3(0, 0.04, -0.07), 0.006, hw, 8))
	else:
		root.add_child(MeshKit.tube(Vector3(0, -0.03, 0), Vector3(0, TOP_H - 0.01, 0), 0.0095, hw, 12))
		# The cable housing rides on top of the clamp's receiver: below it
		# is the tube the clamp holds.
		var housing := MeshKit.box(Vector3(0.05, 0.07, 0.05), dark)
		housing.position = Vector3(0, HOUSING_Y, 0)
		root.add_child(housing)
		var seat := MeshKit.cylinder(0.022, 0.012, hw, 16)
		seat.position = Vector3(0, TOP_H - 0.006, 0)
		root.add_child(seat)
		root.add_child(MeshKit.tube(Vector3(0, TOP_H - 0.02, 0), Vector3(0, TOP_H + 0.12, 0), 0.0035, hw, 8))
	return root


func strike_points(_p: Dictionary) -> Array[Dictionary]:
	if _pedal:
		return [{"id": "foot", "label": "Footboard", "limb": "foot", "pos": FOOT, "normal": Vector3.UP, "ring": 0.0}]
	return []


func collision_shapes(_p: Dictionary) -> Array[Dictionary]:
	if _pedal:
		return [{"type": "capsule", "a": Vector3(0, 0.03, -0.02), "b": Vector3(0, 0.03, 0.28), "radius": 0.05}]
	return [{"type": "capsule", "a": Vector3(0, -0.03, 0), "b": Vector3(0, TOP_H, 0), "radius": 0.025}]
