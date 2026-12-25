class_name PaWing
extends PartType
## A PA wing beside the stage, true to scale: a scaffold tower with a deck
## top, sized for speaker stacks. It stands in bays at most BAY on a side,
## each on four legs by the deck's leg rules (StageDecks), so its uprights
## stand at least every BAY along each side. Pieces stand on it. Local
## space: its centre on the ground, its width along X and depth along Z.

## Metres: the most a bay of the tower spans.
const BAY := 2.0


func _init() -> void:
	id = "pa_wing"
	name = "PA wing"
	category = "stage"
	subcategory = "Decks"
	description = "A scaffold tower with a deck top beside the stage, for speaker stacks."
	mounts_on = PackedStringArray(["floor"])
	in_footprint = false
	background = true
	on_ground = true
	params = [
		ParamDef.number("width", "Width", "m", 1.0, 4.0, 2.0).in_group("Size"),
		ParamDef.number("depth", "Depth", "m", 1.0, 4.0, 2.0).in_group("Size"),
		ParamDef.number("height", "Height", "m", 0.2, 2.0, 0.6).in_group("Size"),
		ParamDef.choice("top", "Top", StageCommon.TOPS, "black").in_group("Finish"),
	]


## The tower's bays under a `width` × `depth` top centred on the origin
## (XZ): as few equal bays each way as keep each at most BAY.
static func bays(width: float, depth: float) -> Array[Rect2]:
	var across := maxi(1, ceili(width / BAY - 1e-6))
	var back := maxi(1, ceili(depth / BAY - 1e-6))
	var s := Vector2(width / across, depth / back)
	var out: Array[Rect2] = []
	for i in across:
		for j in back:
			out.append(Rect2(-width * 0.5 + s.x * i, -depth * 0.5 + s.y * j, s.x, s.y))
	return out


## A wing from the catalog stands at the stage's height with the stage's top.
func defaults_in(doc: Dictionary) -> Dictionary:
	return StageCommon.stage_defaults(self, doc, ["height", "top"])


func build(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "PaWing"
	var w := float(p["width"])
	var d := float(p["depth"])
	var h := float(p["height"])
	var frame := StageCommon.aluminium()
	StageCommon.deck_top(root, Rect2(-w * 0.5, -d * 0.5, w, d), h, p["top"], frame)
	var all := bays(w, d)
	for i in all.size():
		var bay := Node3D.new()
		bay.name = "Bay%d" % i
		root.add_child(bay)
		StageCommon.legs(bay, all[i], h, 0.0, frame)
	return root


func parts_label(p: Dictionary, display: String) -> String:
	return "PA wing, %s × %s, %s high" % [Units.format_short(float(p["width"]), display),
		Units.format_short(float(p["depth"]), display), Units.format_short(float(p["height"]), display)]


## Each bay's legs and braces, as a deck's.
func parts_extras(p: Dictionary, display: String) -> PackedStringArray:
	var out := PackedStringArray()
	for bay in bays(float(p["width"]), float(p["depth"])):
		out.append_array(StageDecks.leg_rows(float(p["height"]), 0.0, bay.size, display))
	return out
