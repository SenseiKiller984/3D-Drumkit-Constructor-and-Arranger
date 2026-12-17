class_name SideSnare
extends SnareDrum
## A side snare: a small second snare beside the main one, drawn like a snare
## and sitting in a basket the same way. The parts list names it by its size.


func _init() -> void:
	super()
	id = "side_snare"
	name = "Side snare"
	subcategory = "Snares"
	description = "Small second snare beside the main one: a sopranino, popcorn or piccolo snare. Sizes 8–14 in, 3–6 in deep."
	holder_params = {"basket": 10.0}
	params = [
		ParamDef.number("diameter", "Diameter", "in", 8, 14, 10).in_group("Size"),
		ParamDef.number("depth", "Depth", "in", 3, 6, 5).in_group("Size"),
		ParamDef.choice("shell", "Shell", DrumCommon.SHELL_MATERIALS, "wood"),
	]
	params.append_array(DrumCommon.finish_params("coated", "clear"))


## What drummers call a side snare of this diameter (in).
static func size_name(diameter_in: float) -> String:
	if diameter_in <= 10.0:
		return "Sopranino"
	if diameter_in <= 12.0:
		return "Popcorn"
	return "Piccolo"


func parts_label(p: Dictionary, display: String) -> String:
	return DrumCommon.label(size_name(float(p.get("diameter", 10.0))) + " snare", p, display)
