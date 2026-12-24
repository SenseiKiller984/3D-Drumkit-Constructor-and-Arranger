class_name Tabor
extends SnareDrum
## The tabor: a rope-tension field drum. Tall wooden hoops hold the heads, a
## rope zig-zags between them, and leather tugs gather each pair of legs near
## the bottom to tighten it. Gut snares lie under the bottom head. It sits in
## a snare stand's basket by its bottom hoop.

const HOOP_RISE := 0.022  # how far each wooden hoop rises past its head
const HOOP_OUT := 0.009  # the hoops' outer radius past the shell
const HOOP_IN := 0.006  # how far each hoop reaches down the shell past its head
const ROPE_R := 0.004
const TUG := Vector3(0.025, 0.03, 0.010)
const TUG_GATHER := 0.016  # the two legs' spacing at a tug's centre
const GUT := Color8(235, 225, 200)


func _init() -> void:
	super()
	id = "tabor"
	name = "Tabor"
	subcategory = "World drums"
	description = "Rope-tension field drum: tall wooden hoops, a rope zig-zag with leather tugs and gut snares on the bottom head. Sizes 12–18 in, 8–16 in deep."
	params = [
		ParamDef.number("diameter", "Diameter", "in", 12, 18, 14).in_group("Size"),
		ParamDef.number("depth", "Depth", "in", 8, 16, 12).in_group("Size"),
	]
	params.append_array(WorldCommon.skin_heads(DrumCommon.finish_params("coated", "coated", "Batter head", "Snare-side head")))
	param("finish").default_value = "wood_natural"
	param("color").default_value = "#9a6a3a"


## Rope pairs: 8 below 15 in, else 10.
func pairs(p: Dictionary) -> int:
	return 8 if float(p["diameter"]) < 15.0 else 10


func mount_offset(p: Dictionary) -> Transform3D:
	return Transform3D(Basis(), Vector3(0, Units.to_m(p["depth"], "in") * 0.5 + HOOP_RISE - 0.003, 0))


func parts_label(p: Dictionary, display: String) -> String:
	return DrumCommon.label("Tabor", p, display)


func sockets(p: Dictionary) -> Array[Socket]:
	return []  # its hoops are roped wood: nothing clips to them


func build(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "Tabor"
	var r := Units.to_m(p["diameter"], "in") * 0.5
	var h := Units.to_m(p["depth"], "in")
	var high := Detail.high()
	var opts := DrumCommon.shell_opts(p)
	opts["lugs"] = false
	opts["vent"] = false
	opts["hoops"] = "none"
	root.add_child(DrumShell.build(p["diameter"], p["depth"], opts))
	var wood := Materials.drum(p.get("finish", "wood_natural"), DrumCommon.color_of(p))
	for side in [1.0, -1.0]:
		var lo: float = h * 0.5 - HOOP_IN
		var hi: float = h * 0.5 + HOOP_RISE
		if side < 0:
			var t := lo
			lo = -hi
			hi = -t
		var prof := MeshKit.rounded_outline(r - 0.004, r + HOOP_OUT, lo, hi, 0.003) if high \
			else PackedVector2Array([Vector2(r + HOOP_OUT, hi), Vector2(r + HOOP_OUT, lo), Vector2(r - 0.004, lo), Vector2(r - 0.004, hi), Vector2(r + HOOP_OUT, hi)])
		var hoop := MeshKit.lathe_instance(prof, wood, 56, "length")
		hoop.name = "WoodHoopTop" if side > 0 else "WoodHoopBottom"
		root.add_child(hoop)
	var rope_r := r + HOOP_OUT + 0.003
	var y := h * 0.5 + 0.01
	var rope := MeshKit.instance(RopeLacing.zigzag(rope_r, y, rope_r, -y, pairs(p), ROPE_R), WorldCommon.rope())
	rope.name = "Rope"
	root.add_child(rope)
	root.add_child(_tugs(RopeLacing.zigzag_points(rope_r, y, rope_r, -y, pairs(p)), high))
	_gut_snares(root, p, r, h, high)
	return root


## A leather tug on each pair of legs that meet at a bottom point, where the
## legs are TUG_GATHER apart. High rounds it and cuts its slit.
static func _tugs(legs: PackedVector3Array, high: bool) -> Node3D:
	var tugs := Node3D.new()
	tugs.name = "Tugs"
	var leather := WorldCommon.leather()
	var slit_mat := Materials.plastic(Color8(40, 25, 15), 0.8)
	var body: Mesh = MeshKit.rounded_box(TUG, 0.003) if high else null
	var slit: Mesh = MeshKit.rounded_box(Vector3(0.003, 0.016, 0.002), 0.0008) if high else null
	for i in (legs.size() - 1) / 2:
		var a := legs[2 * i]
		var bottom := legs[2 * i + 1]
		var b := legs[2 * i + 2]
		var f := TUG_GATHER / a.distance_to(b)
		var p1 := bottom.lerp(a, f)
		var p2 := bottom.lerp(b, f)
		var x := (p2 - p1).normalized()
		var up := ((a + b) * 0.5 - bottom).normalized()
		var yy := (up - x * x.dot(up)).normalized()
		var xf := Transform3D(Basis(x, yy, x.cross(yy)), (p1 + p2) * 0.5)
		if not high:
			var box := MeshKit.box(TUG, leather)
			box.transform = xf
			tugs.add_child(box)
			continue
		var tug := Node3D.new()
		tug.name = "Tug"
		tug.transform = xf
		tug.add_child(MeshKit.instance(body, leather))
		tug.add_child(MeshKit.instance(slit, slit_mat, MeshKit.at(Vector3(0, 0, TUG.z * 0.5 - 0.0005))))
		tugs.add_child(tug)
	return tugs


## Gut snares across the bottom head, between a strainer at -45° and a butt
## block opposite, both on the shell above the bottom hoop. Normal: 4 rods.
## High: 6 cords whose tails run out through the hoop and up to a hook on
## the strainer's screw and to the wooden butt block.
static func _gut_snares(root: Node3D, p: Dictionary, r: float, h: float, high: bool) -> void:
	var dir := Vector3(-sin(PI * 0.25), 0, cos(PI * 0.25))
	var face := Basis(Vector3.UP, atan2(dir.x, dir.z))  # local +Z out along dir
	var across := face * Vector3.RIGHT
	var hw_finish: String = p.get("hardware", "chrome")
	var hw := Materials.hardware(hw_finish)
	var wood := Materials.drum("wood_natural", Color8(150, 105, 60))
	var cy := -h * 0.5 - 0.003
	var count := 6 if high else 4
	var gut_mat: Material = Pbr.surface("rope", GUT) if high else Materials.plastic(GUT, 0.6)
	var gut := Node3D.new()
	gut.name = "GutSnares"
	var reach := r - 0.004  # the hoop's inner face
	for k in count:
		var off := across * ((float(k) - (count - 1) * 0.5) * 0.007)
		gut.add_child(MeshKit.tube(off - dir * reach + Vector3(0, cy, 0), off + dir * reach + Vector3(0, cy, 0), 0.0009, gut_mat, 8 if high else 6))
	root.add_child(gut)
	var block_y := -h * 0.5 + HOOP_IN + 0.006
	var strainer := Node3D.new()
	strainer.name = "Strainer"
	var butt := Node3D.new()
	butt.name = "ButtBlock"
	if not high:
		var s := MeshKit.box(Vector3(0.02, 0.03, 0.012), hw)
		s.transform = Transform3D(face, dir * (r + 0.006) + Vector3(0, block_y + 0.015, 0))
		strainer.add_child(s)
		var b := MeshKit.box(Vector3(0.02, 0.024, 0.012), wood)
		b.transform = Transform3D(face, -dir * (r + 0.006) + Vector3(0, block_y + 0.012, 0))
		butt.add_child(b)
	else:
		# The strainer: a bracket high on the shell, a screw down from it to a hook.
		var bracket_y := block_y + 0.03
		strainer.add_child(MeshKit.instance(MeshKit.rounded_box(Vector3(0.02, 0.016, 0.012), 0.002), hw, Transform3D(face, dir * (r + 0.006) + Vector3(0, bracket_y, 0))))
		var screw_at := dir * (r + 0.016)
		strainer.add_child(MeshKit.tube(screw_at + Vector3(0, bracket_y + 0.006, 0), screw_at + Vector3(0, block_y + 0.004, 0), 0.0018, Pbr.threaded(hw_finish), 10))
		strainer.add_child(MeshKit.tube(screw_at + Vector3(0, bracket_y + 0.006, 0), screw_at + Vector3(0, bracket_y + 0.011, 0), 0.004, hw, 12))
		var hook := MeshKit.ring(0.004, 0.0012, hw, 16)
		hook.transform = Transform3D(face * Basis(Vector3.UP, PI * 0.5), screw_at + Vector3(0, block_y, 0))
		strainer.add_child(Detail.tiny(hook))
		var b := MeshKit.instance(MeshKit.rounded_box(Vector3(0.02, 0.024, 0.012), 0.002), wood, Transform3D(face, -dir * (r + 0.006) + Vector3(0, block_y + 0.012, 0)))
		butt.add_child(b)
		# Tails: out through the hoop, then up its outside to the hook and the block.
		for k in count:
			var off := across * ((float(k) - (count - 1) * 0.5) * 0.007)
			for end in [1.0, -1.0]:
				var d: Vector3 = dir * end
				var out := d * (r + HOOP_OUT + 0.001)
				var top := Vector3(0, block_y - 0.002, 0) if end > 0 else Vector3(0, block_y, 0)
				var pts := PackedVector3Array([off + d * (reach - 0.002) + Vector3(0, cy, 0), off * 0.6 + out + Vector3(0, cy, 0), off * 0.3 + out + top])
				var tail := MeshKit.instance(MeshKit.tube_path(pts, 0.0009, 6), gut_mat)
				(strainer if end > 0 else butt).add_child(tail)
	root.add_child(strainer)
	root.add_child(butt)
