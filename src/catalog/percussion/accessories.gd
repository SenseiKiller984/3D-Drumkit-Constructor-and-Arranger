class_name PercussionAccessory
extends PartType
## Small percussion on a percussion post, one class with a per-type config:
## cowbell, jam block, tambourine, bar chimes and triangle. Origin at the top
## of the post, where the piece's clamp grips it; the piece reaches toward +Z
## (the drummer).

const CONFIGS := {
	"cowbell": {"name": "Cowbell", "description": "Metal bell on a post clamp, played on its top edge."},
	"jam_block": {"name": "Jam block", "description": "Plastic block on a post clamp, played with sticks."},
	"tambourine": {"name": "Tambourine", "description": "Headless ring with jingles, held level on a post."},
	"bar_chimes": {"name": "Bar chimes", "description": "Row of hanging metal bars on a beam, swept by hand."},
	"triangle": {"name": "Triangle", "description": "Steel triangle hanging from a clip on a post."},
}
const CLAMP_TOP := 0.012


func _init(type_id: String = "cowbell") -> void:
	var c: Dictionary = CONFIGS[type_id]
	id = type_id
	name = c["name"]
	category = "percussion"
	subcategory = "Mounted percussion"
	description = c["description"]
	mounts_on = PackedStringArray([Socket.PERCUSSION_POST])
	default_holder = "percussion_stand"
	match id:
		"cowbell":
			params = [ParamDef.number("length", "Length", "in", 4, 10, 6.5)]
		"jam_block":
			params = [
				ParamDef.number("length", "Length", "cm", 13, 20, 16),
				ParamDef.color("color", "Colour", "#b3261e").in_group("Finish"),
			]
		"tambourine":
			params = [ParamDef.number("diameter", "Diameter", "in", 6, 10, 8)]
		"bar_chimes":
			params = [
				ParamDef.number("bars", "Bars", "count", 20, 40, 25),
				ParamDef.number("length", "Length", "cm", 40, 90, 60),
				ParamDef.choice("order", "Longest bar on the", [["left", "Left"], ["right", "Right"]], "left").mirrored("swap_enum"),
			]
		"triangle":
			params = [ParamDef.number("size", "Size", "in", 4, 10, 6)]
	params.append(HardwareCommon.finish_param())


func _clamp(root: Node3D, hw: Material) -> void:
	var c := MeshKit.box(Vector3(0.035, 0.035, 0.035), hw)
	c.position = Vector3(0, CLAMP_TOP - 0.0175, 0)
	root.add_child(c)
	root.add_child(StandKit.wing_bolt("chrome", Vector3(0.0175, CLAMP_TOP - 0.0175, 0), Vector3(1, 0, 0)))


# --- sizes ------------------------------------------------------------------

func _cowbell(p: Dictionary) -> Dictionary:
	var l := Units.to_m(p["length"], "in")
	return {"len": l, "mouth": l * 0.32, "back": l * 0.2, "y": CLAMP_TOP + l * 0.2 + 0.01, "z0": -0.02}


func _block(p: Dictionary) -> Vector3:
	var l := Units.to_m(p["length"], "cm")
	return Vector3(l * 0.42, l * 0.32, l)


func _chime_y() -> float:
	return CLAMP_TOP + 0.03


func build(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = id.capitalize().replace(" ", "")
	var hw := Materials.hardware(p.get("hardware", "chrome"))
	_clamp(root, hw)
	match id:
		"cowbell":
			var c := _cowbell(p)
			var metal: StandardMaterial3D = (Pbr.surface("painted", Color(0.05, 0.05, 0.05)) if Detail.high() else Materials.hardware("black")).duplicate()
			metal.cull_mode = BaseMaterial3D.CULL_DISABLED  # the open mouth shows the inside
			var body := MeshKit.lathe_instance(PackedVector2Array([Vector2(c["mouth"], c["len"]), Vector2(c["back"], 0.0), Vector2(0.0, 0.0)]), metal, 4)
			body.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.UP, PI * 0.25), Vector3(0, c["y"], c["z0"]))
			root.add_child(body)
			root.add_child(MeshKit.tube(Vector3(0, CLAMP_TOP - 0.005, 0), Vector3(0, c["y"] - c["back"] * 0.6, 0.0), 0.006, hw, 8))
		"jam_block":
			var b := _block(p)
			var block := MeshKit.box(b, Materials.plastic(DrumCommon.color_of(p), 0.45))
			block.position = Vector3(0, CLAMP_TOP + 0.01 + b.y * 0.5, b.z * 0.3)
			root.add_child(block)
			root.add_child(MeshKit.tube(Vector3(0, CLAMP_TOP - 0.005, 0), Vector3(0, CLAMP_TOP + 0.012, 0), 0.006, hw, 8))
		"tambourine":
			var r := Units.to_m(p["diameter"], "in") * 0.5
			var ring := MeshKit.lathe_instance(PackedVector2Array([Vector2(r, 0.022), Vector2(r, -0.022), Vector2(r - 0.008, -0.022), Vector2(r - 0.008, 0.022), Vector2(r, 0.022)]), Materials.plastic(Color(0.08, 0.08, 0.09), 0.5), 40)
			ring.position = Vector3(0, CLAMP_TOP + 0.022, r + 0.015)
			root.add_child(ring)
			for i in 6:
				var a := TAU * (i + 0.5) / 6.0
				var dir := Vector3(sin(a), 0, cos(a))
				for dy in [-0.004, 0.004]:
					var jingle := MeshKit.cylinder(0.02, 0.002, hw, 16)
					jingle.transform = Transform3D(Basis(Vector3(dir.z, 0, -dir.x), PI * 0.5), Vector3(0, CLAMP_TOP + 0.022 + dy, r + 0.015) + dir * (r - 0.004))
					root.add_child(jingle)
		"bar_chimes":
			var l := Units.to_m(p["length"], "cm")
			var n := clampi(int(round(float(p["bars"]))), 2, 40)
			var y := _chime_y()
			var beam := MeshKit.box(Vector3(l, 0.025, 0.03), Materials.drum("wood_natural", Color(0.5, 0.33, 0.2)))
			beam.position = Vector3(0, y, 0)
			root.add_child(beam)
			var s := -1.0 if p.get("order", "left") == "left" else 1.0
			for i in n:
				var u := float(i) / (n - 1)
				var x := s * (-l * 0.5 + 0.02 + u * (l - 0.04))
				var bar_len := lerpf(0.24, 0.05, u)
				root.add_child(MeshKit.tube(Vector3(x, y - 0.0125, 0), Vector3(x, y - 0.0125 - bar_len, 0), 0.0045, hw, 6))
		"triangle":
			var t := _triangle(p)
			root.add_child(MeshKit.tube(Vector3(0, CLAMP_TOP - 0.01, 0), Vector3(0, CLAMP_TOP - 0.01, t["z"]), 0.004, hw, 6))
			root.add_child(MeshKit.tube(Vector3(0, CLAMP_TOP - 0.01, t["z"]), t["top"] + Vector3(0, 0.004, 0), 0.0012, Materials.plastic(Color(0.9, 0.9, 0.9), 0.8), 4))
			var steel := Materials.hardware("brushed")
			var gap: Vector3 = t["left"].lerp(t["top"], 0.08)
			root.add_child(MeshKit.tube(t["top"], gap, 0.004, steel, 8))
			root.add_child(MeshKit.tube(t["top"], t["right"], 0.004, steel, 8))
			root.add_child(MeshKit.tube(t["right"], t["left"] + (t["right"] - t["left"]).normalized() * 0.012, 0.004, steel, 8))
	return root


func _triangle(p: Dictionary) -> Dictionary:
	var s := Units.to_m(p["size"], "in")
	var z := 0.09
	var top := Vector3(0, CLAMP_TOP - 0.05, z)
	var h := s * 0.866
	return {"z": z, "top": top, "left": top + Vector3(-s * 0.5, -h, 0), "right": top + Vector3(s * 0.5, -h, 0)}


func strike_points(p: Dictionary) -> Array[Dictionary]:
	match id:
		"cowbell":
			var c := _cowbell(p)
			var top_y: float = c["y"] + c["mouth"] / sqrt(2.0)
			return [DrumCommon.strike("edge", "Mouth edge", Vector3(0, top_y, c["z0"] + c["len"] - 0.01), Vector3.UP, 0.0)]
		"jam_block":
			var b := _block(p)
			return [DrumCommon.strike("top", "Top", Vector3(0, CLAMP_TOP + 0.01 + b.y, b.z * 0.45), Vector3.UP, 0.0)]
		"tambourine":
			var r := Units.to_m(p["diameter"], "in") * 0.5
			return [DrumCommon.strike("rim", "Rim", Vector3(0, CLAMP_TOP + 0.044, r + 0.015), Vector3.UP, r)]
		"bar_chimes":
			return [DrumCommon.strike("bars", "Bars", Vector3(0, _chime_y() - 0.08, 0), Vector3(0, 0, 1), Units.to_m(p["length"], "cm") * 0.5)]
		"triangle":
			var t := _triangle(p)
			return [DrumCommon.strike("base", "Base bar", (t["left"] + t["right"]) * 0.5, Vector3(0, 0, 1), 0.0)]
	return []


func collision_shapes(p: Dictionary) -> Array[Dictionary]:
	match id:
		"cowbell":
			var c := _cowbell(p)
			return [{"type": "capsule", "a": Vector3(0, c["y"], c["z0"]), "b": Vector3(0, c["y"], c["z0"] + c["len"]), "radius": c["mouth"] * 0.7}]
		"jam_block":
			var b := _block(p)
			return [{"type": "capsule", "a": Vector3(0, CLAMP_TOP + 0.01 + b.y * 0.5, 0), "b": Vector3(0, CLAMP_TOP + 0.01 + b.y * 0.5, b.z * 0.8), "radius": b.x * 0.55}]
		"tambourine":
			var r := Units.to_m(p["diameter"], "in") * 0.5
			return [DrumCommon.upright_cylinder(Vector3(0, CLAMP_TOP + 0.022, r + 0.015), r + 0.005, 0.025)]
		"bar_chimes":
			var l := Units.to_m(p["length"], "cm")
			return [{"type": "capsule", "a": Vector3(-l * 0.5, _chime_y() - 0.08, 0), "b": Vector3(l * 0.5, _chime_y() - 0.08, 0), "radius": 0.09}]
		"triangle":
			var t := _triangle(p)
			return [{"type": "capsule", "a": t["top"], "b": (t["left"] + t["right"]) * 0.5, "radius": Units.to_m(p["size"], "in") * 0.35}]
	return []


func parts_label(p: Dictionary, display: String) -> String:
	match id:
		"cowbell":
			return "Cowbell %s" % Units.format_param(p["length"], "in", display)
		"jam_block":
			return "Jam block %s" % Units.format_param(p["length"], "cm", display)
		"tambourine":
			return "Tambourine %s" % Units.format_param(p["diameter"], "in", display)
		"bar_chimes":
			return "Bar chimes (%d bars)" % int(round(float(p["bars"])))
		"triangle":
			return "Triangle %s" % Units.format_param(p["size"], "in", display)
	return name
