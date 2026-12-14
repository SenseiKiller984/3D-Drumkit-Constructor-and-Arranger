class_name Cymbal
extends PartType
## A single cymbal of any kind, resting on a cymbal post felt at its origin.

const KINDS := [["ride", "Ride"], ["flat_ride", "Flat ride"], ["crash", "Crash"], ["crash_ride", "Crash/ride"], ["china", "China"], ["splash", "Splash"], ["bell", "Bell"], ["effect", "Effect"], ["swish", "Swish"]]
const WEIGHTS := [["paper_thin", "Paper thin"], ["thin", "Thin"], ["medium", "Medium"], ["heavy", "Heavy"]]
const KIND_NAMES := {"ride": "Ride", "flat_ride": "Flat ride", "crash": "Crash", "crash_ride": "Crash/ride", "china": "China", "splash": "Splash", "bell": "Bell", "effect": "Effect", "swish": "Swish"}


func _init() -> void:
	id = "cymbal"
	name = "Cymbal"
	category = "cymbals"
	subcategory = "Cymbals"
	description = "Ride, crash, china, splash, bell, effect or swish cymbal, 4–26 in."
	mounts_on = PackedStringArray([Socket.CYMBAL_POST])
	default_holder = "boom_cymbal_stand"
	params = [
		ParamDef.choice("kind", "Type", KINDS, "crash"),
		ParamDef.number("size", "Size", "in", 4, 26, 18, 1.0),
		ParamDef.choice("weight", "Weight", WEIGHTS, "medium"),
		ParamDef.choice("finish", "Finish", Materials.CYMBAL_FINISHES, "traditional").in_group("Finish"),
		ParamDef.boolean("rivets", "Rivets (sizzle)", false).in_group("Extras"),
		ParamDef.boolean("holes", "Holes", false).in_group("Extras"),
		ParamDef.boolean("inverted", "Mounted upside down", false).in_group("Extras"),
	]


## Height of the playing surface at radius rr for a cymbal built by CymbalMesh.
static func surface_height(prof: PackedVector2Array, rr: float, inverted: bool, weight: String) -> float:
	if inverted:
		return CymbalMesh.top_y(prof) - CymbalMesh.surface_y(prof, rr) + CymbalMesh.edge_thickness(weight)
	return CymbalMesh.surface_y(prof, rr)


func _profile(p: Dictionary) -> PackedVector2Array:
	return CymbalMesh.profile(p["kind"], p["size"], p["weight"])


func build(p: Dictionary) -> Node3D:
	return CymbalMesh.build(p["kind"], p["size"], p["weight"], p["finish"], {"rivets": p.get("rivets", false), "holes": p.get("holes", false), "inverted": p.get("inverted", false)})


func strike_points(p: Dictionary) -> Array[Dictionary]:
	var r := Units.to_m(p["size"], "in") * 0.5
	var y := surface_height(_profile(p), r * 0.75, p.get("inverted", false), p["weight"])
	return [{"id": "bow", "label": "Bow", "limb": "hand", "pos": Vector3(0, y, 0), "normal": Vector3.UP, "ring": r * 0.75}]


func collision_shapes(p: Dictionary) -> Array[Dictionary]:
	var r := Units.to_m(p["size"], "in") * 0.5
	var y := surface_height(_profile(p), r * 0.75, p.get("inverted", false), p["weight"])
	return [{"type": "cylinder", "center": Vector3(0, y, 0), "axis": Vector3.UP, "radius": r, "half_height": 0.015}]


func parts_label(p: Dictionary, display: String) -> String:
	var s := "%s cymbal %s" % [KIND_NAMES.get(p["kind"], "Crash"), Units.format_param(p["size"], "in", display)]
	if p.get("rivets", false):
		s += " with rivets"
	if p.get("holes", false):
		s += " with holes"
	return s
