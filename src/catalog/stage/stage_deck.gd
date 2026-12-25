class_name StageDeck
extends PartType
## A stage deck, true to scale: a birch top in an aluminium frame on four
## legs cut to its height, braced by the leg rules (StageDecks). It stands on
## the ground (on_ground): its top is at its own `height`, and its legs reach
## down to `base`, which the app keeps (a riser deck stands on the stage's
## decks). Local space: the deck's centre on the ground, its size along X × Z.


func _init() -> void:
	id = "stage_deck"
	name = "Stage deck"
	category = "stage"
	subcategory = "Decks"
	description = "Aluminium frame with a 21 mm birch top. Rated 750 kg/m²."
	mounts_on = PackedStringArray(["floor"])
	in_footprint = false
	background = true
	on_ground = true
	var sizes := []
	for k in StageDecks.SIZES:
		sizes.append([k, StageDecks.SIZES[k]["label"]])
	params = [
		ParamDef.choice("size", "Size", sizes, "2x1").in_group("Size"),
		# Its top above the ground: up to a 0.8 m riser on a 2 m stage.
		ParamDef.number("height", "Height", "m", 0.2, 2.8, 0.6).in_group("Size"),
		ParamDef.choice("top", "Top", StageCommon.TOPS, "black").in_group("Finish"),
		# What it stands on: up to the highest deck less a deck's frame.
		ParamDef.number("base", "Base", "m", 0.0, 2.7, 0.0).hidden_from_ui(),
	]


## A deck from the catalog is the full deck of the kit's deck set, at the
## stage's height with the stage's top.
func defaults_in(doc: Dictionary) -> Dictionary:
	var p := defaults()
	var env: Dictionary = doc.get("environment", {})
	var stage: Dictionary = env.get("stage", {})
	p["size"] = StageDecks.full(str(env.get("deck_set", "")))
	p["top"] = stage.get("top", p["top"])
	p["height"] = stage.get("height", p["height"])
	return ParamDef.sanitize(params, p, false)


func build(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "StageDeck"
	var size := StageDecks.size_of(p["size"])
	var rect := Rect2(-size * 0.5, size)
	var frame := StageCommon.aluminium()
	StageCommon.deck_top(root, rect, float(p["height"]), p["top"], frame)
	StageCommon.legs(root, rect, float(p["height"]), float(p["base"]), frame)
	return root


func parts_label(p: Dictionary, _display: String) -> String:
	return "Stage deck, %s, %s top" % [StageDecks.SIZES[p["size"]]["label"], StageCommon.TOP_NAMES[p["top"]]]


func parts_extras(p: Dictionary, display: String) -> PackedStringArray:
	return StageDecks.leg_rows(float(p["height"]), float(p["base"]), StageDecks.size_of(p["size"]), display)
