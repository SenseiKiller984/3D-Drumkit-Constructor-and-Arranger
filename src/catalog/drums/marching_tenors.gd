class_name MarchingTenors
extends PartType
## Drumline tenors: quads, quints or sextets of single-headed cut-away drums on
## a frame and a tenor stand, heads level at `height`. Origin on the floor
## under the stand. The player stands at B = (0, ·, ARC_Z) facing −Z: from
## their left, drum 4 (lowest), drum 2, drum 1 (highest) and drum 3 on an arc
## round B, with the spocks in front of them, nestled against drums 1 and 2.
## The left-handed layout is the right-handed one mirrored across x = 0.

## The spocks, then drums 1–4 by pitch (drum 1 the smallest), in inches.
const SETS := {"quads": [[], [10, 12, 13, 14]], "small_quints": [[6], [8, 10, 12, 13]],
	"large_quints": [[6], [10, 12, 13, 14]], "sextets": [[6, 6], [10, 12, 13, 14]]}
const SET_NAMES := {"quads": "Quad", "small_quints": "Small quint", "large_quints": "Large quint", "sextets": "Sextet"}
## Shell depth (in) by diameter (in): about 10–11 deep, the 6s shallower.
const DEPTHS := {6: 7.5, 8: 10.0, 10: 10.0, 12: 11.0, 13: 11.0, 14: 11.0}
const ARC_R := 0.46  # drums 1–4 centres from B
const ARC_Z := 0.30  # B's distance toward the player from the stand
const GAP := 0.02  # between neighbouring shells
const POST_OUT := 0.02  # a frame post stands this far out from its shell
const POST_TURN := 30.0  # posts of drums 1–4 turn this far (deg) away from x = 0
const HUB_DROP := 0.06  # the frame's hub sits this far under the deepest shell
const BRACKET_UP := 0.05  # a post's bracket sits this far above its shell's bottom
const ARM_R := 0.008
const LUG_CACHE_MAX := 64

## High detail lug hardware, merged, by drum size and hardware finish.
static var _lug_cache := {}


func _init() -> void:
	id = "marching_tenors"
	name = "Marching tenors"
	category = "drums"
	subcategory = "Marching"
	description = "Drumline tenor drums: quads, quints, or sextets with spock (shot) drums. Single-headed cut-away shells on a tenor stand, heads 75–100 cm up."
	mounts_on = PackedStringArray(["floor"])
	params = [
		ParamDef.choice("set", "Set", [["quads", "Quads (10, 12, 13, 14)"], ["small_quints", "Small quints (6, 8, 10, 12, 13)"],
			["large_quints", "Large quints (6, 10, 12, 13, 14)"], ["sextets", "Sextets (6, 6, 10, 12, 13, 14)"]], "quads").in_group("Size"),
		ParamDef.choice("layout", "Layout", [["right", "Right-handed"], ["left", "Left-handed"]], "right").mirrored("swap_enum"),
		ParamDef.number("height", "Head height", "cm", 75, 100, 85),
	]
	params.append_array(DrumCommon.single_head_params("lacquer", "clear", "#1c1c1c"))


func _sizes(p: Dictionary) -> Array:
	return SETS.get(str(p.get("set", "quads")), SETS["quads"])


static func _r(diameter_in: float) -> float:
	return Units.to_m(diameter_in, "in") * 0.5


static func _step(ra: float, rb: float) -> float:
	return 2.0 * asin((ra + rb + GAP) / (2.0 * ARC_R))


## The right-handed layout: drums 1–4, then the spocks.
func _right(p: Dictionary) -> Array[Dictionary]:
	var s := _sizes(p)
	var spocks: Array = s[0]
	var main: Array = s[1]
	var y := Units.to_m(p["height"], "cm")
	var r: Array[float] = []
	for d in main:
		r.append(_r(d))
	var t21 := _step(r[1], r[0])
	var th: Array[float] = [t21 * 0.5, -t21 * 0.5, 0.0, 0.0]
	th[2] = th[0] + _step(r[0], r[2])
	th[3] = th[1] - _step(r[1], r[3])
	var out: Array[Dictionary] = []
	for k in 4:
		out.append({"id": "drum_%d" % (k + 1), "label": "Drum %d" % (k + 1), "diameter": float(main[k]),
			"depth": float(DEPTHS[int(main[k])]), "pos": Vector3(ARC_R * sin(th[k]), y, ARC_Z - ARC_R * cos(th[k]))})
	if spocks.is_empty():
		return out
	var rs := _r(spocks[0])
	var xs: Array[float] = []
	if spocks.size() == 1:
		xs.append(0.0)
	else:
		xs.append_array([-(rs + GAP * 0.5), rs + GAP * 0.5])
	# As far from the player as the spocks go while clearing drums 1 and 2.
	var z := -INF
	for x in xs:
		for k in 2:
			var need: float = rs + r[k] + GAP
			var dx: float = x - out[k]["pos"].x
			if absf(dx) < need:
				z = maxf(z, out[k]["pos"].z + sqrt(need * need - dx * dx))
	if z == -INF:
		z = ARC_Z - ARC_R * 0.5
	for i in xs.size():
		var one := xs.size() == 1
		out.append({"id": "spock" if one else "spock_%d" % (i + 1), "label": "Spock" if one else "Spock %d" % (i + 1),
			"diameter": float(spocks[i]), "depth": float(DEPTHS[int(spocks[i])]), "pos": Vector3(xs[i], y, z)})
	return out


func _left(p: Dictionary) -> bool:
	return str(p.get("layout", "right")) == "left"


## Every drum: {id, label, diameter (in), depth (in), pos (head centre)}, in the
## order drum_1 … drum_4, then the spock(s).
func drums(p: Dictionary) -> Array[Dictionary]:
	var out := _right(p)
	if _left(p):
		for d in out:
			d["pos"] = Vector3(-d["pos"].x, d["pos"].y, d["pos"].z)
	return out


## The foot of each drum's frame post, at the hub's height, in drums() order.
func posts(p: Dictionary) -> Array[Vector3]:
	var y := hub_y(p)
	var out: Array[Vector3] = []
	var flip := -1.0 if _left(p) else 1.0
	for d in _right(p):
		var c: Vector3 = d["pos"]
		var dir := Vector3(-c.x, 0, ARC_Z - c.z).normalized()
		if str(d["id"]).begins_with("drum"):
			dir = dir.rotated(Vector3.UP, deg_to_rad(POST_TURN) * signf(c.x))
		var foot := c + dir * (_r(d["diameter"]) + POST_OUT)
		out.append(Vector3(flip * foot.x, y, foot.z))
	return out


## The frame's hub height: under the deepest shell.
func hub_y(p: Dictionary) -> float:
	var deepest := 0.0
	for d in _sizes(p)[1]:
		deepest = maxf(deepest, DEPTHS[int(d)])
	for d in _sizes(p)[0]:
		deepest = maxf(deepest, DEPTHS[int(d)])
	return Units.to_m(p["height"], "cm") - Units.to_m(deepest, "in") - HUB_DROP


static func _node_name(drum_id: String) -> String:
	return drum_id.capitalize().replace(" ", "")


func build(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "MarchingTenors"
	var finish: String = p.get("hardware", "chrome")
	var hw := Materials.hardware(finish)
	var opts := DrumCommon.single_opts(p)
	opts["shell"] = false
	var high := Detail.high()
	if high:
		opts["lugs"] = false  # shared, merged lug hardware instead (see _lug_parts)
	var shell_mat := Materials.drum(str(p.get("finish", "lacquer")), DrumCommon.color_of(p))
	var list := drums(p)
	for d in list:
		var node := Node3D.new()
		node.name = _node_name(d["id"])
		node.position = d["pos"]
		var body := DrumShell.build(d["diameter"], d["depth"], opts)
		body.position = Vector3(0, -Units.to_m(d["depth"], "in") * 0.5, 0)
		var out := Vector3(d["pos"].x, 0, d["pos"].z - ARC_Z).normalized()
		CutawayShell.add(body, d["diameter"], d["depth"], out, shell_mat)
		if high:
			for part in _lug_parts(d["diameter"], d["depth"], finish):
				var mi := MeshKit.instance(part[0], part[1])
				if part[2]:
					mi.set_meta("detail_tiny", true)
				body.add_child(mi)
		node.add_child(body)
		root.add_child(node)
	var hub := hub_y(p)
	root.add_child(_frame(list, posts(p), hub, hw, finish))
	root.add_child(_stand(hub, finish))
	return root


## High detail: a drum's lug hardware, DrumShellHigh's own lugs for a single
## head, merged into one mesh per material and kept per size and hardware
## finish. The sets have six sizes, so a sextet rebuilds within budget however
## its colour, height or layout changes.
static func _lug_parts(diameter_in: float, depth_in: float, finish: String) -> Array:
	var key := "%s:%s:%s" % [diameter_in, depth_in, finish]
	if _lug_cache.has(key):
		return _lug_cache[key]
	var r := _r(diameter_in)
	var lugs := Node3D.new()
	var g := {"r": r, "h": Units.to_m(depth_in, "in"), "wall": clampf(r * 0.04, 0.004, 0.009), "hw": Materials.hardware(finish),
		"thread": Pbr.threaded(finish), "hoops": "metal", "claws": false, "meshes": {}}
	var sides: Array[float] = [1.0]
	DrumShellHigh._lugs(lugs, g, DrumShell.lug_count(diameter_in), sides, true)
	var merged := MeshMerge.merge(lugs)
	lugs.free()
	var out := []
	for c in merged.get_children():
		var mi := c as MeshInstance3D
		mi.mesh.set_meta("tangents", true)  # merged with tangents: the app's merge keeps them
		out.append([mi.mesh, mi.material_override, bool(mi.get_meta("detail_tiny", false))])
	merged.free()
	if _lug_cache.size() >= LUG_CACHE_MAX:
		_lug_cache.clear()
	_lug_cache[key] = out
	return out


## A hub over the stand, an arm out under the drums to each post, and a post
## up to a bracket on its shell's player side, where the shell is full depth.
func _frame(list: Array[Dictionary], feet: Array[Vector3], hub: float, hw: Material, finish: String) -> Node3D:
	var n := Node3D.new()
	n.name = "Frame"
	var high := Detail.high()
	var block := MeshKit.cylinder(0.03, 0.045, hw, 24 if high else 14)
	block.position = Vector3(0, hub, 0)
	n.add_child(block)
	for i in list.size():
		var d: Dictionary = list[i]
		var foot: Vector3 = feet[i]
		var c: Vector3 = d["pos"]
		var top := c.y - Units.to_m(d["depth"], "in") + BRACKET_UP
		n.add_child(MeshKit.tube(Vector3(0, hub, 0), foot, ARM_R, hw, 12 if high else 8))
		n.add_child(MeshKit.tube(foot, Vector3(foot.x, top, foot.z), ARM_R * 0.8, hw, 12 if high else 8))
		var dir := Vector3(foot.x - c.x, 0, foot.z - c.z).normalized()
		var face := Basis(Vector3.UP, atan2(dir.x, dir.z))  # local +Z out from the shell
		var r := _r(d["diameter"])
		var bracket := MeshKit.box(Vector3(0.028, 0.04, POST_OUT + 0.002), hw)
		bracket.transform = Transform3D(face, Vector3(c.x, top, c.z) + dir * (r + POST_OUT * 0.5 - 0.0015))
		n.add_child(bracket)
		if high:
			for sx in [-1.0, 1.0]:
				var screw := MeshKit.cylinder(0.0028, 0.003, hw, 10)
				screw.transform = Transform3D(face * Basis(Vector3.RIGHT, PI * 0.5), Vector3(c.x, top, c.z) + dir * (r + POST_OUT + 0.0005) + face * Vector3(sx * 0.009, 0, 0))
				n.add_child(Detail.tiny(Detail.tag(screw, "bracket_screw")))
			n.add_child(StandKit.memory_lock(Vector3(foot.x, hub + 0.03, foot.z), Vector3.UP, ARM_R * 0.8, finish))
	if high:
		var collar := MeshKit.cylinder(0.034, 0.012, hw, 24)
		collar.position = Vector3(0, hub - 0.028, 0)
		n.add_child(Detail.tag(collar, "hub_clamp"))
		n.add_child(StandKit.wing_bolt(finish, Vector3(0, hub - 0.028, 0.034), Vector3(0, 0, 1)))
	return n


## A tripod and tubes up into the hub.
func _stand(hub: float, finish: String) -> Node3D:
	var n := Node3D.new()
	n.name = "Stand"
	n.add_child(StandKit.tripod(80.0, 28.0, finish))
	var start := 0.28 * 0.42
	var tubes := StandKit.telescoping(maxf(hub - 0.02 - start, 0.05) * 100.0, finish, 2)
	tubes.position = Vector3(0, start, 0)
	n.add_child(tubes)
	return n


func sockets(p: Dictionary) -> Array[Socket]:
	return DrumCommon.own_mirrors(DrumCommon.hoop_sockets(strike_points(p)))


func strike_points(p: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for d in drums(p):
		out.append(DrumCommon.strike(d["id"], d["label"], d["pos"], Vector3.UP, _r(d["diameter"]) * 0.3, "hand", _r(d["diameter"])))
	return out


func parts_label(p: Dictionary, display: String) -> String:
	var s := _sizes(p)
	var sizes: Array = []
	sizes.append_array(s[0])
	sizes.append_array(s[1])
	sizes.sort()
	var parts := PackedStringArray()
	for d in sizes:
		parts.append(Units.trim(Units.from_m(Units.to_m(d, "in"), display)))
	return "%s tenors %s %s" % [SET_NAMES.get(str(p.get("set", "quads")), "Quad"), "/".join(parts), display]
