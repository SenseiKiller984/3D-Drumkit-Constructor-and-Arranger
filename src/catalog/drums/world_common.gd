class_name WorldCommon
## Shared parameters and materials for the world drums: natural skin heads,
## rope, leather and iron.

const SKIN_HEADS := [["skin", "Natural skin"], ["coated", "Coated"], ["clear", "Clear"], ["black", "Black"]]
const ROPE_COLOR := Color(0.85, 0.8, 0.65)
const LEATHER_COLOR := Color8(105, 66, 38)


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
