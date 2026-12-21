class_name WorldCommon
## Shared parameters and materials for the world drums: natural skin heads,
## rope, leather and iron.

const SKIN_HEADS := [["skin", "Natural skin"], ["coated", "Coated"], ["clear", "Clear"], ["black", "Black"]]
const ROPE_COLOR := Color(0.85, 0.8, 0.65)
const LEATHER_COLOR := Color8(105, 66, 38)
const RING_TUBE := 0.006  # an iron head ring's tube
const WRAP := 0.007  # a skin wrapped round that ring: its ring's centre is this far under the skin


## Gives every top_head / bottom_head choice in `defs` the skin head options,
## defaulting to `default_kind`. Returns `defs`.
static func skin_heads(defs: Array[ParamDef], default_kind := "skin") -> Array[ParamDef]:
	for d in defs:
		if d.kind == "enum" and (d.key == "top_head" or d.key == "bottom_head"):
			d.options = SKIN_HEADS
			d.default_value = default_kind
	return defs


## Natural rope or cord; braided in High.
static func rope() -> Material:
	if Detail.high():
		return Pbr.surface("rope", ROPE_COLOR)
	return Materials.plastic(ROPE_COLOR, 0.9)


## Brown leather (straps, tugs, handles).
static func leather() -> Material:
	return Materials.plastic(LEATHER_COLOR, 0.7)


## Black iron (taiko handles, tacks on dark drums).
static func iron() -> Material:
	return Materials.hardware("black")


## A skin head over an iron ring of radius `r` whose centre is WRAP under the
## skin at `skin_y`: flat across, round the ring's outside, and back under
## the skin to `body_r`, where it meets the body's end at `body_y`. Faces +Y;
## turn it about X for a head facing -Y.
static func ringed_head(r: float, skin_y: float, body_r: float, body_y: float) -> Mesh:
	var steps := 8 if Detail.high() else 4
	var c := Vector2(r, skin_y - WRAP)
	var prof := PackedVector2Array([Vector2(0, skin_y)])
	for i in steps + 1:
		var a := deg_to_rad(90.0 - 210.0 * float(i) / float(steps))
		prof.append(c + Vector2(cos(a), sin(a)) * WRAP)
	prof.append(Vector2(r - WRAP - 0.001, skin_y - 0.0015))
	prof.append(Vector2(body_r, skin_y - 0.0015))
	prof.append(Vector2(body_r - 0.004, body_y))
	return MeshKit.lathe(prof, 48, "length")


# --- percussion cradle --------------------------------------------------------

const CRADLE_RISE := 0.04  # from the clamp's top to the bottom of the U saddle


## Height above a percussion post's top of the axis of a drum whose surface
## lies `saddle_r` from its axis where the cradle holds it.
static func cradle_centre_y(saddle_r: float) -> float:
	return PercussionAccessory.CLAMP_TOP + CRADLE_RISE + saddle_r + 0.006


## A cradle on a percussion post, holding a drum whose axis runs along
## `along` (horizontal) through (0, cradle_centre_y(saddle_r), 0): the clamp
## block with its wing bolt, a short post, and a rubber-lined U saddle of
## radius saddle_r + 0.006 under the drum, across its axis. High adds a
## leather strap over the top. Node "Cradle".
static func add_cradle(root: Node3D, saddle_r: float, along: Vector3, finish: String) -> void:
	var c := Node3D.new()
	c.name = "Cradle"
	var hw := Materials.hardware(finish)
	var high := Detail.high()
	var top := PercussionAccessory.CLAMP_TOP
	var block_size := Vector3(0.035, 0.035, 0.035)
	var block := MeshKit.instance(MeshKit.rounded_box(block_size, 0.003), hw) if high else MeshKit.box(block_size, hw)
	block.position = Vector3(0, top - 0.0175, 0)
	c.add_child(block)
	c.add_child(StandKit.wing_bolt(finish, Vector3(0.0175, top - 0.0175, 0), Vector3.RIGHT))
	c.add_child(MeshKit.tube(Vector3(0, top - 0.005, 0), Vector3(0, top + CRADLE_RISE, 0), 0.006, hw, 10 if high else 8))
	var centre := Vector3(0, cradle_centre_y(saddle_r), 0)
	var across := Vector3.UP.cross(along.normalized()).normalized()
	var big := saddle_r + 0.006
	var steps := 16 if high else 8
	var saddle := Node3D.new()
	saddle.name = "Saddle"
	saddle.add_child(MeshKit.instance(MeshKit.tube_path(_arc(centre, across, big, -PI * 0.5, PI * 0.5, steps), 0.004, 8 if high else 6), hw))
	# The rubber lining: its inner edge touches the drum.
	saddle.add_child(MeshKit.instance(MeshKit.tube_path(_arc(centre, across, big - 0.004, -PI * 0.5, PI * 0.5, steps), 0.002, 6 if high else 4), Materials.rubber()))
	c.add_child(saddle)
	if high:
		var strap := MeshKit.instance(MeshKit.tube_path(_arc(centre, across, saddle_r + 0.0018, PI * 0.5, PI * 1.5, 24), 0.0018, 6), leather())
		strap.name = "Strap"
		c.add_child(strap)
	root.add_child(c)


## Points round `centre` at radius `rad` in the plane of `across` and up, from
## angle a0 to a1 (0 straight down, +PI/2 toward +across).
static func _arc(centre: Vector3, across: Vector3, rad: float, a0: float, a1: float, steps: int) -> PackedVector3Array:
	var pts := PackedVector3Array()
	for i in steps + 1:
		var t := lerpf(a0, a1, float(i) / float(steps))
		pts.append(centre + (across * sin(t) - Vector3.UP * cos(t)) * rad)
	return pts
