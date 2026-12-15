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
	if Detail.high():
		match id:
			"cowbell":
				_high_cowbell(root, p, hw)
			"jam_block":
				_high_jam_block(root, p, hw)
			"tambourine":
				_high_tambourine(root, p, hw)
			"bar_chimes":
				_high_bar_chimes(root, p, hw)
			"triangle":
				_high_triangle(root, p, hw)
		return root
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


# --- High detail (spec §8.3 "Percussion") ------------------------------------------

## A painted steel bell, still four-sided, with a bare rolled lip at the mouth
## and a bracket riveted under it that the post's holder grips.
func _high_cowbell(root: Node3D, p: Dictionary, hw: Material) -> void:
	var c := _cowbell(p)
	var l: float = c["len"]
	var mouth: float = c["mouth"]
	var back: float = c["back"]
	var y: float = c["y"]
	var z0: float = c["z0"]
	var metal: StandardMaterial3D = Pbr.surface("painted", Color(0.05, 0.05, 0.05)).duplicate()
	metal.cull_mode = BaseMaterial3D.CULL_DISABLED  # the open mouth shows the inside
	var bell := Transform3D(Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.UP, PI * 0.25), Vector3(0, y, z0))
	var body := MeshKit.lathe_instance(PackedVector2Array([Vector2(mouth, l), Vector2(back, 0.0), Vector2(0.0, 0.0)]), metal, 4)
	body.transform = bell
	body.name = "Bell"
	root.add_child(Detail.tag(body, "cowbell_body"))
	# The mouth's edge is rolled back on itself: a square hoop of bare steel.
	var lip := MeshKit.lathe_instance(MeshKit.rounded_outline(mouth - 0.0022, mouth + 0.0012, l - 0.009, l, 0.0011), Pbr.hardware("brushed"), 4)
	lip.transform = bell
	lip.name = "Lip"
	root.add_child(Detail.tag(lip, "cowbell_lip"))
	# Underside: the bottom face slopes down toward the mouth.
	var slope := atan((mouth - back) / sqrt(2.0) / l)
	var face_y := func(z: float) -> float:
		return y - lerpf(back, mouth, clampf((z - z0) / l, 0.0, 1.0)) / sqrt(2.0)
	var mount := Node3D.new()
	mount.name = "BellMount"
	var plate_mid := 0.012
	var plate := MeshKit.box(Vector3(0.022, 0.003, 0.05), hw)
	plate.transform = Transform3D(Basis(Vector3.RIGHT, slope), Vector3(0, face_y.call(plate_mid) - 0.0015, plate_mid))
	mount.add_child(plate)
	for dz in [-0.017, 0.017]:
		var at := Vector3(0, face_y.call(plate_mid + dz) - 0.003, plate_mid + dz)
		mount.add_child(StandKit.rivet(at, Basis(Vector3.RIGHT, slope) * Vector3.DOWN, hw))
	var holder_top: float = face_y.call(0.0) - 0.003
	var holder := MeshKit.box(Vector3(0.016, 0.018, 0.016), hw)
	holder.position = Vector3(0, holder_top - 0.009, 0)
	mount.add_child(holder)
	mount.add_child(StandKit.key_bolt(Vector3(0.008, holder_top - 0.009, 0), Vector3.RIGHT, p.get("hardware", "chrome")))
	root.add_child(Detail.tag(mount, "cowbell_mount"))
	root.add_child(MeshKit.tube(Vector3(0, CLAMP_TOP - 0.005, 0), Vector3(0, holder_top - 0.016, 0.0), 0.006, hw, 8))


## A moulded block with rounded edges and its sound slot, on a boss.
func _high_jam_block(root: Node3D, p: Dictionary, hw: Material) -> void:
	var b := _block(p)
	var centre := Vector3(0, CLAMP_TOP + 0.01 + b.y * 0.5, b.z * 0.3)
	var shell := Pbr.plastic(DrumCommon.color_of(p), 0.35)
	var body := MeshKit.instance(MeshKit.rounded_box(b, minf(0.009, b.y * 0.2), 4), shell, MeshKit.at(centre))
	body.name = "Block"
	root.add_child(Detail.tag(body, "jam_block_body"))
	# The slot into the hollow chamber, on the end facing the player.
	var slot := MeshKit.instance(MeshKit.rounded_box(Vector3(b.x * 0.62, b.y * 0.16, 0.004), b.y * 0.07, 2),
		Pbr.plastic(Color(0.015, 0.015, 0.015), 0.9), MeshKit.at(centre + Vector3(0, b.y * 0.08, b.z * 0.5 - 0.0015)))
	slot.name = "Slot"
	root.add_child(Detail.tag(slot, "jam_block_slot"))
	var boss := MeshKit.lathe_instance(PackedVector2Array([Vector2(0.0, CLAMP_TOP + 0.0102), Vector2(0.016, CLAMP_TOP + 0.0102),
		Vector2(0.016, CLAMP_TOP + 0.008), Vector2(0.0095, CLAMP_TOP + 0.005), Vector2(0.0095, CLAMP_TOP - 0.002),
		Vector2(0.0, CLAMP_TOP - 0.002)]), hw, 24)
	root.add_child(Detail.tag(boss, "block_mount"))
	root.add_child(StandKit.key_bolt(Vector3(0.0095, CLAMP_TOP + 0.002, 0), Vector3.RIGHT, p.get("hardware", "chrome")))


## Jingle pairs on pins in windows through the frame (one pair per inch of
## diameter), between a top and a bottom rail.
func _high_tambourine(root: Node3D, p: Dictionary, hw: Material) -> void:
	var d_in := float(p["diameter"])
	var r := Units.to_m(d_in, "in") * 0.5
	var centre := Vector3(0, CLAMP_TOP + 0.022, r + 0.015)
	var frame := Node3D.new()
	frame.name = "Frame"
	frame.position = centre
	root.add_child(frame)
	var black := Materials.plastic(Color(0.08, 0.08, 0.09), 0.5)
	var ri := r - 0.008
	for rail in [[0.008, 0.022], [-0.022, -0.008]]:
		frame.add_child(MeshKit.lathe_instance(MeshKit.rounded_outline(ri, r, rail[0], rail[1], 0.002), black, 40))
	var slots := clampi(roundi(d_in), 6, 10)
	var half := 0.0225 / r  # each window is 45 mm wide
	for i in slots:
		var a0 := TAU * (i + 0.5) / slots + half
		var a1 := TAU * (i + 1.5) / slots - half
		frame.add_child(MeshKit.instance(MeshKit.arc_block(ri, r, -0.0085, 0.0085, a0, a1, 6), black))
	var jingle := MeshKit.shared("jingle", func() -> Mesh:
		# A dished disc with a centre hole, domed up.
		return MeshKit.lathe(PackedVector2Array([Vector2(0.0025, 0.0018), Vector2(0.008, 0.0016), Vector2(0.014, 0.0008),
			Vector2(0.018, 0.0), Vector2(0.018, -0.0006), Vector2(0.014, 0.0002), Vector2(0.008, 0.001),
			Vector2(0.0025, 0.0012), Vector2(0.0025, 0.0018)]), 32))
	var pin := MeshKit.shared("jingle_pin", func() -> Mesh: return MeshKit.rod_mesh(0.018, 0.0009, 6))
	for i in slots:
		var a := TAU * (i + 0.5) / slots
		var at := Vector3(sin(a), 0, cos(a)) * (r - 0.004)
		frame.add_child(Detail.tiny(Detail.tag(MeshKit.instance(pin, hw, MeshKit.at(at)), "jingle_pin")))
		# A pair, cupped toward each other.
		frame.add_child(Detail.tag(MeshKit.instance(jingle, hw, MeshKit.at(at + Vector3(0, 0.0012, 0))), "jingle"))
		frame.add_child(Detail.tag(MeshKit.instance(jingle, hw, Transform3D(Basis(Vector3.RIGHT, PI), at - Vector3(0, 0.0012, 0))), "jingle"))
	# A bracket from the clamp grips the bottom rail.
	var bracket := MeshKit.instance(MeshKit.rounded_box(Vector3(0.026, 0.012, 0.03), 0.002), hw, MeshKit.at(Vector3(0, CLAMP_TOP + 0.006, 0.006)))
	root.add_child(Detail.tag(bracket, "tambourine_mount"))


## Aluminium bars hanging on strings from screw eyes under a wooden beam that
## stands on a rod above the clamp.
func _high_bar_chimes(root: Node3D, p: Dictionary, hw: Material) -> void:
	var l := Units.to_m(p["length"], "cm")
	var n := clampi(int(round(float(p["bars"]))), 2, 40)
	var y := _chime_y()
	var wood := Pbr.surface("wood", Color(0.5, 0.33, 0.2))
	var beam := MeshKit.instance(MeshKit.rounded_box(Vector3(l, 0.025, 0.03), 0.004), wood, MeshKit.at(Vector3(0, y, 0)))
	beam.name = "Beam"
	root.add_child(beam)
	root.add_child(Detail.tag(MeshKit.tube(Vector3(0, CLAMP_TOP - 0.004, 0), Vector3(0, y - 0.012, 0), 0.006, hw, 10), "chime_mount"))
	var alu := Pbr.surface("aluminium")
	var eye := MeshKit.shared("screw_eye", func() -> Mesh:
		var t := TorusMesh.new()
		t.inner_radius = 0.0016
		t.outer_radius = 0.0032
		t.rings = 12
		t.ring_segments = 6
		return t)
	var string := MeshKit.shared("chime_string", func() -> Mesh: return MeshKit.rod_mesh(0.005, 0.0004, 4))
	var line := Pbr.plastic(Color(0.85, 0.85, 0.8), 0.6)
	var s := -1.0 if p.get("order", "left") == "left" else 1.0
	var top := y - 0.0125
	for i in n:
		var u := float(i) / (n - 1)
		var x := s * (-l * 0.5 + 0.02 + u * (l - 0.04))
		var bar_len := lerpf(0.24, 0.05, u)
		# The eye's ring hangs in the plane across the beam.
		root.add_child(Detail.tiny(Detail.tag(MeshKit.instance(eye, hw, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(x, top - 0.0026, 0))), "screw_eye")))
		root.add_child(Detail.tiny(Detail.tag(MeshKit.instance(string, line, MeshKit.at(Vector3(x, top - 0.0075, 0))), "chime_string")))
		var bar := MeshKit.tube(Vector3(x, top - 0.01, 0), Vector3(x, top - bar_len, 0), 0.0045, alu, 8)
		root.add_child(Detail.tag(bar, "chime_bar"))


## One steel rod bent round two corners, hung by a cord loop from a clip.
func _high_triangle(root: Node3D, p: Dictionary, hw: Material) -> void:
	var t := _triangle(p)
	var top: Vector3 = t["top"]
	var left: Vector3 = t["left"]
	var right: Vector3 = t["right"]
	var z: float = t["z"]
	root.add_child(MeshKit.tube(Vector3(0, CLAMP_TOP - 0.01, 0), Vector3(0, CLAMP_TOP - 0.01, z), 0.004, hw, 8))
	var clip_bottom := CLAMP_TOP - 0.032
	var clip := MeshKit.instance(MeshKit.rounded_box(Vector3(0.01, 0.022, 0.012), 0.002), hw, MeshKit.at(Vector3(0, CLAMP_TOP - 0.021, z)))
	root.add_child(Detail.tag(clip, "triangle_clip"))
	# The rod: from the open end near the left corner, over the top, round the
	# right corner and back along the base, its corners bent to `bend`.
	var bend := 0.004
	var corners := [left.lerp(top, 0.08), top, right, left + (right - left).normalized() * 0.012]
	var pts := PackedVector3Array([corners[0]])
	for k in [1, 2]:
		var c: Vector3 = corners[k]
		var din: Vector3 = (c - (corners[k - 1] as Vector3)).normalized()
		var dout: Vector3 = ((corners[k + 1] as Vector3) - c).normalized()
		var cut := bend / tan((PI - din.angle_to(dout)) * 0.5)
		var a := c - din * cut
		var b := c + dout * cut
		for q in 9:
			var f := q / 8.0
			pts.append(a.lerp(c, f).lerp(c.lerp(b, f), f))
	pts.append(corners[3])
	var rod := Node3D.new()
	rod.name = "Rod"
	var steel := Materials.hardware("brushed")
	rod.add_child(MeshKit.instance(MeshKit.tube_path(pts, 0.004, 10), steel))
	for end in [pts[0], pts[pts.size() - 1]]:
		var cap := MeshKit.sphere(0.004, steel, 10)
		cap.position = end
		rod.add_child(cap)
	root.add_child(Detail.tag(rod, "triangle_rod"))
	# The cord: down in front of the rod's top, under it, and back up behind.
	# The bent apex runs 0.75 × bend below the corner point (a 120° turn).
	var c := top - Vector3(0, 0.75 * bend, 0)
	var loop := PackedVector3Array([Vector3(0, clip_bottom, z + 0.001), Vector3(0, c.y + 0.006, z + 0.0048),
		Vector3(0, c.y, z + 0.0052), Vector3(0, c.y - 0.0052, z), Vector3(0, c.y, z - 0.0052),
		Vector3(0, c.y + 0.006, z - 0.0048), Vector3(0, clip_bottom, z - 0.001)])
	root.add_child(MeshKit.instance(MeshKit.tube_path(MeshKit.spline(loop, 4), 0.0008, 6), Materials.plastic(Color(0.9, 0.9, 0.9), 0.8)))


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
