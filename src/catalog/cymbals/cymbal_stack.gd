class_name CymbalStack
extends PartType
## Two cymbals on one post: the bottom one bell up, the top one upside down on
## a felt `gap` above the bottom bell.


func _init() -> void:
	id = "cymbal_stack"
	name = "Cymbal stack"
	category = "cymbals"
	subcategory = "Stacks"
	description = "Two cymbals stacked on one post for a short, trashy sound."
	mounts_on = PackedStringArray([Socket.CYMBAL_POST])
	default_holder = "boom_cymbal_stand"
	params = [
		ParamDef.choice("top_kind", "Top cymbal", [["china", "China"], ["splash", "Splash"], ["crash", "Crash"], ["effect", "Effect"]], "china"),
		ParamDef.number("top_size", "Top size", "in", 6, 20, 10, 1.0),
		ParamDef.choice("bottom_kind", "Bottom cymbal", [["china", "China"], ["crash", "Crash"], ["effect", "Effect"]], "crash"),
		ParamDef.number("bottom_size", "Bottom size", "in", 8, 22, 14, 1.0),
		ParamDef.number("gap", "Gap", "cm", 0, 3, 0.5, 0.1),
		ParamDef.choice("finish", "Finish", Materials.CYMBAL_FINISHES, "traditional").in_group("Finish"),
	]


func _bottom(p: Dictionary) -> PackedVector2Array:
	return CymbalMesh.profile(p["bottom_kind"], p["bottom_size"], "medium")


func _top(p: Dictionary) -> PackedVector2Array:
	return CymbalMesh.profile(p["top_kind"], p["top_size"], "thin")


## Height where the upside-down top cymbal's bell touches its felt.
func top_base_y(p: Dictionary) -> float:
	return CymbalMesh.top_y(_bottom(p)) + 0.006 + Units.to_m(p["gap"], "cm")


func build(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "CymbalStack"
	root.add_child(CymbalMesh.build(p["bottom_kind"], p["bottom_size"], "medium", p["finish"], {"topper": false}))
	if Detail.high():
		root.add_child(CymbalMesh.felt(CymbalMesh.top_y(_bottom(p)), top_base_y(p), 0.016))
	else:
		var felt := MeshKit.cylinder(0.016, 0.006 + Units.to_m(p["gap"], "cm"), Materials.felt(), 16)
		felt.position = Vector3(0, (CymbalMesh.top_y(_bottom(p)) + top_base_y(p)) * 0.5, 0)
		root.add_child(felt)
	var top := CymbalMesh.build(p["top_kind"], p["top_size"], "thin", p["finish"], {"inverted": true})
	top.position = Vector3(0, top_base_y(p), 0)
	root.add_child(top)
	return root


func strike_points(p: Dictionary) -> Array[Dictionary]:
	var r := Units.to_m(p["top_size"], "in") * 0.5
	var y := top_base_y(p) + Cymbal.surface_height(_top(p), r * 0.7, true, "thin")
	return [{"id": "top", "label": "Top cymbal", "limb": "hand", "pos": Vector3(0, y, 0), "normal": Vector3.UP, "ring": r * 0.7}]


func collision_shapes(p: Dictionary) -> Array[Dictionary]:
	var r := Units.to_m(maxf(p["top_size"], p["bottom_size"]), "in") * 0.5
	var lo := CymbalMesh.edge_y(_bottom(p)).y
	var hi := top_base_y(p) + CymbalMesh.top_y(_top(p)) - CymbalMesh.edge_y(_top(p)).y
	return [{"type": "cylinder", "center": Vector3(0, (lo + hi) * 0.5, 0), "axis": Vector3.UP, "radius": r, "half_height": maxf((hi - lo) * 0.5, 0.015)}]


func parts_label(p: Dictionary, display: String) -> String:
	return "Cymbal stack %s %s over %s %s" % [Units.format_param(p["top_size"], "in", display), str(p["top_kind"]).replace("_", " "), Units.format_param(p["bottom_size"], "in", display), str(p["bottom_kind"]).replace("_", " ")]
