class_name RoomRules
## The rules that tie the room's settings to the rest of the kit, and where
## the room pieces are: in `items` while the walls are on, put away in
## `environment.room.hidden_pieces` while they are off.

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
	if path == "environment.room.enabled":
		set_walls(doc, room["enabled"])
	sync_trap_heights(doc)


## A hall fits round the stage, and the kit's spot stays inside the room.
static func enforce(doc: Dictionary) -> void:
	var env: Dictionary = doc["environment"]
	var room: Dictionary = env["room"]
	if env["mode"] == "stage":
		room["width"] = maxf(room["width"], env["stage"]["width"])
		room["length"] = maxf(room["length"], float(env["stage"]["depth"]) + AUDIENCE_FLOOR)
	room["from_back"] = minf(room["from_back"], room["length"])
	room["from_left"] = minf(room["from_left"], room["width"])


## Moves the room pieces into `items` (`on`) or out of them into
## `environment.room.hidden_pieces`, keeping their order.
static func set_walls(doc: Dictionary, on: bool) -> void:
	var room: Dictionary = doc["environment"]["room"]
	var hidden: Array = room.get("hidden_pieces", [])
	if on:
		doc["items"].append_array(hidden)
		room["hidden_pieces"] = []
		return
	var kept := []
	for it in doc["items"]:
		if RoomPieces.is_room_piece(it):
			hidden.append(it)
		else:
			kept.append(it)
	doc["items"] = kept
	room["hidden_pieces"] = hidden


## Puts each room piece where the walls being on or off says.
static func place_pieces(doc: Dictionary) -> void:
	set_walls(doc, RoomGeometry.enabled(doc["environment"]))


## Keeps every trap's `fit_height` at the ceiling's height above its base.
static func sync_trap_heights(doc: Dictionary) -> void:
	var trap := PartRegistry.get_type("bass_trap")
	if trap == null:
		return
	var fit := trap.param("fit_height")
	var env: Dictionary = doc["environment"]
	for it in doc["items"]:
		if it["type"] == trap.id and it["placement"]["kind"] == "corner":
			var h := float(env["room"]["height"]) - RoomPieces.base_height(env, it["placement"]["corner"])
			it["params"]["fit_height"] = clampf(h, fit.min_value, fit.max_value)
