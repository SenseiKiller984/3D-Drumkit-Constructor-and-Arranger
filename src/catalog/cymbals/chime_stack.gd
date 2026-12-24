class_name ChimeStack
extends PartType
## Small bells stacked up one threaded rod on a cymbal post, each smaller than
## the one below and resting on a felt: cup chimes (deep cups, bell up) and
## crotales (thick discs with a raised centre boss). The bottom piece rests on
## the post's felt at the origin.

const IN := 0.0254
const CONFIGS := {
	"cup_chimes": {"name": "Cup chimes", "one": "Cup chime", "piece": "cup", "count": [1, 5, 3], "largest": [2.5, 7.0, 6.0],
		"step": 0.75, "smallest": 1.5, "description": "Nested cup chimes (bell stack) on one threaded rod, largest 2.5–7 in."},
	"crotales": {"name": "Crotales", "one": "Crotale", "piece": "disc", "count": [1, 4, 2], "largest": [3.5, 6.0, 5.0],
		"step": 0.5, "smallest": 2.5, "description": "Thick antique-cymbal discs with a raised boss, stacked on one rod, largest 3.5–6 in."},
}
## Cup depth over its diameter, and the bronze's thickness.
const CUP_DEPTH := 0.35
const CUP_T := 0.0025
## Crotale: plate thickness, centre boss width and height.
const CROTALE_T := 0.0045
const BOSS_D := 1.5 * IN
const BOSS_H := 0.006
const FELT := 0.008
const CLEAR := 0.004


func _init(type_id: String = "cup_chimes") -> void:
	var c: Dictionary = CONFIGS[type_id]
	id = type_id
	name = c["name"]
	category = "cymbals"
	subcategory = "Bells & chimes"
	description = c["description"]
	mounts_on = PackedStringArray([Socket.CYMBAL_POST])
	default_holder = "boom_cymbal_stand"
	var n: Array = c["count"]
	var big: Array = c["largest"]
	params = [
		ParamDef.number("count", "Pieces", "count", n[0], n[1], n[2]),
		ParamDef.number("largest", "Largest", "in", big[0], big[1], big[2], 0.5),
		ParamDef.choice("finish", "Finish", Materials.CYMBAL_FINISHES, "traditional").in_group("Finish"),
	]


## Each piece's diameter (in), bottom to top.
static func sizes(type_id: String, p: Dictionary) -> Array:
	var c: Dictionary = CONFIGS[type_id]
	var count := clampi(roundi(float(p["count"])), 1, int(c["count"][1]) * 3)
	var out := []
	for i in count:
		out.append(maxf(float(p["largest"]) - c["step"] * i, c["smallest"]))
	return out


## A cup chime's (radius, y) outline: a deep dome with steep sides, resting on
## the underside of its top at the origin. `fine` steps it more finely (High).
static func cup_profile(size_in: float, fine := 1) -> PackedVector2Array:
	var big_r := size_in * IN * 0.5
	var h := CUP_DEPTH * size_in * IN
	var hole := CymbalMesh.HOLE_R
	var steps := 12 * fine
	var shift := h - CUP_T
	var out := PackedVector2Array()
	for i in steps + 1:
		var f := 1.0 - pow(1.0 - float(i) / steps, 2.0)  # finer toward the rim
		out.append(Vector2(lerpf(hole, big_r, f), h * _dome(f) - shift))
	for i in range(steps, -1, -1):
		var f := 1.0 - pow(1.0 - float(i) / steps, 2.0)
		out.append(Vector2(lerpf(hole, big_r - CUP_T, f), (h - CUP_T) * _dome(f) - shift))
	out.append(out[0])
	return out


static func _dome(f: float) -> float:
	return pow(maxf(cos(f * PI * 0.5), 0.0), 0.8)


## A crotale's (radius, y) outline: a flat plate with a raised boss in the
## middle, resting on its underside at the origin.
static func crotale_profile(size_in: float) -> PackedVector2Array:
	var big_r := size_in * IN * 0.5
	var hole := CymbalMesh.HOLE_R
	var br := BOSS_D * 0.5
	var out := PackedVector2Array([Vector2(hole, CROTALE_T + BOSS_H)])
	var shoulder := br - 0.005
	for i in 5:
		var f := i / 4.0
		out.append(Vector2(lerpf(shoulder, br, f), CROTALE_T + BOSS_H * 0.5 * (1.0 + cos(f * PI))))
	out.append_array([Vector2((br + big_r) * 0.5, CROTALE_T), Vector2(big_r, CROTALE_T), Vector2(big_r, 0.0),
		Vector2((br + big_r) * 0.5, 0.0), Vector2(hole, 0.0), Vector2(hole, CROTALE_T + BOSS_H)])
	return out


## The underside's height at radius r.
static func under_y(prof: PackedVector2Array, r: float) -> float:
	return CymbalMesh.underside_y(prof, r)


static func _profile(type_id: String, size_in: float) -> PackedVector2Array:
	return cup_profile(size_in) if type_id == "cup_chimes" else crotale_profile(size_in)


## Height of each piece's origin, bottom to top: each clears the one below by
## CLEAR everywhere (a cup's rim hangs over the cup below) and sits on a felt.
static func bases(type_id: String, p: Dictionary) -> Array:
	var s := sizes(type_id, p)
	var out := [0.0]
	for i in range(1, s.size()):
		var lower := _profile(type_id, s[i - 1])
		var upper := _profile(type_id, s[i])
		var need := CymbalMesh.top_y(lower) + FELT
		if type_id == "cup_chimes":
			var up_r: float = s[i] * IN * 0.5
			for k in 24:
				var r := lerpf(CymbalMesh.HOLE_R, up_r, k / 23.0)
				need = maxf(need, CymbalMesh.surface_y(lower, r) - under_y(upper, r) + CLEAR)
		out.append(out[i - 1] + need)
	return out


func build(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = name.replace(" ", "")
	var high := Detail.high()
	var mat := Materials.cymbal(p["finish"])
	var s := sizes(id, p)
	var b := bases(id, p)
	for i in s.size():
		var prof := cup_profile(s[i], 2 if high else 1) if id == "cup_chimes" else crotale_profile(s[i])
		var piece := MeshKit.lathe_instance(prof, mat, 64, "metres" if high else "radial")
		piece.position = Vector3(0, b[i], 0)
		root.add_child(piece)
		if i > 0:
			var below: float = b[i - 1] + CymbalMesh.top_y(_profile(id, s[i - 1]))
			if high:
				root.add_child(CymbalMesh.felt(below, b[i], 0.012))
			else:
				var felt := MeshKit.cylinder(0.012, b[i] - below, Materials.felt(), 16)
				felt.position = Vector3(0, (below + b[i]) * 0.5, 0)
				root.add_child(felt)
	var cap: float = b[b.size() - 1] + CymbalMesh.top_y(_profile(id, s[s.size() - 1]))
	if high:
		root.add_child(MeshKit.along(MeshKit.rod_mesh(cap + 0.017, 0.004, 10), Vector3.ZERO, Vector3(0, cap + 0.017, 0), Pbr.threaded("chrome")))
	else:
		var rod := MeshKit.cylinder(0.004, cap + 0.017, Materials.hardware("chrome"), 10)
		rod.position = Vector3(0, (cap + 0.017) * 0.5, 0)
		root.add_child(rod)
	CymbalMesh.topper(root, cap, "chrome")
	return root


func strike_points(p: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var s := sizes(id, p)
	var b := bases(id, p)
	var piece: String = CONFIGS[id]["piece"]
	for i in s.size():
		var r: float = s[i] * IN * 0.5 * 0.7
		var y: float = b[i] + CymbalMesh.surface_y(_profile(id, s[i]), r)
		out.append({"id": "%s_%d" % [piece, i + 1], "label": "%s %d" % [CONFIGS[id]["one"], i + 1], "limb": "hand",
			"pos": Vector3(0, y, 0), "normal": Vector3.UP, "ring": r, "radius": s[i] * IN * 0.5})
	return out


## "Cup chimes, 3 (6, 5.25 and 4.5 in)", "Cup chime 6 in".
func parts_label(p: Dictionary, display: String) -> String:
	var s := sizes(id, p)
	var nums: Array[String] = []
	for v in s:
		nums.append(Units.trim(Units.from_m(Units.to_m(v, "in"), display), 2))
	if s.size() == 1:
		return "%s %s %s" % [CONFIGS[id]["one"], nums[0], display]
	return "%s, %d (%s %s)" % [name, s.size(), Cymbal.listed(nums), display]
