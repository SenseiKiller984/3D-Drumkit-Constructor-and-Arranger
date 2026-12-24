class_name ShimeDaiko
extends PartType
## The shime-daiko: a small, high-pitched taiko whose two skin heads, each
## stretched over an iron ring much wider than the body, are laced together
## with rope or pulled by bolts. It sits in a tilting basket on a short
## tripod, leaning 30° toward the player with its head 55 cm up. A floor
## piece: the origin is on the floor under the stand's post.

const BODY := 0.78  # the body's radius, × the head's
const HEAD_Y := 0.55  # the top head's centre height
const LEAN := 30.0  # degrees from vertical toward the player
const SKIN_OUT := 0.005  # the skins stand this far past the body's ends
const WALL := 0.02
const ROPE_R := 0.004
const BOLT_OUT := 0.012  # bolts run this far outside the rings
const BASE_CM := 10.0
const SPREAD_CM := 45.0
const TENSION := [["rope", "Rope"], ["bolts", "Bolts"]]


func _init() -> void:
	id = "shime_daiko"
	name = "Shime-daiko"
	category = "drums"
	subcategory = "World drums"
	description = "Small high-pitched taiko: two heads wider than the body, laced together with rope or pulled by bolts, on a low angled stand. Heads 12–16 in."
	mounts_on = PackedStringArray(["floor"])
	params = [
		ParamDef.number("diameter", "Head diameter", "in", 12, 16, 14).in_group("Size"),
		ParamDef.number("depth", "Body depth", "in", 5, 7, 6).in_group("Size"),
		ParamDef.choice("tension", "Tension", TENSION, "rope"),
	]
	params.append_array(WorldCommon.skin_heads(DrumCommon.single_head_params("lacquer", "coated", "#2a1a14")))


func _r(p: Dictionary) -> float:
	return Units.to_m(p["diameter"], "in") * 0.5


func _h(p: Dictionary) -> float:
	return Units.to_m(p["depth"], "in")


## The drum's axis toward its top head: leaning 30° from vertical to the player.
func head_axis() -> Vector3:
	var a := deg_to_rad(LEAN)
	return Vector3(0, cos(a), sin(a))


## Rope pairs round the heads (and pairs − 2 bolts).
func pairs(p: Dictionary) -> int:
	return 10 if float(p["diameter"]) < 13.5 else 12


func _skin_y(p: Dictionary) -> float:
	return _h(p) * 0.5 + SKIN_OUT


## The drum's middle: the top head's centre at HEAD_Y, the bottom head over
## the stand's post.
func _origin(p: Dictionary) -> Vector3:
	var s := _skin_y(p)
	var ax := head_axis()
	return Vector3(0, HEAD_Y - ax.y * s, ax.z * (s + 0.001))


func strike_points(p: Dictionary) -> Array[Dictionary]:
	return [DrumCommon.strike("head", "Head", _origin(p) + head_axis() * _skin_y(p), head_axis(), _r(p) * 0.3, "hand", _r(p))]


func parts_label(p: Dictionary, display: String) -> String:
	return "Shime-daiko %s, %s" % [Units.size_label(float(p["diameter"]), float(p["depth"]), display), str(p.get("tension", "rope"))]


func build(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "ShimeDaiko"
	var r := _r(p)
	var h := _h(p)
	var s := _skin_y(p)
	var ring_y := s - WorldCommon.WRAP
	var body_r := BODY * r
	var high := Detail.high()
	var finish: String = p.get("hardware", "chrome")
	var drum := Node3D.new()
	drum.name = "Drum"
	drum.transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(LEAN)), _origin(p))
	root.add_child(drum)
	var prof := MeshKit.rounded_outline(body_r - WALL, body_r, -h * 0.5, h * 0.5, 0.003) if high \
		else PackedVector2Array([Vector2(body_r, h * 0.5), Vector2(body_r, -h * 0.5), Vector2(body_r - WALL, -h * 0.5), Vector2(body_r - WALL, h * 0.5), Vector2(body_r, h * 0.5)])
	var body := MeshKit.lathe_instance(prof, Materials.drum(p.get("finish", "lacquer"), DrumCommon.color_of(p)), 48, "length")
	body.name = "Body"
	drum.add_child(body)
	var head_mesh := WorldCommon.ringed_head(r, s, body_r, h * 0.5)
	var skin := Materials.head(p.get("top_head", "skin"))
	var iron := WorldCommon.iron()
	for end in [["Top", Basis()], ["Bottom", Basis(Vector3.RIGHT, PI)]]:
		var e := Node3D.new()
		e.name = end[0]
		e.transform = Transform3D(end[1], Vector3.ZERO)
		var head := MeshKit.instance(head_mesh, skin)
		head.name = end[0] + "Head"
		e.add_child(head)
		var ring := MeshKit.ring(r, WorldCommon.RING_TUBE, iron, 48)
		ring.position = Vector3(0, ring_y, 0)
		ring.name = end[0] + "Ring"
		e.add_child(ring)
		drum.add_child(e)
	if p.get("tension", "rope") == "bolts":
		drum.add_child(_bolts(r, ring_y, pairs(p) - 2, Materials.hardware(finish), high))
	else:
		var rope := MeshKit.instance(RopeLacing.zigzag(r, ring_y, r, -ring_y, pairs(p), ROPE_R), WorldCommon.rope())
		rope.name = "Rope"
		drum.add_child(rope)
		var binding := Node3D.new()
		binding.name = "Binding"
		var legs_r := r * cos(PI / (2.0 * pairs(p)))
		for y in ([-0.009, 0.0, 0.009] if high else [0.0]):
			var b := MeshKit.ring(legs_r + 2.0 * ROPE_R, ROPE_R, WorldCommon.rope(), 48)
			b.position = Vector3(0, y, 0)
			binding.add_child(b)
		drum.add_child(binding)
	root.add_child(_stand(p, finish))
	return root


## `count` bolts between the rings, BOLT_OUT outside them, each through a tab
## on each ring with a nut beyond it (a hex nut on a washer in High).
func _bolts(r: float, ring_y: float, count: int, hw: Material, high: bool) -> Node3D:
	var bolts := Node3D.new()
	bolts.name = "Bolts"
	var out := r + BOLT_OUT
	for i in count:
		var a := TAU * (float(i) + 0.5) / float(count)
		var dir := Vector3(sin(a), 0, cos(a))
		var bolt := Node3D.new()
		bolt.name = "Bolt"
		bolt.add_child(MeshKit.tube(dir * out + Vector3(0, -ring_y - 0.012, 0), dir * out + Vector3(0, ring_y + 0.012, 0), 0.004, hw, 8))
		for sy in [-1.0, 1.0]:
			var tab := MeshKit.box(Vector3(0.014, 0.005, 0.014), hw)
			tab.transform = Transform3D(Basis(dir, Vector3.UP, dir.cross(Vector3.UP)), dir * (r + 0.011) + Vector3(0, sy * ring_y, 0))
			bolt.add_child(tab)
			var nut := MeshKit.cylinder(0.007, 0.006, hw, 6)
			nut.position = dir * out + Vector3(0, sy * (ring_y + 0.0055 + (0.0015 if high else 0.0)), 0)
			bolt.add_child(nut)
			if high:
				var washer := MeshKit.cylinder(0.0085, 0.0015, hw, 24)
				washer.position = dir * out + Vector3(0, sy * (ring_y + 0.00325), 0)
				bolt.add_child(Detail.tiny(washer))
		bolts.add_child(bolt)
	return bolts


## A short tripod, tubes up to a tilt joint, and a snare-stand basket whose
## hoop plane meets the bottom head.
func _stand(p: Dictionary, finish: String) -> Node3D:
	var stand := Node3D.new()
	stand.name = "Stand"
	var top := _origin(p) - head_axis() * (_skin_y(p) + 0.001)
	var joint := top - Vector3(0, SnareStand.BASKET_RISE, 0)
	var base := Units.to_m(BASE_CM, "cm")
	stand.add_child(StandKit.tripod(SPREAD_CM, BASE_CM, finish))
	var tubes := StandKit.telescoping((joint.y - 0.005 - base) * 100.0, finish, 2)
	tubes.position = Vector3(0, base, 0)
	stand.add_child(tubes)
	SnareStand.add_basket(stand, joint, head_axis(), float(p["diameter"]), finish)
	return stand
