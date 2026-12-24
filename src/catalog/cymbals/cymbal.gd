class_name Cymbal
extends PartType
## A single cymbal, one catalog entry per type (crash, splash, crash/ride,
## ride, china, pang, swish, effect, bell), resting on a cymbal post felt at
## its origin. All draw through CymbalMesh.

const WEIGHTS := [["paper_thin", "Paper thin"], ["thin", "Thin"], ["medium", "Medium"], ["heavy", "Heavy"]]
const HOLES := [["none", "None"], ["o_zone", "O-Zone"], ["trash", "Trash"], ["perforated", "Perforated"]]
const HOLE_WORDS := {"o_zone": "O-Zone holes", "trash": "trash holes", "perforated": "perforations"}
const SINGLES := ["crash_cymbal", "splash_cymbal", "crash_ride_cymbal", "ride_cymbal", "china_cymbal", "pang_cymbal", "swish_cymbal", "effect_cymbal", "bell_cymbal"]
## Per type: name, subcategory, description, size range and default, the
## CymbalMesh shape (or, with a Type setting, the shape of each type), the
## Type options with a name for each, default holes, and whether it comes in
## low volume.
const CONFIGS := {
	"crash_cymbal": {"name": "Crash cymbal", "sub": "Crashes & splashes", "size": [8, 24, 18], "shape": "crash", "low_volume": true,
		"description": "Crash cymbal for accents, 8–24 in."},
	"splash_cymbal": {"name": "Splash cymbal", "sub": "Crashes & splashes", "size": [4, 14, 10], "shape": "splash", "low_volume": true,
		"description": "Small, fast crash, 4–14 in."},
	"crash_ride_cymbal": {"name": "Crash/ride cymbal", "sub": "Crashes & splashes", "size": [16, 24, 20], "shape": "crash_ride", "low_volume": true,
		"description": "Cymbal that rides and crashes, 16–24 in."},
	"ride_cymbal": {"name": "Ride cymbal", "sub": "Rides", "size": [16, 26, 20], "low_volume": true,
		"kinds": [["standard", "Standard", "ride", "Ride cymbal"], ["flat", "Flat", "flat_ride", "Flat ride cymbal"], ["mega_bell", "Mega-bell", "mega_ride", "Mega-bell ride cymbal"]],
		"description": "Ride cymbal, 16–26 in: standard, flat or mega-bell. A sizzle ride is one with rivets."},
	"china_cymbal": {"name": "China cymbal", "sub": "Chinas & effects", "size": [6, 26, 18], "shape": "china", "low_volume": true,
		"description": "Trashy cymbal with an upturned edge and a squared bell, 6–26 in."},
	"pang_cymbal": {"name": "Pang cymbal", "sub": "Chinas & effects", "size": [12, 22, 18], "shape": "pang",
		"description": "China-like cymbal with a gentler, narrower upturned edge and a rounder bell, 12–22 in."},
	"swish_cymbal": {"name": "Swish cymbal", "sub": "Chinas & effects", "size": [14, 24, 20], "shape": "swish", "rivets": true,
		"description": "Big china-type cymbal with rivets (swish knocker), 14–24 in."},
	"effect_cymbal": {"name": "Effect cymbal", "sub": "Chinas & effects", "size": [6, 22, 16], "shape": "effect", "holes": "trash",
		"description": "Cymbal with holes: O-Zone, trash or perforated, 6–22 in."},
	"bell_cymbal": {"name": "Bell cymbal", "sub": "Bells & chimes", "size": [4, 12, 8],
		"kinds": [["bell", "Bell", "bell", "Bell cymbal"], ["zil_bel", "Zil-Bel", "zil_bel", "Zil-Bel"], ["ice_bell", "Ice bell", "ice_bell", "Ice bell"]],
		"description": "Bell cymbal, 4–12 in: bell, Zil-Bel or ice bell."},
}
## The single "Cymbal" of kit files before version 2: its kind -> [type id, params].
const FROM_KIND := {
	"crash": ["crash_cymbal", {}],
	"splash": ["splash_cymbal", {}],
	"crash_ride": ["crash_ride_cymbal", {}],
	"ride": ["ride_cymbal", {"kind": "standard"}],
	"flat_ride": ["ride_cymbal", {"kind": "flat"}],
	"china": ["china_cymbal", {}],
	"swish": ["swish_cymbal", {}],
	"bell": ["bell_cymbal", {"kind": "bell"}],
	"effect": ["effect_cymbal", {}],
}


func _init(type_id: String = "crash_cymbal") -> void:
	var c: Dictionary = CONFIGS[type_id]
	id = type_id
	name = c["name"]
	category = "cymbals"
	subcategory = c["sub"]
	description = c["description"]
	mounts_on = PackedStringArray([Socket.CYMBAL_POST])
	default_holder = "boom_cymbal_stand"
	var size: Array = c["size"]
	params = []
	if c.has("kinds"):
		var opts: Array = c["kinds"].map(func(k): return [k[0], k[1]])
		params.append(ParamDef.choice("kind", "Type", opts, opts[0][0]))
	params.append_array([
		ParamDef.number("size", "Size", "in", size[0], size[1], size[2], 1.0),
		ParamDef.choice("weight", "Weight", WEIGHTS, "medium"),
		ParamDef.choice("finish", "Finish", Materials.CYMBAL_FINISHES, "traditional").in_group("Finish"),
		ParamDef.choice("holes", "Holes", HOLES, c.get("holes", "none")).in_group("Extras"),
	])
	if c.get("low_volume", false):
		params.append(ParamDef.boolean("low_volume", "Low volume", false).in_group("Extras"))
	params.append_array([
		ParamDef.boolean("rivets", "Rivets (sizzle)", c.get("rivets", false)).in_group("Extras"),
		ParamDef.boolean("jingles", "Jingles", false).in_group("Extras"),
		ParamDef.boolean("chain", "Chain sizzler", false).in_group("Extras"),
		ParamDef.boolean("inverted", "Mounted upside down", false).in_group("Extras"),
	])


## True for the single cymbals (the entries this class makes).
static func is_single(type_id: String) -> bool:
	return CONFIGS.has(type_id)


## The CymbalMesh shape a single cymbal of `type_id` with params `p` is drawn with.
static func mesh_kind(type_id: String, p: Dictionary) -> String:
	var c: Dictionary = CONFIGS[type_id]
	if c.has("kinds"):
		for k in c["kinds"]:
			if k[0] == p.get("kind", ""):
				return k[2]
		return c["kinds"][0][2]
	return c["shape"]


## [type id, params] for a cymbal of the old single entry's `kind`, with `extra`
## params on top (as the starter kits and old kit files describe cymbals).
static func from_kind(kind: String, extra: Dictionary = {}) -> Array:
	var f: Array = FROM_KIND.get(kind, FROM_KIND["crash"])
	return [f[0], (f[1] as Dictionary).merged(extra, true)]


## Height of the playing surface at radius rr for a cymbal built by CymbalMesh.
static func surface_height(prof: PackedVector2Array, rr: float, inverted: bool, weight: String) -> float:
	if inverted:
		return CymbalMesh.top_y(prof) - CymbalMesh.surface_y(prof, rr) + CymbalMesh.edge_thickness(weight)
	return CymbalMesh.surface_y(prof, rr)


func _profile(p: Dictionary) -> PackedVector2Array:
	return CymbalMesh.profile(mesh_kind(id, p), p["size"], p["weight"])


func build(p: Dictionary) -> Node3D:
	return CymbalMesh.build(mesh_kind(id, p), p["size"], p["weight"], p["finish"], {
		"rivets": p.get("rivets", false),
		"holes": p.get("holes", "none"),
		"low_volume": p.get("low_volume", false),
		"jingles": p.get("jingles", false),
		"chain": p.get("chain", false),
		"inverted": p.get("inverted", false),
	})


func strike_points(p: Dictionary) -> Array[Dictionary]:
	var r := Units.to_m(p["size"], "in") * 0.5
	var y := surface_height(_profile(p), r * 0.75, p.get("inverted", false), p["weight"])
	return [{"id": "bow", "label": "Bow", "limb": "hand", "pos": Vector3(0, y, 0), "normal": Vector3.UP, "ring": r * 0.75, "radius": r}]


## "Crash cymbal 18 in, low volume, with O-Zone holes and rivets".
func parts_label(p: Dictionary, display: String) -> String:
	var title: String = name
	var c: Dictionary = CONFIGS[id]
	if c.has("kinds"):
		for k in c["kinds"]:
			if k[0] == p.get("kind", ""):
				title = k[3]
	var s := "%s %s" % [title, Units.format_param(p["size"], "in", display)]
	return s + Cymbal.extras_text(p.get("low_volume", false), features_of(p))


## The extras named in a label, in order.
func features_of(p: Dictionary) -> Array[String]:
	var out: Array[String] = []
	if HOLE_WORDS.has(p.get("holes", "none")):
		out.append(HOLE_WORDS[p["holes"]])
	if p.get("rivets", false):
		out.append("rivets")
	if p.get("jingles", false):
		out.append("jingles")
	if p.get("chain", false):
		out.append("a chain sizzler")
	return out


## A label's tail: ", low volume" and " with " the features, as in
## "Crash cymbal 18 in, low volume, with O-Zone holes and rivets".
static func extras_text(low_volume: bool, features: Array[String]) -> String:
	var s := ""
	if low_volume:
		s += ", low volume" + ("," if not features.is_empty() else "")
	if not features.is_empty():
		s += " with " + listed(features)
	return s


## "a", "a and b", "a, b and c".
static func listed(words: Array[String]) -> String:
	if words.size() <= 1:
		return "".join(words)
	return ", ".join(words.slice(0, words.size() - 1)) + " and " + words[words.size() - 1]
