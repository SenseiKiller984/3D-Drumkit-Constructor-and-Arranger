class_name ElectronicPad
extends PartType
## Electronic kit parts, one class with a per-type config: mesh pad, cymbal
## pad, kick trigger pad, multi-pad and drum module. Pads and the module sit on
## a centre receiver: their underside is RECEIVER_LIFT above the mount point,
## so an arm's rod (or a basket's hub) comes up into it from below.

const CONFIGS := {
	"mesh_pad": {"name": "Mesh pad", "sub": "Pads", "description": "Mesh-headed drum pad, 6–14 in, on a tom post or in a snare basket.", "mounts": [Socket.TOM_POST, Socket.SNARE_BASKET], "holder": "tom_stand"},
	"cymbal_pad": {"name": "Cymbal pad", "sub": "Pads", "description": "Rubber cymbal pad, 12–18 in, with an optional choke strip.", "mounts": [Socket.CYMBAL_POST], "holder": "boom_cymbal_stand"},
	"kick_trigger_pad": {"name": "Kick trigger pad", "sub": "Pads", "description": "Upright pad a bass drum pedal clamps to.", "mounts": ["floor"], "holder": ""},
	"multi_pad": {"name": "Multi-pad", "sub": "Pads", "description": "Sample pad with a grid of pads, in a snare basket or on a tom post.", "mounts": [Socket.SNARE_BASKET, Socket.TOM_POST], "holder": "snare_stand"},
	"drum_module": {"name": "Drum module", "sub": "Modules", "description": "Electronic drum sound module on a holder plate.", "mounts": [Socket.TOM_POST], "holder": "tom_stand"},
}
const RECEIVER_LIFT := 0.05
const MESH_PAD_DEPTH := 0.07
const SLAB := 0.055
const MODULE_TILT := 0.35


func _init(type_id: String = "mesh_pad") -> void:
	var c: Dictionary = CONFIGS[type_id]
	id = type_id
	name = c["name"]
	category = "electronic"
	subcategory = c["sub"]
	description = c["description"]
	mounts_on = PackedStringArray(c["mounts"])
	default_holder = c["holder"]
	match id:
		"mesh_pad":
			params = [
				ParamDef.number("diameter", "Diameter", "in", 6, 14, 10).in_group("Size"),
				ParamDef.boolean("rim", "Rim trigger", true),
			]
		"cymbal_pad":
			params = [
				ParamDef.number("size", "Size", "in", 12, 18, 14).in_group("Size"),
				ParamDef.boolean("choke", "Choke strip", true),
			]
		"kick_trigger_pad":
			params = [
				ParamDef.number("width", "Width", "cm", 15, 30, 20).in_group("Size"),
				ParamDef.number("height", "Height", "cm", 30, 45, 36).in_group("Size"),
			]
		"multi_pad":
			params = [
				ParamDef.number("pads", "Pads", "count", 4, 12, 9).in_group("Size"),
				ParamDef.number("width", "Width", "cm", 30, 40, 33).in_group("Size"),
				ParamDef.number("depth", "Depth", "cm", 25, 33, 28).in_group("Size"),
			]
		"drum_module":
			params = [
				ParamDef.number("width", "Width", "cm", 15, 35, 25).in_group("Size"),
				ParamDef.number("height", "Height", "cm", 10, 20, 15).in_group("Size"),
			]
	params.append(HardwareCommon.finish_param())


func _black() -> Material:
	return Materials.plastic(Color(0.06, 0.06, 0.07), 0.6)


func mount_offset(_p: Dictionary) -> Transform3D:
	match id:
		"mesh_pad", "multi_pad", "drum_module":
			return Transform3D(Basis(), Vector3(0, RECEIVER_LIFT, 0))
	return Transform3D.IDENTITY


func sockets(_p: Dictionary) -> Array[Socket]:
	if id == "kick_trigger_pad":
		return [Socket.at("pedal", Socket.PEDAL_HOOP, "Pedal clamp", Vector3(0, 0, 0.015), Vector3.UP)]
	return []


func build(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = id.capitalize().replace(" ", "")
	var hw := Materials.hardware(p.get("hardware", "chrome"))
	match id:
		"mesh_pad":
			var opts := {"single": true, "vent": false, "top_head": "mesh", "finish": "lacquer", "color": Color(0.07, 0.07, 0.08), "hardware": p.get("hardware", "chrome")}
			var shell := DrumShell.build(p["diameter"], Units.from_m(MESH_PAD_DEPTH, "in"), opts)
			shell.position = Vector3(0, MESH_PAD_DEPTH * 0.5, 0)
			root.add_child(shell)
			if p.get("rim", true):
				var rim := MeshKit.ring(Units.to_m(p["diameter"], "in") * 0.5 + 0.004, 0.007, Materials.rubber(), 40)
				rim.position = Vector3(0, MESH_PAD_DEPTH + 0.004, 0)
				root.add_child(rim)
			var base := MeshKit.cylinder(0.05, 0.012, _black(), 20)
			base.position = Vector3(0, 0.006, 0)
			root.add_child(base)
			DrumCommon.add_centre_receiver(root, hw)
		"cymbal_pad":
			var r := Units.to_m(p["size"], "in") * 0.5
			var prof := PackedVector2Array([Vector2(0.008, 0.028), Vector2(r * 0.16, 0.026), Vector2(r * 0.2, 0.014), Vector2(r, 0.0), Vector2(r, -0.008), Vector2(r * 0.2, 0.004), Vector2(r * 0.16, 0.016), Vector2(0.008, 0.018)])
			root.add_child(MeshKit.lathe_instance(prof, Materials.rubber(), 48))
			if p.get("choke", true):
				var strip := MeshKit.box(Vector3(0.12, 0.006, 0.02), _black())
				strip.position = Vector3(0, -0.006, r - 0.03)
				root.add_child(strip)
			var cable := MeshKit.cylinder(0.006, 0.02, _black(), 10)
			cable.position = Vector3(0, -0.012, r * 0.5)
			root.add_child(cable)
		"kick_trigger_pad":
			var w := Units.to_m(p["width"], "cm")
			var h := Units.to_m(p["height"], "cm")
			var plate := MeshKit.box(Vector3(w + 0.06, 0.02, 0.3), hw)
			plate.position = Vector3(0, 0.01, -0.12)
			root.add_child(plate)
			var face := MeshKit.box(Vector3(w, h, 0.05), _black())
			face.position = Vector3(0, 0.02 + h * 0.5, -0.025)
			root.add_child(face)
			var target := MeshKit.cylinder(w * 0.38, 0.004, Materials.head("mesh"), 32)
			target.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.02 + h * 0.45, 0.002))
			root.add_child(target)
			for side in [1.0, -1.0]:
				root.add_child(MeshKit.tube(Vector3(side * (w * 0.5 - 0.02), 0.02 + h * 0.8, -0.05), Vector3(side * (w * 0.5 - 0.02), 0.02, -0.25), 0.008, hw, 8))
		"multi_pad":
			var w := Units.to_m(p["width"], "cm")
			var d := Units.to_m(p["depth"], "cm")
			var body := MeshKit.box(Vector3(w, SLAB, d), _black())
			body.position = Vector3(0, SLAB * 0.5, 0)
			root.add_child(body)
			var grid := _grid(p)
			var pad_mat := Materials.plastic(Color(0.22, 0.22, 0.25), 0.8)
			for cell in grid["cells"]:
				var pad := MeshKit.box(Vector3(grid["cw"] - 0.01, 0.006, grid["ch"] - 0.01), pad_mat)
				pad.position = Vector3(cell.x, SLAB + 0.003, cell.y)
				root.add_child(pad)
			var screen := MeshKit.box(Vector3(w * 0.4, 0.004, d * 0.12), Materials.plastic(Color(0.1, 0.3, 0.45), 0.2))
			screen.position = Vector3(0, SLAB + 0.002, -d * 0.43)
			root.add_child(screen)
			DrumCommon.add_centre_receiver(root, hw, Vector2(0.12, 0.1))
		"drum_module":
			var w := Units.to_m(p["width"], "cm")
			var h := Units.to_m(p["height"], "cm")
			var tilt := Transform3D(Basis(Vector3.RIGHT, -MODULE_TILT), Vector3(0, 0.02, 0))
			var box := MeshKit.box(Vector3(w, h, 0.07), _black())
			box.transform = tilt * Transform3D(Basis(), Vector3(0, h * 0.5, 0))
			root.add_child(box)
			var screen := MeshKit.box(Vector3(w * 0.45, h * 0.3, 0.004), Materials.plastic(Color(0.1, 0.3, 0.45), 0.2))
			screen.transform = tilt * Transform3D(Basis(), Vector3(0, h * 0.68, 0.036))
			root.add_child(screen)
			for i in 4:
				var knob := MeshKit.cylinder(0.008, 0.012, hw, 12)
				knob.transform = tilt * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(-w * 0.3 + i * w * 0.2, h * 0.25, 0.04))
				root.add_child(knob)
			var holder := MeshKit.box(Vector3(w * 0.6, 0.02, 0.09), hw)
			holder.position = Vector3(0, 0.01, 0)
			root.add_child(holder)
			DrumCommon.add_centre_receiver(root, hw)
	return root


## Pad centres (x, z) on the multi-pad's top, in a grid of near-square cells.
func _grid(p: Dictionary) -> Dictionary:
	var n := clampi(int(round(float(p["pads"]))), 1, 12)
	var w := Units.to_m(p["width"], "cm")
	var d := Units.to_m(p["depth"], "cm")
	var cols := int(ceil(sqrt(float(n))))
	var rows := int(ceil(float(n) / cols))
	var cw := (w - 0.03) / cols
	var ch := (d * 0.72) / rows
	var cells: Array[Vector2] = []
	for i in n:
		var col := i % cols
		var row := i / cols
		var in_row := mini(cols, n - row * cols)
		cells.append(Vector2((col - (in_row - 1) * 0.5) * cw, -d * 0.2 + (row + 0.5) * ch))
	return {"cells": cells, "cw": cw, "ch": ch}


func strike_points(p: Dictionary) -> Array[Dictionary]:
	match id:
		"mesh_pad":
			var r := Units.to_m(p["diameter"], "in") * 0.5
			return [DrumCommon.strike("head", "Head", Vector3(0, MESH_PAD_DEPTH, 0), Vector3.UP, r * 0.3)]
		"cymbal_pad":
			var r := Units.to_m(p["size"], "in") * 0.5
			return [DrumCommon.strike("bow", "Bow", Vector3(0, 0.008, 0), Vector3.UP, r * 0.75)]
		"multi_pad":
			return [DrumCommon.strike("pads", "Pads", Vector3(0, SLAB + 0.006, 0.0), Vector3.UP, minf(Units.to_m(p["width"], "cm"), Units.to_m(p["depth"], "cm")) * 0.3)]
	return []


func collision_shapes(p: Dictionary) -> Array[Dictionary]:
	match id:
		"mesh_pad":
			return [DrumCommon.upright_cylinder(Vector3(0, MESH_PAD_DEPTH * 0.5, 0), Units.to_m(p["diameter"], "in") * 0.5 + 0.012, MESH_PAD_DEPTH * 0.5)]
		"cymbal_pad":
			return [DrumCommon.upright_cylinder(Vector3(0, 0.01, 0), Units.to_m(p["size"], "in") * 0.5, 0.02)]
		"kick_trigger_pad":
			var h := Units.to_m(p["height"], "cm")
			return [DrumCommon.upright_cylinder(Vector3(0, (h + 0.02) * 0.5, -0.08), Units.to_m(p["width"], "cm") * 0.5 + 0.03, (h + 0.02) * 0.5)]
		"multi_pad":
			return [DrumCommon.upright_cylinder(Vector3(0, SLAB * 0.5, 0), maxf(Units.to_m(p["width"], "cm"), Units.to_m(p["depth"], "cm")) * 0.55, SLAB * 0.5)]
		"drum_module":
			var h := Units.to_m(p["height"], "cm")
			return [DrumCommon.upright_cylinder(Vector3(0, h * 0.5 + 0.02, 0), Units.to_m(p["width"], "cm") * 0.5, h * 0.5)]
	return []


func parts_label(p: Dictionary, display: String) -> String:
	match id:
		"mesh_pad":
			return "Mesh pad %s" % Units.format_param(p["diameter"], "in", display)
		"cymbal_pad":
			return "Cymbal pad %s" % Units.format_param(p["size"], "in", display)
		"multi_pad":
			return "Multi-pad (%d pads)" % int(round(float(p["pads"])))
	return name
