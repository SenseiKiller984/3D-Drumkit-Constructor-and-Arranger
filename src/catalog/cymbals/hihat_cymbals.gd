class_name HihatCymbals
extends PartType
## A pair of hi-hat cymbals. The bottom cymbal rests on the stand's seat at the
## origin; the top cymbal hangs from the clutch `gap` above it at the edges.
## Extras: low volume (both cymbals) and a jingle ring on the clutch.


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
		ParamDef.boolean("low_volume", "Low volume", false).in_group("Extras"),
		ParamDef.boolean("jingle_ring", "Jingle ring", false).in_group("Extras"),
	]


## Height of the top cymbal's origin (underside of its bell).
func top_origin_y(p: Dictionary) -> float:
	var bottom := CymbalMesh.profile("hihat", p["size"], p["bottom_weight"])
	var top := CymbalMesh.profile("hihat", p["size"], p["top_weight"])
	return CymbalMesh.edge_y(bottom).x + Units.to_m(p["gap"], "cm") - CymbalMesh.edge_y(top).y


func build(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "HihatCymbals"
	var opts := {"topper": false, "low_volume": p.get("low_volume", false)}
	root.add_child(CymbalMesh.build("hihat", p["size"], p["bottom_weight"], p["finish"], opts))
	var top := CymbalMesh.build("hihat", p["size"], p["top_weight"], p["finish"], opts)
	var y := top_origin_y(p)
	top.position = Vector3(0, y, 0)
	root.add_child(top)
	# Clutch: felts and nuts clamping the top cymbal.
	var cap := CymbalMesh.top_y(CymbalMesh.profile("hihat", p["size"], p["top_weight"]))
	var hw := Materials.hardware("chrome")
	if p.get("jingle_ring", false):
		root.add_child(CymbalMesh.jingle_ring(y + cap + 0.024))
	if Detail.high():
		_high_clutch(root, y, cap, hw)
		return root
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


## High detail: the clutch's threaded rod with a lock nut and felt under the
## top cymbal and a felt and lock nut over it, the clutch body with its wing
## screw, and a felt on the stand's cup under the bottom cymbal.
func _high_clutch(root: Node3D, y: float, cap: float, hw: Material) -> void:
	root.add_child(MeshKit.along(MeshKit.rod_mesh(cap + 0.022, 0.003, 10), Vector3(0, y - 0.01, 0), Vector3(0, y + cap + 0.012, 0), Pbr.threaded("chrome")))
	root.add_child(CymbalMesh.felt(y - 0.006, y, 0.016))
	root.add_child(CymbalMesh.felt(y + cap, y + cap + 0.006, 0.016))
	for at in [y - 0.008, y + cap + 0.008]:
		var nut := MeshKit.cylinder(0.0075, 0.004, hw, 6)
		nut.position = Vector3(0, at, 0)
		nut.name = "LockNut"
		root.add_child(Detail.tiny(Detail.tag(nut, "lock_nut")))
	var clutch := Node3D.new()
	clutch.name = "Clutch"
	var body := MeshKit.cylinder(0.011, 0.026, hw, 20)
	body.position = Vector3(0, y + cap + 0.023, 0)
	clutch.add_child(body)
	var screw_y := y + cap + 0.028
	clutch.add_child(MeshKit.tube(Vector3(0.011, screw_y, 0), Vector3(0.02, screw_y, 0), 0.0028, hw, 10))
	var wing := MeshKit.box(Vector3(0.003, 0.011, 0.018), hw)
	wing.position = Vector3(0.0215, screw_y, 0)
	clutch.add_child(wing)
	root.add_child(Detail.tag(clutch, "clutch"))
	var cup := CymbalMesh.felt(-0.005, 0.0, 0.024)
	Detail.tag(cup, "cup_felt")
	root.add_child(cup)


func strike_points(p: Dictionary) -> Array[Dictionary]:
	var r := Units.to_m(p["size"], "in") * 0.5
	var top := CymbalMesh.profile("hihat", p["size"], p["top_weight"])
	var y := top_origin_y(p) + CymbalMesh.surface_y(top, r * 0.7)
	return [{"id": "top", "label": "Top cymbal", "limb": "hand", "pos": Vector3(0, y, 0), "normal": Vector3.UP, "ring": r * 0.7, "radius": r}]


func parts_label(p: Dictionary, display: String) -> String:
	var features: Array[String] = []
	if p.get("jingle_ring", false):
		features.append("a jingle ring")
	return "Hi-hat cymbals %s (pair)" % Units.format_param(p["size"], "in", display) + Cymbal.extras_text(p.get("low_volume", false), features)
