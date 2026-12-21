class_name Repinique
extends MarchingSnare
## The repinique (repique): samba's lead drum, built like a marching snare,
## with tall hoops, tube lugs and a metal shell, but no snares. It sits in a
## snare stand's basket by its tall bottom hoop.


func _init() -> void:
	super()
	id = "repinique"
	name = "Repinique"
	subcategory = "World drums"
	description = "Samba repique (repinique): a tall, high-tension metal drum with many lugs, played on a snare stand. Sizes 10–12 in, 10–14 in deep."
	holder_params = {"height": 45.0, "basket": 12.0}
	params = [
		ParamDef.number("diameter", "Diameter", "in", 10, 12, 12).in_group("Size"),
		ParamDef.number("depth", "Depth", "in", 10, 14, 12).in_group("Size"),
		ParamDef.choice("shell", "Shell", DrumCommon.SHELL_MATERIALS, "aluminium"),
	]
	params.append_array(DrumCommon.finish_params("clear", "clear", "Batter head", "Bottom head"))


func has_snares() -> bool:
	return false


func parts_label(p: Dictionary, display: String) -> String:
	return DrumCommon.label("Repinique", p, display)
