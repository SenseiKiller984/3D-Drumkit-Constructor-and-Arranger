class_name RoomPieces
## Room pieces: wall panels, ceiling panels and bass traps. They are ordinary
## items whose placement is on a surface of the room or in one of its corners,
## so they belong to the room, not the kit. While the walls are off they wait
## in `environment.room.hidden_pieces` (RoomRules.set_walls).

## Placement kinds of room pieces.
const KINDS := ["surface", "corner"]
## What room pieces mount on (PartType.mounts_on).
const MOUNT_KINDS := ["wall", "ceiling", "corner"]
## How far in from a corner, along both walls, a trap finds what it stands on.
const BASE_PROBE := 0.05
## Metres between a panel and its copy.
const COPY_GAP := 0.05
const WALLS_OFF := "Turn on Walls to add room pieces."


static func is_room_piece(it: Dictionary) -> bool:
	return KINDS.has(it.get("placement", {}).get("kind", ""))


## Whether a type goes on the room rather than in the kit.
static func is_room_type(type_id: String) -> bool:
	var t := PartRegistry.get_type(type_id)
	if t == null:
		return false
	for k in t.mounts_on:
		if MOUNT_KINDS.has(k):
			return true
	return false


## A surface or corner placement made safe: an unknown surface becomes the
## front wall, an unknown corner the back left one, and u and v are numbers
## of at least 0.
static func clean_placement(p: Dictionary) -> Dictionary:
	if p.get("kind", "") == "corner":
		var corner: Variant = p.get("corner", "")
		return KitDoc.corner_placement(corner if RoomGeometry.CORNERS.has(corner) else "back_left")
	var surface: Variant = p.get("surface", "")
	return KitDoc.surface_placement(surface if RoomGeometry.SURFACES.has(surface) else "front", _at_least_0(p.get("u")), _at_least_0(p.get("v")))


static func _at_least_0(v: Variant) -> float:
	return maxf(0.0, float(v)) if typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT else 0.0


## The panel type for a surface: a wall panel on the ceiling is a ceiling
## panel and the other way round. Any other type is kept.
static func type_for_surface(type_id: String, surface: String) -> String:
	if type_id == "wall_panel" and surface == "ceiling":
		return "ceiling_panel"
	if type_id == "ceiling_panel" and RoomGeometry.WALLS.has(surface):
		return "wall_panel"
	return type_id


## Whether a piece of `type_id` can take `placement`: a panel goes on its kind
## of surface and a trap in a corner; kit pieces take floor and mount
## placements and room pieces don't.
static func fits(type_id: String, placement: Dictionary) -> bool:
	var t := PartRegistry.get_type(type_id)
	var on: PackedStringArray = t.mounts_on if t != null else PackedStringArray()
	match placement.get("kind", ""):
		"surface":
			var s: Variant = placement.get("surface", "")
			return (on.has("wall") and RoomGeometry.WALLS.has(s)) or (on.has("ceiling") and s == "ceiling")
		"corner":
			return on.has("corner") and RoomGeometry.CORNERS.has(placement.get("corner", ""))
	return not is_room_type(type_id)


## Why a new piece can't go in `doc` with `placement`, or "" (kit pieces are
## left to the mount rules).
static func add_refusal(doc: Dictionary, type_id: String, placement: Dictionary) -> String:
	if not KINDS.has(placement.get("kind", "")) and not is_room_type(type_id):
		return ""
	if not RoomGeometry.enabled(doc["environment"]):
		return WALLS_OFF
	if not fits(type_id, placement):
		var t := PartRegistry.get_type(type_id)
		return "A %s can't go there." % (t.name.to_lower() if t != null else "piece")
	return ""


## Where a room piece sits. A panel's back face lies on its surface (a
## ceiling panel hangs CEILING_GAP below it), centred at (u, v); a trap stands
## in its corner on whatever is under it there.
static func xform(env: Dictionary, it: Dictionary) -> Transform3D:
	var p: Dictionary = it["placement"]
	if p["kind"] == "surface":
		var gap := AcousticPanel.CEILING_GAP if p["surface"] == "ceiling" else 0.0
		return RoomGeometry.surface_frame(env, p["surface"]) * Transform3D(Basis.IDENTITY, Vector3(float(p["u"]), float(p["v"]), gap))
	var f := RoomGeometry.corner_frame(env, p["corner"])
	f.origin.y = base_height(env, p["corner"])
	return f


## Height of what a trap in `corner` stands on: the floor, the stage or the
## riser, found BASE_PROBE inside the corner along both walls.
static func base_height(env: Dictionary, corner: String) -> float:
	var probe := RoomGeometry.corner_frame(env, corner) * Vector3(BASE_PROBE, 0.0, BASE_PROBE)
	return KitWorld.surface_height(env, probe.x, probe.z)


## Adds `from`'s room pieces to `doc`'s items, with the same ids and
## placements, skipping an id `doc` already uses: a starter kit replacing the
## kit keeps the room's panels and traps. Pieces put away while the walls are
## off travel with `environment.room.hidden_pieces` instead.
static func carry_over(from: Dictionary, doc: Dictionary) -> void:
	var used := {}
	for it in doc["items"]:
		used[it["id"]] = true
	for it in from["items"]:
		if is_room_piece(it) and not used.has(it["id"]):
			doc["items"].append(it.duplicate(true))


## The first corner with no room piece in it, back corners first, or "".
static func free_corner(doc: Dictionary) -> String:
	var taken := {}
	for it in doc["items"]:
		if it["placement"]["kind"] == "corner":
			taken[it["placement"]["corner"]] = true
	for corner in RoomGeometry.CORNERS:
		if not taken.has(corner):
			return corner
	return ""


## Where a copy of room piece `it` goes in `doc`, or {} when there is no
## place: a panel beside it on the same surface (after it, else before it),
## COPY_GAP apart; a trap in the first free corner.
static func copy_placement(doc: Dictionary, it: Dictionary) -> Dictionary:
	var p: Dictionary = it["placement"]
	if p["kind"] == "corner":
		var corner := free_corner(doc)
		return KitDoc.corner_placement(corner) if corner != "" else {}
	var across := AcousticPanel.panel_size(it["params"]).x
	var extent := RoomGeometry.surface_size(doc["environment"], p["surface"]).x
	var u := float(p["u"]) + across + COPY_GAP
	if u + across * 0.5 > extent + 1e-9:
		u = float(p["u"]) - across - COPY_GAP
		if u - across * 0.5 < -1e-9:
			return {}
	return KitDoc.surface_placement(p["surface"], u, p["v"])
