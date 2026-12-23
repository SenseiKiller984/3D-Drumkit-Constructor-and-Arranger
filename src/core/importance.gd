class_name Importance
## How often each piece is played: the four values, their weights and where
## each type starts. An item's own "importance" key overrides the start; only
## playable pieces (those with strike points) have one.

const VALUES := ["every_bar", "often", "sometimes", "rarely"]
const LABELS := {"every_bar": "Every bar", "often": "Often", "sometimes": "Sometimes", "rarely": "Rarely"}
const WEIGHTS := {"every_bar": 4.0, "often": 2.0, "sometimes": 1.0, "rarely": 0.25}

## Type id -> starting value, one for every playable type. World, hand,
## marching and orchestral drums start at "often": in those setups they are
## the main instruments. The kick trigger pad has no strike points, so its
## pedal carries the value, as the kick drum's does. of() and starting() add
## the two rules that depend on the kit.
const STARTING := {
	"snare_drum": "every_bar", "hihat_cymbals": "every_bar", "hihat_stand": "every_bar",
	"kick_pedal": "every_bar", "hihat_pad": "every_bar",
	"ride_cymbal": "often", "crash_ride_cymbal": "often", "ride_pad": "often",
	"marching_snare": "often", "marching_tenors": "often", "marching_bass": "often",
	"nagado_daiko": "often", "shime_daiko": "often", "okedo_daiko": "often",
	"surdo": "often", "repinique": "often", "caixa": "often", "bodhran": "often",
	"talking_drum": "often", "cuica": "often", "tabor": "often", "bongos": "often",
	"conga": "often", "djembe": "often", "cajon": "often", "frame_drum": "often",
	"darbuka": "often", "timpani": "often", "concert_bass_drum": "often",
	"rack_tom": "sometimes", "floor_tom": "sometimes", "crash_cymbal": "sometimes",
	"side_snare": "sometimes", "gong_drum": "sometimes", "tube_toms": "sometimes",
	"roto_tom": "sometimes", "timbales": "sometimes", "cocktail_drum": "sometimes",
	"remote_hihat_pedal": "sometimes", "cymbal_pad": "sometimes", "mesh_pad": "sometimes",
	"splash_cymbal": "rarely", "china_cymbal": "rarely", "pang_cymbal": "rarely",
	"swish_cymbal": "rarely", "effect_cymbal": "rarely", "bell_cymbal": "rarely",
	"cup_chimes": "rarely", "crotales": "rarely", "cymbal_stack": "rarely",
	"spiral_stacker": "rarely", "clash_cymbals": "rarely", "gong": "rarely",
	"cowbell": "rarely", "jam_block": "rarely", "tambourine": "rarely",
	"bar_chimes": "rarely", "triangle": "rarely", "multi_pad": "rarely",
}

## Types of which only the first in the kit starts at its value; any more are
## spares or side pieces and start at "sometimes".
const _FIRST_ONLY := ["snare_drum", "hihat_cymbals"]

## type id -> whether it has strike points, worked out once per type.
static var _playable := {}


static func playable(type_id: String) -> bool:
	if not _playable.has(type_id):
		var t := PartRegistry.get_type(type_id)
		if t == null:
			return false
		_playable[type_id] = not t.strike_points(t.defaults()).is_empty()
	return _playable[type_id]


## Where item `it` of `doc` starts, "" for a piece that isn't playable. Two
## rules depend on the kit (arrangement tips design, "Starting values"; plan,
## Task 1): only the first snare drum and the first hi-hat cymbals in the
## item list start at "every_bar", and a mesh pad on a snare stand is the
## snare, so it starts there too.
static func starting(doc: Dictionary, it: Dictionary) -> String:
	var type_id: String = it["type"]
	if not playable(type_id):
		return ""
	if _FIRST_ONLY.has(type_id):
		for other in doc["items"]:
			if other["type"] == type_id:
				return STARTING[type_id] if other["id"] == it["id"] else "sometimes"
	if type_id == "mesh_pad" and it["placement"]["kind"] == "mount" \
			and KitDoc.find_item(doc, it["placement"]["parent"]).get("type", "") == "snare_stand":
		return "every_bar"
	return STARTING.get(type_id, "sometimes")


## The item's own valid "importance", else where it starts; "" for a piece
## that isn't playable.
static func of(doc: Dictionary, it: Dictionary) -> String:
	if not playable(it["type"]):
		return ""
	var own := clean(it.get("importance"))
	return own if own != "" else starting(doc, it)


## `v` when it is one of VALUES, else "".
static func clean(v: Variant) -> String:
	return v if typeof(v) == TYPE_STRING and VALUES.has(v) else ""
