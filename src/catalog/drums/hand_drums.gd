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
	if Detail.high() and id != "frame_drum":
		match id:
			"bongos":
				_high_bongos(root, p, hw)
			"conga":
				_high_conga(root, p, hw)
			"djembe":
				_high_djembe(root, p)
			"cajon":
				_high_cajon(root, p)
			"darbuka":
				_high_darbuka(root, p, hw)
		return root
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


# --- High detail (spec §8.3: smooth bodies, real tuning hardware) --------------------

## A smooth body lathed from `profile`, tagged as the drum's shell.
func _body(profile: PackedVector2Array, mat: Material, at := Vector3.ZERO) -> MeshInstance3D:
	var b := MeshKit.lathe_instance(profile, mat, 48, "length")
	b.position = at
	b.name = "Body"
	return Detail.tag(b, "hand_shell") as MeshInstance3D


## A head of radius r at height y on `parent`: the film turning down over the
## edge and, when `hw` is given, a rounded crown hoop over it.
func _high_head(parent: Node3D, r: float, y: float, kind: String, hw: Material) -> void:
	var mat := Materials.head(kind)
	parent.add_child(MeshKit.lathe_instance(PackedVector2Array([Vector2(0, y + 0.0012), Vector2(r - 0.003, y + 0.0012)]), mat, 48))
	parent.add_child(MeshKit.lathe_instance(PackedVector2Array([Vector2(r - 0.003, y + 0.0012), Vector2(r - 0.0012, y + 0.0005),
		Vector2(r + 0.0001, y - 0.0015), Vector2(r + 0.0004, y - 0.008)]), mat, 48))
	if hw != null:
		var crown := MeshKit.lathe_instance(MeshKit.rounded_outline(r - 0.0022, r + 0.0075, y - 0.016, y + 0.0045, 0.002), hw, 48)
		crown.name = "Crown"
		parent.add_child(crown)


## `count` tuning lugs round a head of radius r at height y: a hook over the
## crown, a threaded rod down to a nut on a bracket of `bracket` size on the
## body at `lug_y` (the body's outside is `body`), tagged `bracket_tag`.
func _tuning(parent: Node3D, r: float, y: float, count: int, lug_y: float, body: PackedVector2Array, bracket: Vector3,
		bracket_tag: String, finish: String) -> void:
	var hw := Materials.hardware(finish)
	var rb := MeshKit.radius_at(body, lug_y)
	var hook_r := r + 0.0105
	var rod_top := y - 0.014
	var rod_bottom := lug_y + bracket.y * 0.5
	var rod_len := Vector2(rb + 0.0105 - hook_r, rod_bottom - rod_top).length()
	var rod := MeshKit.rod_mesh(rod_len, 0.0022, 8)
	var nut := MeshKit.shared("hand_nut", func() -> Mesh:
		return MeshKit.lathe(PackedVector2Array([Vector2(0.0022, 0.0045), Vector2(0.0048, 0.0045), Vector2(0.0048, 0.0), Vector2(0.0022, 0.0)]), 6))
	var hook_mesh := MeshKit.tube_path(MeshKit.spline(PackedVector3Array([Vector3(0, y + 0.0052, r + 0.001),
		Vector3(0, y + 0.0074, r + 0.0025), Vector3(0, y + 0.0074, hook_r), Vector3(0, rod_top, hook_r)]), 4), 0.0022, 8)
	var bracket_mesh := MeshKit.rounded_box(bracket, 0.002, 2)
	for i in count:
		var a := TAU * (i + 0.5) / count
		var dir := Vector3(sin(a), 0, cos(a))
		var turn := Basis(Vector3.UP, a)  # local +Z out along dir
		var lug := Node3D.new()
		lug.name = "Lug"
		lug.add_child(MeshKit.instance(hook_mesh, hw, Transform3D(turn, Vector3.ZERO)))
		var top := dir * hook_r + Vector3(0, rod_top, 0)
		var bottom := dir * (rb + 0.0105) + Vector3(0, rod_bottom, 0)
		lug.add_child(MeshKit.along(rod, top, bottom, Pbr.threaded(finish)))
		lug.add_child(MeshKit.instance(nut, hw, MeshKit.at(bottom)))
		parent.add_child(Detail.tag(lug, "tension_rod"))
		var plate := MeshKit.instance(bracket_mesh, hw, Transform3D(turn, dir * (rb + bracket.z * 0.5 - 0.001) + Vector3(0, lug_y, 0)))
		parent.add_child(Detail.tag(plate, bracket_tag))


func _high_bongos(root: Node3D, p: Dictionary, hw: Material) -> void:
	var top := Units.to_m(p["height"], "cm")
	var wood := _wood(p)
	var finish: String = p.get("hardware", "chrome")
	var dd := BONGO_DEPTH
	for d in _pair(p):
		var r: float = d[1]
		var drum := Node3D.new()
		drum.name = "Bongo"
		drum.position = Vector3(d[0], 0, 0)
		root.add_child(drum)
		var outside := MeshKit.spline_2d(PackedVector2Array([Vector2(r, top), Vector2(r * 0.95, top - dd * 0.4), Vector2(r * 0.78, top - dd)]), 12)
		var prof := outside.duplicate()
		prof.append_array(MeshKit.spline_2d(PackedVector2Array([Vector2(r * 0.7, top - dd), Vector2(r * 0.88, top - dd * 0.4), Vector2(r * 0.92, top)]), 12))
		drum.add_child(_body(prof, wood))
		_high_head(drum, r, top, p.get("top_head", "coated"), hw)
		_tuning(drum, r, top, 4, top - dd * 0.55, outside, Vector3(0.014, 0.024, 0.011), "hand_lug", finish)
	var block := MeshKit.instance(MeshKit.rounded_box(Vector3(0.05, 0.06, 0.06), 0.006), wood, MeshKit.at(Vector3(0, top - 0.05, 0)))
	block.name = "CentreBlock"
	root.add_child(block)
	var bar := _pair(p)
	root.add_child(MeshKit.tube(Vector3(bar[0][0], top - dd - 0.02, 0), Vector3(bar[1][0], top - dd - 0.02, 0), 0.008, hw, 8))
	for d in bar:
		root.add_child(MeshKit.tube(Vector3(d[0], top - dd - 0.02, 0), Vector3(d[0], top - dd + 0.01, 0), 0.007, hw, 8))
	DrumCommon.add_stand(root, top - dd - 0.02, finish, 50.0)


func _high_conga(root: Node3D, p: Dictionary, hw: Material) -> void:
	var r := _r(p)
	var length := Units.to_m(p["length"], "cm")
	var lift := _conga_lift(p)
	var prof := PackedVector2Array()
	for i in 49:
		var u := float(i) / 48.0  # 0 = top
		var bulge := 1.0 + 0.2 * sin(PI * clampf((1.0 - u) * 1.15, 0.0, 1.0))
		prof.append(Vector2(r * (bulge if u > 0.0 else 1.0) * (1.0 - 0.18 * u * u), length * (1.0 - u) + lift))
	root.add_child(_body(prof, _wood(p)))
	_high_head(root, r, length + lift, p.get("top_head", "coated"), hw)
	_tuning(root, r, length + lift, 6, length * 0.72 + lift, prof, Vector3(0.016, 0.075, 0.008), "side_plate", p.get("hardware", "chrome"))
	if lift > 0.0:
		var ring := MeshKit.ring(r * 0.95, 0.007, hw, 36)
		ring.position = Vector3(0, lift + 0.05, 0)
		root.add_child(ring)
		for i in 3:
			var a := TAU * i / 3.0 + PI
			var dir := Vector3(sin(a), 0, cos(a))
			root.add_child(MeshKit.tube(dir * r * 0.95 + Vector3(0, lift + 0.05, 0), dir * (r + 0.08) + Vector3(0, 0.01, 0), 0.007, hw, 8))


## A goblet of carved wood under a rope-tuned head: a rope ring at the top, one
## round the waist, and the rope zig-zagging between them over the body.
func _high_djembe(root: Node3D, p: Dictionary) -> void:
	var r := _r(p)
	var h := Units.to_m(p["height"], "cm")
	var prof := MeshKit.spline_2d(PackedVector2Array([Vector2(r, h), Vector2(r * 1.05, h * 0.86), Vector2(r * 0.9, h * 0.66),
		Vector2(r * 0.42, h * 0.45), Vector2(r * 0.38, h * 0.3), Vector2(r * 0.5, h * 0.08), Vector2(r * 0.6, 0.0)]), 6)
	prof.append(Vector2(r * 0.5, 0.0))
	root.add_child(_body(prof, _wood(p)))
	var rope := Pbr.surface("rope", Color(0.85, 0.8, 0.65))
	_high_head(root, r, h, p.get("top_head", "coated"), null)
	var top_ring := MeshKit.ring(r, 0.006, rope, 40)
	top_ring.position = Vector3(0, h - 0.004, 0)
	root.add_child(top_ring)
	var waist_y := h * 0.55
	var waist := MeshKit.ring(MeshKit.radius_at(prof, waist_y) + 0.006, 0.006, rope, 32)
	waist.position = Vector3(0, waist_y, 0)
	root.add_child(waist)
	var pts := PackedVector3Array()
	var legs := 16
	for i in legs * 2:
		var a0 := TAU * (i * 0.5) / legs
		var a1 := TAU * ((i + 1) * 0.5) / legs
		var y0 := h - 0.008 if i % 2 == 0 else waist_y
		var y1 := waist_y if i % 2 == 0 else h - 0.008
		for k in 8:
			var f := k / 8.0
			var yy := lerpf(y0, y1, f)
			var a := lerpf(a0, a1, f)
			pts.append(Vector3(sin(a), 0, cos(a)) * (MeshKit.radius_at(prof, yy) + 0.0035) + Vector3(0, yy, 0))
	pts.append(pts[0])
	var lacing := MeshKit.instance(MeshKit.tube_path(pts, 0.0025, 6), rope)
	lacing.name = "Rope"
	root.add_child(Detail.tag(lacing, "djembe_rope"))


## A box of rounded plywood on rubber feet: the thin front plate (tapa) held by
## screws, the sound hole at the back with a rounded rim.
func _high_cajon(root: Node3D, p: Dictionary) -> void:
	var w := Units.to_m(p["width"], "cm")
	var d := Units.to_m(p["depth"], "cm")
	var h := Units.to_m(p["height"], "cm")
	var feet := 0.006
	var mid := feet + (h - feet) * 0.5
	var box := MeshKit.instance(MeshKit.rounded_box(Vector3(w, h - feet, d), 0.004), _wood(p), MeshKit.at(Vector3(0, mid, 0)))
	box.name = "Box"
	root.add_child(Detail.tag(box, "hand_shell"))
	var tapa := MeshKit.instance(MeshKit.rounded_box(Vector3(w - 0.01, h - feet - 0.01, 0.004), 0.0015, 2),
		Materials.drum("wood_dark", DrumCommon.color_of(p)), MeshKit.at(Vector3(0, mid, -d * 0.5 - 0.002)))
	tapa.name = "Tapa"
	root.add_child(tapa)
	var screw := MeshKit.shared("tapa_screw", func() -> Mesh:
		return MeshKit.lathe(PackedVector2Array([Vector2(0, 0.0014), Vector2(0.0016, 0.0011), Vector2(0.0028, 0.0), Vector2(0, 0.0)]), 12))
	var spots: Array[Vector2] = []
	for x in [-0.36, -0.12, 0.12, 0.36]:
		spots.append(Vector2(w * x, h - 0.018))
	for sx in [-1.0, 1.0]:
		for y in [0.62, 0.3]:
			spots.append(Vector2(sx * (w * 0.5 - 0.018), h * y))
	var steel := Materials.hardware("black")
	for s in spots:
		var head := MeshKit.instance(screw, steel, Socket.frame(Vector3(s.x, s.y, -d * 0.5 - 0.004), Vector3.FORWARD))
		root.add_child(Detail.tiny(Detail.tag(head, "tapa_screw")))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			root.add_child(StandKit.rubber_foot(Vector3(sx * (w * 0.5 - 0.03), 0, sz * (d * 0.5 - 0.03)), 0.012, feet))
	var hole := Node3D.new()
	hole.name = "SoundHole"
	hole.transform = Socket.frame(Vector3(0, h * 0.62, d * 0.5), Vector3.BACK)
	hole.add_child(MeshKit.lathe_instance(PackedVector2Array([Vector2(0, 0.0004), Vector2(0.05, 0.0004)]), Pbr.plastic(Color(0.015, 0.012, 0.01), 1.0), 40))
	var rim := MeshKit.ring(0.05, 0.0025, _wood(p), 40)
	hole.add_child(rim)
	root.add_child(Detail.tag(hole, "sound_hole"))


func _high_darbuka(root: Node3D, p: Dictionary, hw: Material) -> void:
	var r := _r(p)
	var h := Units.to_m(p["height"], "cm")
	var prof := MeshKit.spline_2d(PackedVector2Array([Vector2(r, h), Vector2(r * 1.1, h * 0.9), Vector2(r * 1.08, h * 0.78),
		Vector2(r * 0.8, h * 0.62), Vector2(r * 0.4, h * 0.45), Vector2(r * 0.42, h * 0.2), Vector2(r * 0.62, 0.0)]), 6)
	prof.append(Vector2(r * 0.5, 0.0))
	root.add_child(_body(prof, hw))
	_high_head(root, r, h, p.get("top_head", "clear"), hw)
	_tuning(root, r, h, 6, h * 0.86, prof, Vector3(0.014, 0.022, 0.011), "hand_lug", p.get("hardware", "brushed"))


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
