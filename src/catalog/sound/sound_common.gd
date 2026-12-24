class_name SoundCommon
## Shared settings of the Sound section's parts.


## What a piece plugs into and which of its inputs (group "Plugged in").
static func plug_params() -> Array[ParamDef]:
	return [
		ParamDef.ref("plug", "Plugged into", PackedStringArray(["stage_box", "mixing_console"])).in_group("Plugged in"),
		ParamDef.number("input", "Input", "count", 1, 64, 1, 1).in_group("Plugged in"),
	]
