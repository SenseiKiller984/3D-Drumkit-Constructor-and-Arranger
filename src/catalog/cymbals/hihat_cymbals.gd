class_name HihatCymbals
extends PartType
## A pair of hi-hat cymbals. The bottom cymbal rests on the stand's seat at the
## origin; the top cymbal hangs from the clutch `gap` above it at the edges.


func _init() -> void:
	id = "hihat_cymbals"
	name = "Hi-hat cymbals"
	category = "cymbals"
	subcategory = "Hi-hats"
	description = "Matched pair of hi-hat cymbals, 10–18 in."
	mounts_on = PackedStringArray([Socket.HIHAT])
	default_holder = "hihat_stand"
	params = [
		ParamDef.number("size", "Size", "in", 10, 18, 14, 1.0),
		ParamDef.choice("top_weight", "Top weight", Cymbal.WEIGHTS, "medium"),
		ParamDef.choice("bottom_weight", "Bottom weight", Cymbal.WEIGHTS, "heavy"),
		ParamDef.choice("finish", "Finish", Materials.CYMBAL_FINISHES, "traditional").in_group("Finish"),
		ParamDef.number("gap", "Open gap", "cm", 0, 5, 1.0, 0.1),
	]


## Height of the top cymbal's origin (underside of its bell).
func top_origin_y(p: Dictionary) -> float:
	var bottom := CymbalMesh.profile("hihat", p["size"], p["bottom_weight"])
	var top := CymbalMesh.profile("hihat", p["size"], p["top_weight"])
	return CymbalMesh.edge_y(bottom).x + Units.to_m(p["gap"], "cm") - CymbalMesh.edge_y(top).y


func build(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "HihatCymbals"
	root.add_child(CymbalMesh.build("hihat", p["size"], p["bottom_weight"], p["finish"], {"topper": false}))
	var top := CymbalMesh.build("hihat", p["size"], p["top_weight"], p["finish"], {"topper": false})
	var y := top_origin_y(p)
	top.position = Vector3(0, y, 0)
	root.add_child(top)
	# Clutch: felts and nuts clamping the top cymbal.
	var cap := CymbalMesh.top_y(CymbalMesh.profile("hihat", p["size"], p["top_weight"]))
	var hw := Materials.hardware("chrome")
	var felt_low := MeshKit.cylinder(0.016, 0.006, Materials.felt(), 16)
	felt_low.position = Vector3(0, y - 0.003, 0)
	root.add_child(felt_low)
	var felt_high := MeshKit.cylinder(0.016, 0.006, Materials.felt(), 16)
	felt_high.position = Vector3(0, y + cap + 0.003, 0)
	root.add_child(felt_high)
	var clutch := MeshKit.cylinder(0.011, 0.03, hw, 16)
	clutch.position = Vector3(0, y + cap + 0.021, 0)
	root.add_child(clutch)
	return root


func strike_points(p: Dictionary) -> Array[Dictionary]:
	var r := Units.to_m(p["size"], "in") * 0.5
	var top := CymbalMesh.profile("hihat", p["size"], p["top_weight"])
	var y := top_origin_y(p) + CymbalMesh.surface_y(top, r * 0.7)
	return [{"id": "top", "label": "Top cymbal", "limb": "hand", "pos": Vector3(0, y, 0), "normal": Vector3.UP, "ring": r * 0.7}]


func collision_shapes(p: Dictionary) -> Array[Dictionary]:
	var r := Units.to_m(p["size"], "in") * 0.5
	var bottom := CymbalMesh.profile("hihat", p["size"], p["bottom_weight"])
	var top := CymbalMesh.profile("hihat", p["size"], p["top_weight"])
	var lo := CymbalMesh.edge_y(bottom).y
	var hi := top_origin_y(p) + CymbalMesh.top_y(top)
	return [{"type": "cylinder", "center": Vector3(0, (lo + hi) * 0.5, 0), "axis": Vector3.UP, "radius": r, "half_height": maxf((hi - lo) * 0.5, 0.015)}]


func parts_label(p: Dictionary, display: String) -> String:
	return "Hi-hat cymbals %s (pair)" % Units.format_param(p["size"], "in", display)
