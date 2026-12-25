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
## The settings (environment.mode) that each keep a room of their own.
const MODES := Setting.MODES
## What each setting keeps of its own room while another is in use
## (environment.room.saved): its size, the kit's spot and the materials. It
## keeps its setting pieces too (Setting.setting_pieces: room pieces, on the
## walls or put away, and stage pieces), under "pieces" when it has any, and
## a stage setting its stage settings under "stage" (switch_room). Whether
## the walls are on, how hard you play and the audience stay with the room
## whichever setting it is.
const OWN := ["length", "width", "height", "from_back", "from_left", "materials"]


## The room a setting starts with: size, kit spot and materials. The Floor
## has the practice room and the stage settings the hall (unused outdoors,
## but always a valid room).
static func defaults(mode: String) -> Dictionary:
	return (PRACTICE if mode == "floor" else HALL).duplicate(true)


## Brings `doc` into line after the setting at `path` was written over
## `before`, the value it had.
static func after_setting(doc: Dictionary, path: String, before: Variant = null) -> void:
	var env: Dictionary = doc["environment"]
	var room: Dictionary = env["room"]
	if path == "environment.mode":
		if MODES.has(before):
			switch_room(doc, before, env["mode"])
	elif path.begins_with("environment.stage.") and env["mode"] == "stage" and RoomGeometry.enabled(env):
		var stage: Dictionary = env["stage"]
		stage["width"] = minf(stage["width"], room["width"])
		stage["depth"] = minf(stage["depth"], float(room["length"]) - AUDIENCE_FLOOR)
	enforce(doc)
	if path == "environment.room.enabled":
		place_pieces(doc)
	if path.begins_with("environment."):
		keep_pieces_inside(doc)
	sync_trap_heights(doc)


## Keeps what setting `from` has of its own in `room.saved`: its room, its
## setting pieces (Setting.setting_pieces, in item order, then the room pieces
## put away) and, for a stage setting, its stage settings. Gives `doc` what
## setting `to` kept, or on a first visit its defaults and no pieces; the
## Floor has no stage and leaves environment.stage as it is, but for the
## layout put aside (stage.kept), which only the stage setting keeps. The kit
## comes along. A hall's panels never land on a practice room's walls, and
## come back where they were; the stage pieces come back where they were too.
## The limits (enforce) come after.
static func switch_room(doc: Dictionary, from: String, to: String) -> void:
	if from == to:
		return
	var env: Dictionary = doc["environment"]
	var room: Dictionary = env["room"]
	var saved: Dictionary = room.get_or_add("saved", {})
	var own := {}
	for k in OWN:
		own[k] = room[k].duplicate(true) if room[k] is Dictionary else room[k]
	var going := Setting.setting_pieces(doc)
	var pieces: Array = []
	var kept: Array = []
	for it in doc["items"]:
		if going.has(it["id"]):
			pieces.append(it)
		else:
			kept.append(it)
	pieces.append_array(room.get("hidden_pieces", []))
	if not pieces.is_empty():
		own["pieces"] = pieces
	if from != "floor":
		own["stage"] = (env["stage"] as Dictionary).duplicate(true)
	var back: Dictionary = (saved[to] as Dictionary).duplicate(true) if saved.has(to) else defaults(to)
	var back_pieces: Array = back.get("pieces", [])
	var back_stage: Variant = back.get("stage")
	back.erase("pieces")
	back.erase("stage")
	saved[from] = own
	room.merge(back, true)
	saved.erase(to)
	if to != "floor":
		env["stage"] = back_stage if back_stage is Dictionary else StageRules.defaults(to, env["deck_set"])
	else:
		# The layout put aside is the stage setting's, kept in saved[from]:
		# the Floor never brings it back, so it keeps no copy.
		env["stage"]["kept"] = []
	var hidden: Array = []
	for it: Dictionary in back_pieces:
		if RoomPieces.is_room_piece(it):
			hidden.append(it)
		else:
			kept.append(it)
	doc["items"] = kept
	room["hidden_pieces"] = hidden
	place_pieces(doc)


## `raw` (a file's environment.room.saved) made safe: only the settings there
## are, each keeping only what a setting keeps (OWN, and a stage setting's
## "stage", StageRules.clean with decks of `deck_set`), within the limits,
## and that setting's defaults for anything missing or bad. KitFile cleans the
## pieces.
static func clean_saved(raw: Variant, deck_set: String) -> Dictionary:
	var out := {}
	if typeof(raw) != TYPE_DICTIONARY:
		return out
	for mode in MODES:
		var r: Variant = raw.get(mode)
		if typeof(r) != TYPE_DICTIONARY:
			continue
		var room := defaults(mode)
		for k in OWN:
			if k != "materials":
				var v: Variant = KitStore.coerce_setting("environment.room." + k, r.get(k))
				if v != null:
					room[k] = v
		var materials: Variant = r.get("materials")
		if typeof(materials) == TYPE_DICTIONARY:
			for surface in room["materials"]:
				var v: Variant = KitStore.coerce_setting("environment.room.materials." + surface, materials.get(surface))
				if v != null:
					room["materials"][surface] = v
		room["from_back"] = minf(room["from_back"], room["length"])
		room["from_left"] = minf(room["from_left"], room["width"])
		if mode != "floor" and r.has("stage"):
			room["stage"] = StageRules.clean(r["stage"], mode, deck_set)
		out[mode] = room
	return out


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


## The centre nearest `uv` that keeps a panel of `size` (across, up) inside
## `surface`. In stage mode a back wall's panel stays above the stage, and so
## does a side wall's beside a stage as wide as the room. A panel too tall to
## clear the stage under the ceiling stays under the ceiling.
static func clamp_panel(env: Dictionary, surface: String, size: Vector2, uv: Vector2) -> Vector2:
	var extent := RoomGeometry.surface_size(env, surface)
	var half := size * 0.5
	var u := clampf(uv.x, half.x, maxf(half.x, extent.x - half.x))
	var bottom := 0.0
	if env["mode"] == "stage" and RoomGeometry.WALLS.has(surface) and surface != "front":
		var stage: Dictionary = env["stage"]
		var beside := surface == "back"
		if not beside and float(stage["width"]) >= float(env["room"]["width"]) - RoomFit.SLACK:
			# The stage is at the back: u 0 on the left wall, the far end on the right.
			var depth := float(stage["depth"])
			beside = u - half.x < depth if surface == "left" else u + half.x > extent.x - depth
		if beside:
			bottom = float(stage["height"])
	var v := clampf(uv.y, half.y, maxf(half.y, extent.y - half.y))
	v = maxf(v, minf(bottom + half.y, extent.y - half.y))
	return Vector2(u, v)


## Slides the panel `it` (a surface placement) inside its surface.
static func keep_panel_inside(env: Dictionary, it: Dictionary) -> void:
	var p: Dictionary = it["placement"]
	var uv := Vector2(p["u"], p["v"])
	var inside := clamp_panel(env, p["surface"], AcousticPanel.panel_size(it["params"]), uv)
	# A Vector2 is less exact than the doc's numbers: only write what moved.
	if inside.x != uv.x:
		p["u"] = inside.x
	if inside.y != uv.y:
		p["v"] = inside.y


## Slides every panel inside its surface.
static func keep_pieces_inside(doc: Dictionary) -> void:
	for it in doc["items"]:
		if it["placement"]["kind"] == "surface":
			keep_panel_inside(doc["environment"], it)


## Keeps every trap's `fit_height` at the ceiling's height above its base.
static func sync_trap_heights(doc: Dictionary) -> void:
	if PartRegistry.get_type("bass_trap") == null:
		return
	var env: Dictionary = doc["environment"]
	for it in doc["items"]:
		if it["type"] == "bass_trap" and it["placement"]["kind"] == "corner":
			it["params"]["fit_height"] = trap_fit_height(env, it["placement"]["corner"])


## The `fit_height` a trap in `corner` takes: the ceiling's height above
## what it stands on, within the param's limits.
static func trap_fit_height(env: Dictionary, corner: String) -> float:
	var fit := PartRegistry.get_type("bass_trap").param("fit_height")
	var h := float(env["room"]["height"]) - RoomPieces.base_height(env, corner)
	return clampf(h, fit.min_value, fit.max_value)
