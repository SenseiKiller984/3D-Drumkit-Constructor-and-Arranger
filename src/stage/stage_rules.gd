class_name StageRules
## The rules for each stage setting's own stage settings
## (environment.stage, and room.saved.<setting>.stage while another setting
## is in use).

## The "built" marks a Built for you piece carries on its item.
const BUILT := ["stage", "riser", "canopy"]
## A first visit's stage, [width, depth] in metres: 8 × 6 m, or 24 × 20 ft.
const FIRST_SIZE := {"metric": [8.0, 6.0], "imperial": [7.3152, 6.096]}


## The stage a setting ("stage" or "outdoor") starts with on a first visit,
## with decks of `deck_set` ("metric" or "imperial"). Anything else is
## indoors. Outdoors the decks have phenolic tops and no skirt.
static func defaults(mode: String, deck_set: String) -> Dictionary:
	var outdoor := mode == "outdoor"
	var size: Array = FIRST_SIZE.get(deck_set, FIRST_SIZE["imperial"])
	return {
		"width": size[0], "depth": size[1], "height": 0.6, "build": "auto", "top": "phenolic" if outdoor else "black",
		"stairs": true, "ramp": false, "wings": false, "canopy": false, "skirt": not outdoor, "kept": [],
	}


## `raw` (a file's stage dict) made safe: each setting within its limits, and
## the setting's defaults for anything missing or bad. "kept" is left empty:
## KitFile cleans its pieces as it cleans the kit's.
static func clean(raw: Variant, mode: String, deck_set: String) -> Dictionary:
	var out := defaults(mode, deck_set)
	if typeof(raw) != TYPE_DICTIONARY:
		return out
	for k: String in out:
		var v: Variant = KitStore.coerce_setting("environment.stage." + k, raw.get(k))
		if v != null:
			out[k] = v
	return out
