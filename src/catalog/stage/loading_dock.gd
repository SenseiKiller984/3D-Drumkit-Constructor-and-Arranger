class_name LoadingDock
extends PartType
## A loading dock, true to scale: a deck top at truck-bed height on legs
## as a deck's (StageDecks' leg rules), and an aluminium dock plate
## PLATE_DEPTH deep along its far edge, to bridge to the truck. Pieces stand
## on it. Local space: its centre on the ground, the edge that meets the
## stage at +Z, the far edge and its plate toward -Z, its width along X.

## Metres: how far the dock plate reaches past the far edge, and its thickness.
const PLATE_DEPTH := 0.6
const PLATE := 0.012
## The dock's top.
const TOP := "phenolic"


func _init() -> void:
	id = "loading_dock"
	name = "Loading dock"
	category = "stage"
	subcategory = "Decks"
	description = "A platform at truck-bed height on its own legs, with a dock plate to the truck."
	mounts_on = PackedStringArray(["floor"])
	in_footprint = false
	background = true
	on_ground = true
	params = [
		ParamDef.number("width", "Width", "m", 2.0, 4.0, 2.4).in_group("Size"),
		ParamDef.number("depth", "Depth", "m", 1.0, 3.0, 2.0).in_group("Size"),
		ParamDef.number("height", "Height", "m", 0.9, 1.6, 1.2).in_group("Size"),
	]


func build(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "LoadingDock"
	var w := float(p["width"])
	var d := float(p["depth"])
	var h := float(p["height"])
	var rect := Rect2(-w * 0.5, -d * 0.5, w, d)
	var frame := StageCommon.aluminium()
	StageCommon.deck_top(root, rect, h, TOP, frame)
	StageCommon.legs(root, rect, h, 0.0, frame)
	var plate := MeshKit.box(Vector3(w, PLATE, PLATE_DEPTH), frame)
	plate.name = "DockPlate"
	plate.position = Vector3(0, h - PLATE * 0.5, -d * 0.5 - PLATE_DEPTH * 0.5)
	root.add_child(plate)
	return root


func parts_label(p: Dictionary, display: String) -> String:
	return "Loading dock, %s × %s, %s high" % [Units.format_short(float(p["width"]), display),
		Units.format_short(float(p["depth"]), display), Units.format_short(float(p["height"]), display)]


func parts_extras(p: Dictionary, display: String) -> PackedStringArray:
	return StageDecks.leg_rows(float(p["height"]), 0.0, Vector2(float(p["width"]), float(p["depth"])), display)
