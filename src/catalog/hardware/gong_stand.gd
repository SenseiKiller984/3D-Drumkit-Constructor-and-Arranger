class_name GongStand
extends PartType
## Gong frame: two posts at x = ±width/2 on T feet and a top bar at `frame_height`.
## The gong hangs from the bar centre (`hang`) with its face toward +Z.

const POST_R := 0.016
const FOOT := 0.6


func _init() -> void:
	id = "gong_stand"
	name = "Gong stand"
	category = "hardware"
	subcategory = "Special stands"
	description = "Floor frame that hangs a gong or tam-tam facing the drummer."
	mounts_on = PackedStringArray(["floor"])
	params = [
		ParamDef.number("frame_width", "Frame width", "cm", 70, 180, 110),
		ParamDef.number("frame_height", "Frame height", "cm", 90, 220, 160),
		HardwareCommon.finish_param(),
	]


func _w(p: Dictionary) -> float:
	return Units.to_m(p["frame_width"], "cm") * 0.5


func _h(p: Dictionary) -> float:
	return Units.to_m(p["frame_height"], "cm")


func sockets(p: Dictionary) -> Array[Socket]:
	return [Socket.at("hang", Socket.GONG_HANG, "Hanger", Vector3(0, _h(p), 0), Vector3.UP)]


func build(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "GongStand"
	var hw := Materials.hardware(p.get("hardware", "black"))
	var w := _w(p)
	var h := _h(p)
	for sx in [-1.0, 1.0]:
		root.add_child(MeshKit.tube(Vector3(sx * w, 0.03, 0), Vector3(sx * w, h, 0), POST_R, hw, 14))
		root.add_child(MeshKit.tube(Vector3(sx * w, 0.025, -FOOT / 2.0), Vector3(sx * w, 0.025, FOOT / 2.0), POST_R, hw, 12))
		for sz in [-1.0, 1.0]:
			var foot := MeshKit.sphere(0.022, Materials.rubber(), 10)
			foot.position = Vector3(sx * w, 0.022, sz * FOOT / 2.0)
			root.add_child(foot)
			root.add_child(MeshKit.tube(Vector3(sx * w, 0.03, sz * FOOT * 0.3), Vector3(sx * w, 0.3, 0), 0.007, hw, 8))
		var cap := MeshKit.sphere(POST_R * 1.4, hw, 12)
		cap.position = Vector3(sx * w, h, 0)
		root.add_child(cap)
	root.add_child(MeshKit.tube(Vector3(-w, h, 0), Vector3(w, h, 0), POST_R, hw, 14))
	if Detail.high():
		# Two hooks on top of the bar keep the gong's cord loops in place.
		for sx in [-1.0, 1.0]:
			var hook_n := Node3D.new()
			hook_n.name = "Hook"
			var foot := Vector3(sx * 0.03, h + POST_R - 0.002, 0)
			hook_n.add_child(MeshKit.tube(foot, foot + Vector3(0, 0.009, 0), 0.0016, hw, 8))
			var curl := MeshKit.ring(0.004, 0.0016, hw, 14)
			curl.transform = Transform3D(Basis(Vector3.BACK, PI / 2.0), foot + Vector3(0, 0.013, 0.0))
			hook_n.add_child(curl)
			root.add_child(Detail.tag(hook_n, "gong_hook"))
		return root
	var hook := MeshKit.ring(0.018, 0.003, hw, 16)
	hook.transform = Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0, h - 0.01, 0))
	root.add_child(hook)
	return root


func collision_shapes(p: Dictionary) -> Array[Dictionary]:
	var w := _w(p)
	var h := _h(p)
	return [
		{"type": "capsule", "a": Vector3(-w, 0.03, 0), "b": Vector3(-w, h, 0), "radius": POST_R},
		{"type": "capsule", "a": Vector3(w, 0.03, 0), "b": Vector3(w, h, 0), "radius": POST_R},
		{"type": "capsule", "a": Vector3(-w, h, 0), "b": Vector3(w, h, 0), "radius": POST_R},
	]
