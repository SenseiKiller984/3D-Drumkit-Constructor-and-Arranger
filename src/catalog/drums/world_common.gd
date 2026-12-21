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
