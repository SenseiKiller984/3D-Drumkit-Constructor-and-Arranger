class_name KitDoc
## Helpers for the kit document: a plain, JSON-safe Dictionary.

const FORMAT := "drumkit"
const VERSION := 5


static func new_doc(p_name: String = "Untitled kit") -> Dictionary:
	var room := RoomRules.defaults("floor")
	room.merge({"enabled": false, "audience": "empty", "playing": "medium", "hidden_pieces": [], "saved": {}})
	return {
		"format": FORMAT,
		"version": VERSION,
		"name": p_name,
		"units": "in",
		"free_mode": false,
		"environment": {
			"mode": "floor",
			"deck_set": "imperial",
			"stage": StageRules.defaults("stage", "imperial"),
			"outdoor": {"time": "night", "crowd": 30.0},
			"riser": {"enabled": false, "width": 2.4384, "depth": 2.4384, "height": 0.4, "x": 0.0, "z": 0.0},
			"room": room,
			# What pieces stand on, worked out from the decks (StageRules.sync).
			"surface": [],
		},
		"drummer": {"visible": false, "height_cm": 175.0, "show_reach": false},
		"items": [],
	}


static func floor_placement(x: float, z: float, rot_y: float = 0.0) -> Dictionary:
	return {"kind": "floor", "x": float(x), "z": float(z), "rot_y": float(rot_y)}


static func mount_placement(parent: String, socket: String, along: float = 0.5, spin: float = 0.0) -> Dictionary:
	return {"kind": "mount", "parent": parent, "socket": socket, "along": float(along), "spin": float(spin)}


## A room piece on a surface (RoomGeometry.SURFACES): its centre `u` across
## and `v` up the surface, in metres from the surface's (0, 0) corner.
static func surface_placement(surface: String, u: float, v: float) -> Dictionary:
	return {"kind": "surface", "surface": surface, "u": float(u), "v": float(v)}


## A room piece standing in a corner of the room (RoomGeometry.CORNERS).
static func corner_placement(corner: String) -> Dictionary:
	return {"kind": "corner", "corner": corner}


static func new_id() -> String:
	return "i%08x%02x" % [randi(), randi() & 0xff]


static func find_item(doc: Dictionary, id: String) -> Dictionary:
	for it in doc["items"]:
		if it["id"] == id:
			return it
	return {}


static func index_of(doc: Dictionary, id: String) -> int:
	var items: Array = doc["items"]
	for i in items.size():
		if items[i]["id"] == id:
			return i
	return -1


static func children_of(doc: Dictionary, id: String) -> PackedStringArray:
	var out := PackedStringArray()
	for it in doc["items"]:
		var p: Dictionary = it["placement"]
		if p["kind"] == "mount" and p["parent"] == id:
			out.append(it["id"])
	return out


static func descendants_of(doc: Dictionary, id: String) -> PackedStringArray:
	var out := PackedStringArray()
	var queue := [id]
	var seen := {id: true}
	while not queue.is_empty():
		var cur: String = queue.pop_front()
		for c in children_of(doc, cur):
			if not seen.has(c):
				seen[c] = true
				out.append(c)
				queue.append(c)
	return out


static func first_throne(doc: Dictionary) -> Dictionary:
	for it in doc["items"]:
		if it["type"] == "throne":
			return it
	return {}
