class_name Setting
## The three settings (environment.mode): the Floor (the practice room while
## the walls are on), the indoor Stage and the Outdoor stage. What each has:
## a stage, walls, and the sound worked out.

const MODES := ["floor", "stage", "outdoor"]


## Whether there is a stage: on Stage and Outdoor.
static func has_stage(env: Dictionary) -> bool:
	return env.get("mode", "floor") in ["stage", "outdoor"]


static func is_outdoor(env: Dictionary) -> bool:
	return env.get("mode", "floor") == "outdoor"


## Whether the walls stand: turned on, and never outdoors.
static func walls(env: Dictionary) -> bool:
	return env.get("room", {}).get("enabled", false) and not is_outdoor(env)


## Whether the sound is worked out: outdoors always, indoors with the walls.
static func sound(env: Dictionary) -> bool:
	return is_outdoor(env) or walls(env)


## Whether `type_id` is a stage piece: a type in the "stage" category.
static func is_stage_type(type_id: String) -> bool:
	var t := PartRegistry.get_type(type_id)
	return t != null and t.category == "stage"


## The pieces in `items` that belong to the setting, not the kit, as id ->
## true: the room pieces, the stage pieces, and everything mounted on a stage
## piece, at any depth. Each setting keeps its own (RoomRules.switch_room).
static func setting_pieces(doc: Dictionary) -> Dictionary:
	var out := {}
	var children := {}
	var queue: Array[String] = []
	for it: Dictionary in doc["items"]:
		var p: Dictionary = it["placement"]
		if p["kind"] == "mount":
			(children.get_or_add(p["parent"], []) as Array).append(it["id"])
		if RoomPieces.is_room_piece(it):
			out[it["id"]] = true
		elif is_stage_type(it["type"]):
			out[it["id"]] = true
			queue.append(it["id"])
	while not queue.is_empty():
		for c: String in children.get(queue.pop_back(), []):
			if not out.has(c):
				out[c] = true
				queue.append(c)
	return out
