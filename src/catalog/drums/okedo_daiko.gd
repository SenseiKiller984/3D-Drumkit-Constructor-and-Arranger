class_name OkedoDaiko
extends PartType
## The okedo-daiko: a taiko with a body of wooden staves bound by iron hoops,
## its two skin heads (on iron rings wider than the body) tied together with
## rope, on a slanted taiko stand. A floor piece: the origin is on the floor
## under the body's middle; the played head faces the player (+Z) and up.

const SKIN_OUT := 0.005  # the skins stand this far past the body's ends
const ROPE_R := 0.005
const WALL := 0.02
const HOOP_AT := 0.4  # hoops round the body at ±0.4 × its length
const HOOP_W := 0.02
const HOOP_T := 0.004


func _init() -> void:
	id = "okedo_daiko"
	name = "Okedo-daiko"
	category = "drums"
	subcategory = "World drums"
	description = "Taiko with a staved body bound by hoops, its rope-tensioned heads wider than the body, on a slanted stand. Heads 14–30 in."
	mounts_on = PackedStringArray(["floor"])
	params = [
		ParamDef.number("diameter", "Head diameter", "in", 14, 30, 20).in_group("Size"),
		ParamDef.number("length", "Length", "in", 16, 36, 24).in_group("Size"),
	]
	params.append_array(WorldCommon.skin_heads(DrumCommon.single_head_params("wood_natural", "coated", "#b08050")))


func _r(p: Dictionary) -> float:
	return Units.to_m(p["diameter"], "in") * 0.5


func length_m(p: Dictionary) -> float:
	return Units.to_m(p["length"], "in")


## The body's radius: inside the heads' rings.
func body_r(p: Dictionary) -> float:
	var r := _r(p)
	return r - maxf(0.025, r * 0.08)


func staves(p: Dictionary) -> int:
	return 18 if float(p["diameter"]) <= 20.0 else 24


## How far the rope's underside lies below the axis at axis position s. The
## drum rests on its rope, which runs ring to ring outside the body: on the
## deepest of its straight legs there (the rope's ring points at angle 0 lie
## straight down, see RopeLacing.zigzag_points and TaikoStand.basis).
func rope_depth(p: Dictionary, s: float) -> float:
	var ring_s := _ring_s(p)
	var pts := RopeLacing.zigzag_points(_r(p), ring_s, _r(p), -ring_s, pairs(p))
	var deepest := -INF
	for k in pts.size() - 1:
		var a := pts[k]
		var b := pts[k + 1]
		if (a.y - s) * (b.y - s) > 0.0 or absf(b.y - a.y) < 1e-9:
			continue
		deepest = maxf(deepest, lerpf(a.z, b.z, (s - a.y) / (b.y - a.y)))
	return deepest + ROPE_R


## Rope pairs round the heads.
func pairs(p: Dictionary) -> int:
	return 8 if float(p["diameter"]) <= 20.0 else 12


func _ring_s(p: Dictionary) -> float:
	return length_m(p) * 0.5 + SKIN_OUT - WorldCommon.WRAP


## The body's middle, on the axis: x = z = 0, high enough that the drum's
## lowest point, the back head's skin wrapped round its ring, is at NANAME_LOW.
func centre(p: Dictionary) -> Vector3:
	var e := deg_to_rad(TaikoStand.TILT)
	var lowest := -_ring_s(p) * sin(e) - _r(p) * cos(e) - WorldCommon.WRAP
	return Vector3(0, TaikoStand.NANAME_LOW - lowest, 0)


func strike_points(p: Dictionary) -> Array[Dictionary]:
	var axis := TaikoStand.axis("naname")
	return [DrumCommon.strike("head", "Head", centre(p) + axis * length_m(p) * 0.5, axis, _r(p) * 0.3, "hand", _r(p))]


func parts_label(p: Dictionary, display: String) -> String:
	return "Okedo-daiko %s" % Units.size_label(float(p["diameter"]), float(p["length"]), display)


func build(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "OkedoDaiko"
	var r := _r(p)
	var length := length_m(p)
	var br := body_r(p)
	var c := centre(p)
	var high := Detail.high()
	var iron := WorldCommon.iron()
	var drum := Node3D.new()
	drum.name = "Drum"
	drum.transform = Transform3D(TaikoStand.basis("naname"), c)
	root.add_child(drum)
	var wood := Materials.drum(p.get("finish", "wood_natural"), DrumCommon.color_of(p))
	var body: MeshInstance3D
	if high:
		body = MeshKit.instance(_staves(br, length, staves(p)), wood)
		var seams := MeshKit.instance(_seams(br, length, staves(p)), Materials.plastic(Color(0.16, 0.1, 0.06), 0.8))
		seams.name = "Seams"
		body.add_child(seams)
	else:
		body = MeshKit.lathe_instance(PackedVector2Array([Vector2(br, length * 0.5), Vector2(br, -length * 0.5),
			Vector2(br - WALL, -length * 0.5), Vector2(br - WALL, length * 0.5), Vector2(br, length * 0.5)]), wood, 48)
	body.name = "Body"
	drum.add_child(body)
	var hoops := Node3D.new()
	hoops.name = "Hoops"
	for sy in [-1.0, 1.0]:
		var y: float = sy * HOOP_AT * length
		var w := HOOP_W * 0.5
		hoops.add_child(MeshKit.lathe_instance(PackedVector2Array([Vector2(br + HOOP_T, y + w), Vector2(br + HOOP_T, y - w),
			Vector2(br - 0.001, y - w), Vector2(br - 0.001, y + w), Vector2(br + HOOP_T, y + w)]), iron, 48))
	drum.add_child(hoops)
	var s := length * 0.5 + SKIN_OUT
	var ring_s := _ring_s(p)
	var head_mesh := WorldCommon.ringed_head(r, s, br, length * 0.5)
	var skin := Materials.head(p.get("top_head", "skin"))
	for end in [["Front", Basis()], ["Back", Basis(Vector3.RIGHT, PI)]]:
		var e := Node3D.new()
		e.name = end[0]
		e.transform = Transform3D(end[1], Vector3.ZERO)
		var head := MeshKit.instance(head_mesh, skin)
		head.name = end[0] + "Head"
		e.add_child(head)
		var ring := MeshKit.ring(r, WorldCommon.RING_TUBE, iron, 48)
		ring.position = Vector3(0, ring_s, 0)
		ring.name = end[0] + "Ring"
		e.add_child(ring)
		drum.add_child(e)
	var rope := MeshKit.instance(RopeLacing.zigzag(r, ring_s, r, -ring_s, pairs(p), ROPE_R), WorldCommon.rope())
	rope.name = "Rope"
	drum.add_child(rope)
	var radii: Array[float] = []
	var slope: Array[float] = []
	for sc in [-TaikoStand.CRADLE_AT * length, TaikoStand.CRADLE_AT * length]:
		radii.append(rope_depth(p, sc))
		slope.append((rope_depth(p, sc + 0.005) - rope_depth(p, sc - 0.005)) / 0.01)
	root.add_child(TaikoStand.build("naname", length, radii, c, slope))
	return root


## High: the body as `n` flat staves round a polygon whose corners are at `br`.
static func _staves(br: float, length: float, n: int) -> ArrayMesh:
	var quads := []
	var top := length * 0.5
	for i in n:
		var a0 := TAU * float(i) / float(n)
		var a1 := TAU * float(i + 1) / float(n)
		var am := (a0 + a1) * 0.5
		var nrm := Vector3(sin(am), 0, cos(am))
		var p0 := Vector3(br * sin(a0), 0, br * cos(a0))
		var p1 := Vector3(br * sin(a1), 0, br * cos(a1))
		quads.append([p0 + Vector3(0, top, 0), p1 + Vector3(0, top, 0), p1 - Vector3(0, top, 0), p0 - Vector3(0, top, 0), nrm, nrm, nrm, nrm])
	var m := MeshKit.quads_mesh(quads)
	m.set_meta("lathe_radius", br)
	return m


## High: a thin dark strip along each joint between staves.
static func _seams(br: float, length: float, n: int) -> ArrayMesh:
	var quads := []
	var top := length * 0.5 - 0.002
	var half := 0.0012 / br
	var rr := br + 0.0004
	for i in n:
		var a := TAU * float(i) / float(n)
		var nrm := Vector3(sin(a), 0, cos(a))
		var p0 := Vector3(rr * sin(a - half), 0, rr * cos(a - half))
		var p1 := Vector3(rr * sin(a + half), 0, rr * cos(a + half))
		quads.append([p0 + Vector3(0, top, 0), p1 + Vector3(0, top, 0), p1 - Vector3(0, top, 0), p0 - Vector3(0, top, 0), nrm, nrm, nrm, nrm])
	var m := MeshKit.quads_mesh(quads)
	m.set_meta("lathe_radius", rr)
	return m
