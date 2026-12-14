class_name HandDrum
extends PartType
## Hand drums used in kit setups, one class with a per-type config: bongos,
## conga, djembe, cajon, frame drum and darbuka. Floor drums have their origin
## on the floor; the frame drum hangs by a side bracket like a tom; the darbuka
## sits in a snare basket by its bowl.

const CONFIGS := {
	"bongos": {"name": "Bongos", "description": "Pair of small hand drums on a stand.", "mounts": ["floor"], "holder": ""},
	"conga": {"name": "Conga", "description": "Tall barrel hand drum: quinto, conga or tumba by size.", "mounts": ["floor"], "holder": ""},
	"djembe": {"name": "Djembe", "description": "Goblet-shaped rope-tuned hand drum.", "mounts": ["floor"], "holder": ""},
	"cajon": {"name": "Cajon", "description": "Wooden box drum played on its front face.", "mounts": ["floor"], "holder": ""},
	"frame_drum": {"name": "Frame drum", "description": "Shallow single-headed frame drum on a tom post.", "mounts": [Socket.TOM_POST], "holder": "tom_stand"},
	"darbuka": {"name": "Darbuka", "description": "Goblet drum held in a snare stand basket.", "mounts": [Socket.SNARE_BASKET], "holder": "snare_stand"},
}
const SIDES := [["left", "Left"], ["right", "Right"]]
const BONGO_DEPTH := 0.15


func _init(type_id: String = "bongos") -> void:
	var c: Dictionary = CONFIGS[type_id]
	id = type_id
	name = c["name"]
	category = "drums"
	subcategory = "Hand & Latin drums"
	description = c["description"]
	mounts_on = PackedStringArray(c["mounts"])
	default_holder = c["holder"]
	match id:
		"bongos":
			params = [
				ParamDef.number("small", "Small drum", "in", 6, 7.5, 7).in_group("Size"),
				ParamDef.number("large", "Large drum", "in", 8, 9.5, 8.5).in_group("Size"),
				ParamDef.number("height", "Head height", "cm", 60, 100, 78),
				ParamDef.choice("small_side", "Small drum on the", SIDES, "left").mirrored("swap_enum"),
			]
			params.append_array(DrumCommon.single_head_params("wood_natural", "coated"))
		"conga":
			params = [
				ParamDef.number("diameter", "Head diameter", "in", 9, 14, 11.75).in_group("Size"),
				ParamDef.number("length", "Length", "cm", 70, 80, 75).in_group("Size"),
				ParamDef.choice("stand", "Stand", [["none", "None (on the floor)"], ["basket", "Basket stand"]], "none"),
				ParamDef.number("stand_height", "Stand height", "cm", 10, 25, 15),
			]
			params.append_array(DrumCommon.single_head_params("wood_natural", "coated"))
		"djembe":
			params = [
				ParamDef.number("diameter", "Head diameter", "in", 8, 16, 12).in_group("Size"),
				ParamDef.number("height", "Height", "cm", 50, 65, 60).in_group("Size"),
			]
			params.append_array(DrumCommon.single_head_params("wood_dark", "coated"))
		"cajon":
			params = [
				ParamDef.number("width", "Width", "cm", 28, 32, 30).in_group("Size"),
				ParamDef.number("depth", "Depth", "cm", 28, 32, 30).in_group("Size"),
				ParamDef.number("height", "Height", "cm", 45, 50, 48).in_group("Size"),
				ParamDef.choice("finish", "Finish", Materials.DRUM_FINISHES, "wood_natural").in_group("Finish"),
				ParamDef.color("color", "Colour", "#8c5a2b").in_group("Finish"),
			]
		"frame_drum":
			params = [
				ParamDef.number("diameter", "Diameter", "in", 8, 22, 16).in_group("Size"),
				ParamDef.number("depth", "Depth", "in", 2, 4, 2.5).in_group("Size"),
			]
			params.append_array(DrumCommon.single_head_params("wood_natural", "coated"))
		"darbuka":
			params = [
				ParamDef.number("diameter", "Head diameter", "in", 8, 10, 8.75).in_group("Size"),
				ParamDef.number("height", "Height", "cm", 40, 45, 43).in_group("Size"),
				ParamDef.choice("hardware", "Body", Materials.HARDWARE_FINISHES, "brushed").in_group("Finish"),
				ParamDef.choice("top_head", "Head", DrumCommon.HEAD_OPTIONS, "clear").in_group("Heads"),
			]


func _r(p: Dictionary, key := "diameter") -> float:
	return Units.to_m(p[key], "in") * 0.5


# --- mounting ---------------------------------------------------------------

func mount_offset(p: Dictionary) -> Transform3D:
	match id:
		"frame_drum":
			return Transform3D(Basis(), -DrumCommon.side_rod_end(_r(p), Units.to_m(p["depth"], "in")))
		"darbuka":
			return Transform3D(Basis(), Vector3(0, -Units.to_m(p["height"], "cm") * 0.78, 0))
	return Transform3D.IDENTITY


# --- geometry ---------------------------------------------------------------

func build(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = id.capitalize().replace(" ", "")
	var hw := Materials.hardware(p.get("hardware", "chrome"))
	match id:
		"bongos":
			_bongos(root, p, hw)
		"conga":
			_conga(root, p, hw)
		"djembe":
			_djembe(root, p)
		"cajon":
			_cajon(root, p)
		"frame_drum":
			var h := Units.to_m(p["depth"], "in")
			var opts := DrumCommon.single_opts(p)
			opts["lugs"] = false
			opts["hoops"] = "wood"
			root.add_child(DrumShell.build(p["diameter"], p["depth"], opts))
			DrumCommon.add_side_mount(root, _r(p), DrumCommon.side_rod_end(_r(p), h), hw)
		"darbuka":
			_darbuka(root, p, hw)
	return root


## Head disc and a rim ring at height y for a hand drum of radius r.
func _head(root: Node3D, r: float, y: float, kind: String, rim: Material) -> void:
	root.add_child(MeshKit.lathe_instance(PackedVector2Array([Vector2(0, y + 0.0012), Vector2(r, y + 0.0012)]), Materials.head(kind), 40))
	var ring := MeshKit.ring(r, 0.006, rim, 40)
	ring.position = Vector3(0, y - 0.004, 0)
	root.add_child(ring)


func _wood(p: Dictionary) -> Material:
	return Materials.drum(p.get("finish", "wood_natural"), DrumCommon.color_of(p))


func _pair(p: Dictionary) -> Array:
	var s := -1.0 if p.get("small_side", "left") == "left" else 1.0
	var rs := _r(p, "small")
	var rl := _r(p, "large")
	return [[s * (rs + 0.02), rs], [-s * (rl + 0.02), rl]]


func _bongos(root: Node3D, p: Dictionary, hw: Material) -> void:
	var top := Units.to_m(p["height"], "cm")
	var wood := _wood(p)
	for d in _pair(p):
		var r: float = d[1]
		var shell := MeshKit.lathe_instance(PackedVector2Array([Vector2(r, 0), Vector2(r * 0.95, -BONGO_DEPTH * 0.4), Vector2(r * 0.78, -BONGO_DEPTH), Vector2(r * 0.7, -BONGO_DEPTH), Vector2(r * 0.88, -BONGO_DEPTH * 0.4), Vector2(r * 0.92, 0)]), wood, 36, "length")
		shell.position = Vector3(d[0], top, 0)
		root.add_child(shell)
		var head := Node3D.new()
		head.position = Vector3(d[0], 0, 0)
		_head(head, r, top, p.get("top_head", "coated"), hw)
		root.add_child(head)
		for i in 4:
			var a := TAU * (i + 0.5) / 4.0
			var dir := Vector3(sin(a), 0, cos(a))
			root.add_child(MeshKit.tube(Vector3(d[0], top - 0.005, 0) + dir * (r + 0.006), Vector3(d[0], top - BONGO_DEPTH * 0.55, 0) + dir * (r * 0.92 + 0.008), 0.003, hw, 6))
	var block := MeshKit.box(Vector3(0.05, 0.06, 0.06), wood)
	block.position = Vector3(0, top - 0.05, 0)
	root.add_child(block)
	var bar := _pair(p)
	root.add_child(MeshKit.tube(Vector3(bar[0][0], top - BONGO_DEPTH - 0.02, 0), Vector3(bar[1][0], top - BONGO_DEPTH - 0.02, 0), 0.008, hw, 8))
	for d in bar:
		root.add_child(MeshKit.tube(Vector3(d[0], top - BONGO_DEPTH - 0.02, 0), Vector3(d[0], top - BONGO_DEPTH + 0.01, 0), 0.007, hw, 8))
	DrumCommon.add_stand(root, top - BONGO_DEPTH - 0.02, p.get("hardware", "chrome"), 50.0)


func _conga_lift(p: Dictionary) -> float:
	return Units.to_m(p["stand_height"], "cm") if p.get("stand", "none") == "basket" else 0.0


func _conga(root: Node3D, p: Dictionary, hw: Material) -> void:
	var r := _r(p)
	var length := Units.to_m(p["length"], "cm")
	var lift := _conga_lift(p)
	var prof := PackedVector2Array()
	for i in 13:
		var u := float(i) / 12.0  # 0 = top
		var bulge := 1.0 + 0.2 * sin(PI * clampf((1.0 - u) * 1.15, 0.0, 1.0))
		prof.append(Vector2(r * (bulge if u > 0.0 else 1.0) * (1.0 - 0.18 * u * u), length * (1.0 - u)))
	var body := MeshKit.lathe_instance(prof, _wood(p), 40, "length")
	body.position = Vector3(0, lift, 0)
	root.add_child(body)
	_head(root, r, length + lift, p.get("top_head", "coated"), hw)
	for i in 6:
		var a := TAU * (i + 0.5) / 6.0
		var dir := Vector3(sin(a), 0, cos(a))
		root.add_child(MeshKit.tube(dir * (r + 0.01) + Vector3(0, length + lift - 0.006, 0), dir * (r * 1.12 + 0.01) + Vector3(0, length * 0.72 + lift, 0), 0.003, hw, 6))
	if lift > 0.0:
		var ring := MeshKit.ring(r * 0.95, 0.007, hw, 36)
		ring.position = Vector3(0, lift + 0.05, 0)
		root.add_child(ring)
		for i in 3:
			var a := TAU * i / 3.0 + PI
			var dir := Vector3(sin(a), 0, cos(a))
			root.add_child(MeshKit.tube(dir * r * 0.95 + Vector3(0, lift + 0.05, 0), dir * (r + 0.08) + Vector3(0, 0.01, 0), 0.007, hw, 8))


func _djembe(root: Node3D, p: Dictionary) -> void:
	var r := _r(p)
	var h := Units.to_m(p["height"], "cm")
	var prof := PackedVector2Array([Vector2(r, h), Vector2(r * 1.05, h * 0.86), Vector2(r * 0.9, h * 0.66), Vector2(r * 0.42, h * 0.45), Vector2(r * 0.38, h * 0.3), Vector2(r * 0.5, h * 0.08), Vector2(r * 0.6, 0.0), Vector2(r * 0.5, 0.0)])
	root.add_child(MeshKit.lathe_instance(prof, _wood(p), 40, "length"))
	var rope := Materials.plastic(Color(0.85, 0.8, 0.65), 0.9)
	_head(root, r, h, p.get("top_head", "coated"), rope)
	var low := MeshKit.ring(r * 0.62, 0.006, rope, 32)
	low.position = Vector3(0, h * 0.55, 0)
	root.add_child(low)
	for i in 16:
		var a := TAU * i / 16.0
		var dir := Vector3(sin(a), 0, cos(a))
		root.add_child(MeshKit.tube(dir * (r + 0.004) + Vector3(0, h - 0.008, 0), dir * (r * 0.62) + Vector3(0, h * 0.55, 0), 0.0025, rope, 4))


func _cajon(root: Node3D, p: Dictionary) -> void:
	var w := Units.to_m(p["width"], "cm")
	var d := Units.to_m(p["depth"], "cm")
	var h := Units.to_m(p["height"], "cm")
	var box := MeshKit.box(Vector3(w, h, d), _wood(p))
	box.position = Vector3(0, h * 0.5, 0)
	root.add_child(box)
	var tapa := MeshKit.box(Vector3(w - 0.01, h - 0.01, 0.004), Materials.drum("wood_dark", DrumCommon.color_of(p)))
	tapa.position = Vector3(0, h * 0.5, -d * 0.5 - 0.002)
	root.add_child(tapa)
	var hole := MeshKit.cylinder(0.05, 0.004, Materials.plastic(Color(0.02, 0.02, 0.02), 1.0), 24)
	hole.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, h * 0.62, d * 0.5 + 0.002))
	root.add_child(hole)


func _darbuka(root: Node3D, p: Dictionary, hw: Material) -> void:
	var r := _r(p)
	var h := Units.to_m(p["height"], "cm")
	var prof := PackedVector2Array([Vector2(r, h), Vector2(r * 1.1, h * 0.9), Vector2(r * 1.08, h * 0.78), Vector2(r * 0.8, h * 0.62), Vector2(r * 0.4, h * 0.45), Vector2(r * 0.42, h * 0.2), Vector2(r * 0.62, 0.0), Vector2(r * 0.5, 0.0)])
	root.add_child(MeshKit.lathe_instance(prof, hw, 40, "length"))
	_head(root, r, h, p.get("top_head", "clear"), hw)


# --- playing and space ---------------------------------------------------------

func strike_points(p: Dictionary) -> Array[Dictionary]:
	match id:
		"bongos":
			var d := _pair(p)
			var top := Units.to_m(p["height"], "cm")
			return [
				DrumCommon.strike("small", "Small bongo", Vector3(d[0][0], top, 0), Vector3.UP, d[0][1] * 0.3),
				DrumCommon.strike("large", "Large bongo", Vector3(d[1][0], top, 0), Vector3.UP, d[1][1] * 0.3),
			]
		"conga":
			return [DrumCommon.strike("head", "Head", Vector3(0, Units.to_m(p["length"], "cm") + _conga_lift(p), 0), Vector3.UP, _r(p) * 0.35)]
		"djembe", "darbuka":
			return [DrumCommon.strike("head", "Head", Vector3(0, Units.to_m(p["height"], "cm"), 0), Vector3.UP, _r(p) * 0.35)]
		"cajon":
			var h := Units.to_m(p["height"], "cm")
			return [DrumCommon.strike("tapa", "Front face", Vector3(0, h - 0.07, -Units.to_m(p["depth"], "cm") * 0.5), Vector3(0, 0, -1), 0.06)]
		"frame_drum":
			return [DrumCommon.batter_strike(Vector3(0, Units.to_m(p["depth"], "in") * 0.5, 0), _r(p))]
	return []


func collision_shapes(p: Dictionary) -> Array[Dictionary]:
	match id:
		"bongos":
			var top := Units.to_m(p["height"], "cm")
			var out: Array[Dictionary] = []
			for d in _pair(p):
				out.append(DrumCommon.upright_cylinder(Vector3(d[0], top - BONGO_DEPTH * 0.5, 0), d[1] + 0.01, BONGO_DEPTH * 0.5))
			return out
		"conga":
			var top := Units.to_m(p["length"], "cm") + _conga_lift(p)
			return [DrumCommon.upright_cylinder(Vector3(0, top * 0.5, 0), _r(p) * 1.2, top * 0.5)]
		"djembe", "darbuka":
			var h := Units.to_m(p["height"], "cm")
			return [DrumCommon.upright_cylinder(Vector3(0, h * 0.5, 0), _r(p) * 1.1, h * 0.5)]
		"cajon":
			var h := Units.to_m(p["height"], "cm")
			return [DrumCommon.upright_cylinder(Vector3(0, h * 0.5, 0), maxf(Units.to_m(p["width"], "cm"), Units.to_m(p["depth"], "cm")) * 0.6, h * 0.5)]
		"frame_drum":
			return [DrumCommon.upright_cylinder(Vector3.ZERO, _r(p) + 0.01, Units.to_m(p["depth"], "in") * 0.5)]
	return []


func parts_label(p: Dictionary, display: String) -> String:
	match id:
		"bongos":
			return "Bongos %s + %s" % [Units.format_param(p["small"], "in", display), Units.format_param(p["large"], "in", display)]
		"conga":
			var d := float(p["diameter"])
			var kind := "Quinto" if d < 11.0 else ("Conga" if d <= 12.0 else "Tumba")
			return "%s %s" % [kind, Units.format_param(d, "in", display)]
		"cajon":
			return "Cajon %s high" % Units.format_param(p["height"], "cm", display)
	return "%s %s" % [name, Units.format_param(p["diameter"], "in", display)]
