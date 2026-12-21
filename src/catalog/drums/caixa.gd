class_name Caixa
extends SnareDrum
## The caixa (caixa de guerra): samba's snare drum, its wires stretched across
## the top of the batter head, or under the bottom head like a snare drum's.

const WIRES := [["top", "On the batter head"], ["bottom", "Under the bottom head"]]


func _init() -> void:
	super()
	id = "caixa"
	name = "Caixa"
	subcategory = "World drums"
	description = "Samba snare (caixa de guerra) with its snare wires across the top of the batter head, or under the bottom head. Sizes 12–14 in, 4–8 in deep."
	params = [
		ParamDef.number("diameter", "Diameter", "in", 12, 14, 14).in_group("Size"),
		ParamDef.number("depth", "Depth", "in", 4, 8, 6).in_group("Size"),
		ParamDef.choice("shell", "Shell", DrumCommon.SHELL_MATERIALS, "aluminium"),
		ParamDef.choice("wires", "Snare wires", WIRES, "top"),
	]
	params.append_array(DrumCommon.finish_params("coated", "clear"))


func parts_label(p: Dictionary, display: String) -> String:
	return DrumCommon.label("Caixa", p, display)
