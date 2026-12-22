class_name RoomRules
## The rules that tie the room's settings to the rest of the kit.

const PRACTICE := {
	"length": 4.5, "width": 3.5, "height": 2.6, "from_back": 1.2, "from_left": 1.75,
	"materials": {"floor": "wood_floor", "ceiling": "plasterboard", "front": "plasterboard",
			"back": "plasterboard", "left": "plasterboard", "right": "plasterboard"},
}
const HALL := {
	"length": 20.0, "width": 12.0, "height": 6.0, "from_back": 1.2, "from_left": 6.0,
	"materials": {"floor": "concrete", "ceiling": "plasterboard", "front": "painted_concrete",
			"back": "painted_concrete", "left": "painted_concrete", "right": "painted_concrete"},
}
## Metres of floor a hall keeps in front of the stage.
const AUDIENCE_FLOOR := 2.0


## The room a setting ("floor" or "stage") starts with: size, kit spot and
## materials.
static func defaults(mode: String) -> Dictionary:
	return (HALL if mode == "stage" else PRACTICE).duplicate(true)


## Brings `doc` into line after the setting at `path` was written.
static func after_setting(doc: Dictionary, path: String) -> void:
	var env: Dictionary = doc["environment"]
	var room: Dictionary = env["room"]
	if path == "environment.mode":
		room.merge(defaults(env["mode"]), true)
	elif path.begins_with("environment.stage.") and env["mode"] == "stage" and RoomGeometry.enabled(env):
		var stage: Dictionary = env["stage"]
		stage["width"] = minf(stage["width"], room["width"])
		stage["depth"] = minf(stage["depth"], float(room["length"]) - AUDIENCE_FLOOR)
	enforce(doc)


## A hall fits round the stage, and the kit's spot stays inside the room.
static func enforce(doc: Dictionary) -> void:
	var env: Dictionary = doc["environment"]
	var room: Dictionary = env["room"]
	if env["mode"] == "stage":
		room["width"] = maxf(room["width"], env["stage"]["width"])
		room["length"] = maxf(room["length"], float(env["stage"]["depth"]) + AUDIENCE_FLOOR)
	room["from_back"] = minf(room["from_back"], room["length"])
	room["from_left"] = minf(room["from_left"], room["width"])
