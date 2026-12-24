class_name TalkingDrum
extends PartType
## The West African talking drum (dundun): a wooden hourglass with a skin head
## on a cane hoop at each end, the two laced to each other by many leather
## cords. It lies on its side in a cradle on a percussion post, heads facing
## left and right. Called a tama up to 12 in long, a dondo from 12.5 in.

const WAIST := 0.55  # the waist radius, as a share of the head radius
const HOOP_TUBE := 0.004
const CORD_R := 0.0012
const DONDO_FROM := 12.5  # in


func _init() -> void:
	id = "talking_drum"
	name = "Talking drum"
	category = "drums"
	subcategory = "World drums"
	description = "West African hourglass drum (dundun): two heads laced to each other with many leather cords; a small tama or a large dondo by size. Heads 4–8 in, 9–16 in long."
	mounts_on = PackedStringArray([Socket.PERCUSSION_POST])
	default_holder = "percussion_stand"
	holder_params = {"height": 80.0}
	params = [
		ParamDef.number("diameter", "Head diameter", "in", 4, 8, 5).in_group("Size"),
		ParamDef.number("length", "Length", "in", 9, 16, 10).in_group("Size"),
	]
	params.append_array(WorldCommon.skin_heads(DrumCommon.single_head_params("wood_natural", "coated", "#8a5a2e")))


func _r(p: Dictionary) -> float:
	return Units.to_m(p["diameter"], "in") * 0.5


func _l(p: Dictionary) -> float:
	return Units.to_m(p["length"], "in")


## "tama" up to 12 in long, "dondo" from 12.5 in.
func kind(p: Dictionary) -> String:
	return "tama" if float(p["length"]) < DONDO_FROM else "dondo"


## Cords from hoop to hoop: one pair per 12 mm of the hoop, at least 16.
func cord_pairs(p: Dictionary) -> int:
	return maxi(16, roundi(TAU * _r(p) / 0.012))


func centre_y(p: Dictionary) -> float:
	return WorldCommon.cradle_centre_y(WAIST * _r(p))


func strike_points(p: Dictionary) -> Array[Dictionary]:
	var x := _l(p) * 0.5 + HOOP_TUBE
	var cy := centre_y(p)
	var ring := _r(p) * 0.3
	return [
		DrumCommon.strike("right_head", "Right head", Vector3(x, cy, 0), Vector3.RIGHT, ring, "hand", _r(p)),
		DrumCommon.strike("left_head", "Left head", Vector3(-x, cy, 0), Vector3.LEFT, ring, "hand", _r(p)),
	]


func parts_label(p: Dictionary, display: String) -> String:
	return "Talking drum (%s) %s" % [kind(p), Units.size_label(float(p["diameter"]), float(p["length"]), display)]


func build(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "TalkingDrum"
	var r := _r(p)
	var half := _l(p) * 0.5
	var head_y := half + HOOP_TUBE
	var high := Detail.high()
	var wood := Materials.drum(p.get("finish", "wood_natural"), DrumCommon.color_of(p))
	var skin := Materials.head(p.get("top_head", "skin"))
	# The drum in its own frame, axis +Y, turned so that +Y points +X.
	var drum := Node3D.new()
	drum.name = "Drum"
	drum.transform = Transform3D(Basis(Vector3.BACK, -PI * 0.5), Vector3(0, centre_y(p), 0))
	var body := MeshKit.lathe_instance(_body_profile(r, half, high), wood, 48, "length")
	body.name = "Body"
	drum.add_child(body)
	for side in [1.0, -1.0]:
		var head := Node3D.new()
		head.name = "RightHead" if side > 0 else "LeftHead"
		var disc := PackedVector2Array([Vector2(0, head_y), Vector2(r - 0.001, head_y)])
		if side < 0:
			disc = PackedVector2Array([Vector2(r - 0.001, -head_y), Vector2(0, -head_y)])
		head.add_child(MeshKit.lathe_instance(disc, skin, 48))
		var hoop := MeshKit.ring(r, HOOP_TUBE, WorldCommon.leather() if high else wood, 48)
		hoop.position = Vector3(0, side * head_y, 0)
		head.add_child(hoop)
		drum.add_child(head)
	var cords := MeshKit.instance(RopeLacing.zigzag(r, head_y, r, -head_y, cord_pairs(p), CORD_R), WorldCommon.leather())
	cords.name = "Cords"
	drum.add_child(cords)
	root.add_child(drum)
	WorldCommon.add_cradle(root, WAIST * r, Vector3.RIGHT, p.get("hardware", "chrome"))
	return root


## The outside of the hourglass, top end to bottom end: r − 4 mm at the ends,
## WAIST × r at the middle, the radius growing with the square of the
## distance from the middle. High rounds a small lip at each end.
static func _body_profile(r: float, half: float, high: bool) -> PackedVector2Array:
	var end_r := r - HOOP_TUBE
	var waist := WAIST * r
	var steps := 16 if high else 8
	var prof := PackedVector2Array()
	if high:
		prof.append(Vector2(end_r - 0.003, half))
	for i in range(steps, -steps - 1, -1):
		var t := float(i) / float(steps)
		prof.append(Vector2(waist + (end_r - waist) * t * t, half * t))
	if high:
		prof.append(Vector2(end_r - 0.003, -half))
	return prof
