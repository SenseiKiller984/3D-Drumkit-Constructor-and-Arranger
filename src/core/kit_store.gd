class_name KitStore
extends RefCounted
## Owns the kit document. Every edit goes through here and can be undone.
## No edit may put pieces through each other (Overlap): a move or turn stops
## where the pieces meet, and any other edit that would is refused with a
## notice. Pieces already through each other (a file made elsewhere) can
## still be edited, as long as no new pair goes through. With the walls on,
## the walls stop pieces the same way (RoomFit), and so do the stage's rules
## (StageRules.refusal): a piece built for you stays as its settings lay it
## out, decks never overlap at one level, and stairs and ramps never go
## through another piece of the stage. Loading, replacing the kit and
## undo/redo are never checked. Every kit the store lands has its
## surface in step with its decks, and its traps' heights with the surface
## (_settle, the last step before an edit lands), so undo and redo bring back
## the surface with the kit.

signal changed(reason: String)  # "load" | "items" | "params" | "importance" | "settings" | "undo" | "redo"
signal notice(text: String)

const MAX_HISTORY := 200
## Halvings when looking for where a blocked move or turn meets a piece.
const STOP_STEPS := 10
## Spacing (metres) and number of rings of floor spots tried when a new or
## copied piece needs room, and the step along a tube for a mounted one.
const ROOM_STEP := 0.15
const ROOM_RINGS := 6
const ROOM_ALONG_STEP := 0.05
const _SETTINGS := {
	"name": {"type": TYPE_STRING},
	"units": {"type": TYPE_STRING, "options": ["in", "cm"]},
	"free_mode": {"type": TYPE_BOOL},
	"environment.mode": {"type": TYPE_STRING, "options": Setting.MODES},
	"environment.deck_set": {"type": TYPE_STRING, "options": ["metric", "imperial"]},
	"environment.stage.width": {"type": TYPE_FLOAT, "min": 2.0, "max": 20.0},
	"environment.stage.depth": {"type": TYPE_FLOAT, "min": 2.0, "max": 15.0},
	"environment.stage.height": {"type": TYPE_FLOAT, "min": 0.2, "max": 2.0},
	"environment.stage.build": {"type": TYPE_STRING, "options": ["auto", "decks"]},
	"environment.stage.top": {"type": TYPE_STRING, "options": ["phenolic", "black", "carpet"]},
	"environment.stage.stairs": {"type": TYPE_BOOL},
	"environment.stage.ramp": {"type": TYPE_BOOL},
	"environment.stage.wings": {"type": TYPE_BOOL},
	"environment.stage.canopy": {"type": TYPE_BOOL},
	"environment.stage.skirt": {"type": TYPE_BOOL},
	"environment.outdoor.time": {"type": TYPE_STRING, "options": ["night", "day"]},
	"environment.outdoor.crowd": {"type": TYPE_FLOAT, "min": 5.0, "max": 150.0},
	"environment.riser.enabled": {"type": TYPE_BOOL},
	"environment.riser.width": {"type": TYPE_FLOAT, "min": 1.0, "max": 4.0},
	"environment.riser.depth": {"type": TYPE_FLOAT, "min": 1.0, "max": 4.0},
	"environment.riser.height": {"type": TYPE_FLOAT, "min": 0.1, "max": 0.8},
	"environment.riser.x": {"type": TYPE_FLOAT, "min": -20.0, "max": 20.0},
	"environment.riser.z": {"type": TYPE_FLOAT, "min": -20.0, "max": 20.0},
	"environment.room.enabled": {"type": TYPE_BOOL},
	"environment.room.length": {"type": TYPE_FLOAT, "min": 1.5, "max": 100.0},
	"environment.room.width": {"type": TYPE_FLOAT, "min": 1.5, "max": 100.0},
	"environment.room.height": {"type": TYPE_FLOAT, "min": 2.0, "max": 30.0},
	"environment.room.from_back": {"type": TYPE_FLOAT, "min": 0.0, "max": 100.0},
	"environment.room.from_left": {"type": TYPE_FLOAT, "min": 0.0, "max": 100.0},
	"environment.room.materials.floor": {"type": TYPE_STRING, "material": "floor"},
	"environment.room.materials.ceiling": {"type": TYPE_STRING, "material": "ceiling"},
	"environment.room.materials.front": {"type": TYPE_STRING, "material": "wall"},
	"environment.room.materials.back": {"type": TYPE_STRING, "material": "wall"},
	"environment.room.materials.left": {"type": TYPE_STRING, "material": "wall"},
	"environment.room.materials.right": {"type": TYPE_STRING, "material": "wall"},
	"environment.room.audience": {"type": TYPE_STRING, "options": ["empty", "half", "full"]},
	"environment.room.playing": {"type": TYPE_STRING, "options": ["soft", "medium", "loud"]},
	"drummer.visible": {"type": TYPE_BOOL},
	"drummer.height_cm": {"type": TYPE_FLOAT, "min": 150.0, "max": 200.0},
	"drummer.show_reach": {"type": TYPE_BOOL},
}

var doc: Dictionary
## Why the last floor move or turn stopped short ("" when it went the whole way).
var blocked_by := ""
var _undo: Array[Dictionary] = []
var _redo: Array[Dictionary] = []
var _gesture_depth := 0
var _gesture_snapshot_taken := false
## Whether this gesture has said StageRules.HALL_STOPS: a slider held past
## the hall's walls says it once a drag.
var _walls_told := false
## The kit's world (KitWorld.compute) that an edit's checks last worked out,
## [the kit it is for, the world]; and, while an edit that made that kit
## the doc is announced (_announce), the same: what world() gives, so the
## view draws a drag step from the world its check worked out. The world of
## the doc, once known (_world_now, the same pair): a drag's next step
## works out only what it moves from it (_world_after).
var _checked_world: Array = []
var _world_hint: Array = []
var _world_now: Array = []


func _init(initial: Dictionary = {}) -> void:
	doc = initial.duplicate(true) if not initial.is_empty() else KitDoc.new_doc()
	StageRules.sync(doc)


## The kit's world (KitWorld.compute) as it is now: while an edit is
## announced, the one its checks worked out for it, else worked out.
func world() -> Dictionary:
	if not _world_hint.is_empty() and is_same(_world_hint[0], doc):
		return _world_hint[1]
	var w := KitWorld.compute(doc)
	_world_now = [doc, w]
	return w


## Says the doc changed (changed), with the world the edit's checks worked
## out for it at hand (world) while it is said.
func _announce(reason: String) -> void:
	_world_hint = _checked_world if not _checked_world.is_empty() and is_same(_checked_world[0], doc) else []
	if not _world_hint.is_empty():
		_world_now = _world_hint
	_checked_world = []
	changed.emit(reason)
	_world_hint = []


# --- history -------------------------------------------------------------

func begin_gesture() -> void:
	if _gesture_depth == 0:
		_gesture_snapshot_taken = false
		_walls_told = false
	_gesture_depth += 1


func end_gesture() -> void:
	_gesture_depth = maxi(0, _gesture_depth - 1)


func can_undo() -> bool:
	return not _undo.is_empty()


func can_redo() -> bool:
	return not _redo.is_empty()


func undo() -> bool:
	if _undo.is_empty():
		return false
	_redo.append(doc)
	doc = _undo.pop_back()
	changed.emit("undo")
	return true


func redo() -> bool:
	if _redo.is_empty():
		return false
	_undo.append(doc)
	doc = _redo.pop_back()
	changed.emit("redo")
	return true


func load_doc(d: Dictionary) -> void:
	doc = d.duplicate(true)
	StageRules.sync(doc)
	_undo.clear()
	_redo.clear()
	changed.emit("load")


## `starter`'s pieces and name in `current`'s units, free mode, environment
## and drummer, with `current`'s setting pieces carried over after them
## (Setting.setting_pieces: the room's panels and traps, the stage's pieces
## and what hangs on them), with the same ids and places, skipping an id the
## starter already uses: what applying a starter kit swaps in
## (main.apply_starter). A starter replaces the kit, not the setting.
static func with_starter(current: Dictionary, starter: Dictionary) -> Dictionary:
	var doc := starter.duplicate(true)
	for key in ["units", "free_mode", "environment", "drummer"]:
		var v: Variant = current[key]
		doc[key] = v.duplicate(true) if v is Dictionary else v
	var used := {}
	for it: Dictionary in doc["items"]:
		used[it["id"]] = true
	var keep := Setting.setting_pieces(current)
	for it: Dictionary in current["items"]:
		if keep.has(it["id"]) and not used.has(it["id"]):
			doc["items"].append(it.duplicate(true))
	return doc


## Swaps in a whole new kit (a starter, a new empty kit) as one undo step. On
## a stage the Built for you pieces are laid out again from its settings
## (StageRules.relay), then the kit settles like any edit (_settle).
func replace_doc(d: Dictionary) -> void:
	_snapshot()
	doc = d.duplicate(true)
	if Setting.has_stage(doc["environment"]):
		StageRules.relay(doc)
	_settle(doc)
	changed.emit("load")


## Brings what follows from the pieces into step with `work`, an edit of
## `from` (when not empty): the surface (StageRules.sync); where that changed,
## the hall growing round it (RoomRules.enforce) and the panels kept inside
## their walls and above its decks; then each trap's height over it. The last
## step before an edit lands: anything that moves a piece after it settles
## again. An edit that leaves the room and the traps where they were
## (`moves_traps` false: a drag, a slider) and the surface as it was leaves
## the traps' heights as they were too.
static func _settle(work: Dictionary, from: Dictionary = {}, moves_traps := true) -> void:
	StageRules.sync(work, from)
	var moved := from.is_empty() or not is_same(work["environment"]["surface"], from["environment"]["surface"])
	if moved:
		RoomRules.enforce(work)
		RoomRules.keep_pieces_inside(work)
	if moves_traps or moved:
		RoomRules.sync_trap_heights(work)


## What settling `work` may change round its decks (_settle: the hall
## growing round them, the panels kept inside it and above them), to put back
## with _put_hall before it settles again with a piece somewhere else.
static func _hall_of(work: Dictionary) -> Array:
	var room: Dictionary = work["environment"]["room"]
	var panels := {}
	for it: Dictionary in work["items"]:
		if it["placement"]["kind"] == "surface":
			panels[it["id"]] = (it["placement"] as Dictionary).duplicate()
	return [room["width"], room["length"], panels]


static func _put_hall(work: Dictionary, hall: Array) -> void:
	var room: Dictionary = work["environment"]["room"]
	room["width"] = hall[0]
	room["length"] = hall[1]
	var panels: Dictionary = hall[2]
	for it: Dictionary in work["items"]:
		if panels.has(it["id"]):
			it["placement"] = (panels[it["id"]] as Dictionary).duplicate()


## Call before mutating `doc`. Inside a gesture only the first call snapshots.
func _snapshot() -> void:
	if _gesture_depth > 0 and _gesture_snapshot_taken:
		return
	_gesture_snapshot_taken = _gesture_depth > 0
	_undo.append(doc.duplicate(true))
	if _undo.size() > MAX_HISTORY:
		_undo.pop_front()
	_redo.clear()


# --- items ---------------------------------------------------------------

func add_item(type_id: String, placement: Dictionary, params: Dictionary = {}) -> String:
	var ids := add_items([{"ref": "r0", "type": type_id, "params": params, "placement": placement}])
	return ids[0] if ids.size() > 0 else ""


## Adds several items as one undo step. Mount placements may name an earlier
## spec with "parent_ref". `updates` ({item id: param patch}) changes existing
## items first, in the same step (e.g. turning on a bass drum's tom mount).
## Refuses the whole batch if any piece can't go on, or would go through a
## piece; with `find_room`, the batch first tries nearby floor spots (or
## other spots along its tube) for its root.
func add_items(specs: Array, updates: Dictionary = {}, find_room: bool = false) -> PackedStringArray:
	var r := try_add(specs, updates, find_room)
	if r["reason"] != "":
		notice.emit(r["reason"])
		return PackedStringArray()
	_snapshot()
	doc = r["work"]
	changed.emit("items")
	return r["ids"]


## What add_items would do, without doing it: {"work": the kit as it would
## be, "ids": the new items' ids in spec order, "reason": "" when it would be
## accepted, else the notice add_items would show}. The kit, its history and
## its signals are untouched. A `base` that isn't empty is built on (and
## checked against) in place of the kit, and is left as it was.
func try_add(specs: Array, updates: Dictionary = {}, find_room: bool = false, base: Dictionary = {}) -> Dictionary:
	var from: Dictionary = base if not base.is_empty() else doc
	var work: Dictionary = from.duplicate(true)
	var ids := PackedStringArray()
	for uid in updates:
		var idx := KitDoc.index_of(work, uid)
		var ut := PartRegistry.get_type(work["items"][idx]["type"]) if idx >= 0 else null
		if ut == null:
			return {"work": work, "ids": ids, "reason": "That piece is no longer in the kit."}
		var merged: Dictionary = work["items"][idx]["params"].duplicate()
		merged.merge(updates[uid], true)
		work["items"][idx]["params"] = ParamDef.sanitize(ut.params, merged, work["free_mode"])
	var refs := {}
	var unplugged: Array[String] = []  # new pieces to plug in
	for spec in specs:
		var t := PartRegistry.get_type(spec["type"])
		if t == null:
			return {"work": work, "ids": ids, "reason": "Unknown part type '%s'." % spec["type"]}
		var id := KitDoc.new_id()
		var type_id: String = spec["type"]
		var src: Dictionary = spec["placement"]
		var placement: Dictionary
		if RoomPieces.KINDS.has(src["kind"]):
			placement = RoomPieces.clean_placement(src)
			type_id = RoomPieces.type_for_surface(type_id, placement.get("surface", ""))
		elif src["kind"] == "floor":
			placement = KitDoc.floor_placement(src.get("x", 0.0), src.get("z", 0.0), src.get("rot_y", 0.0))
		else:
			var parent: String = refs.get(src["parent_ref"], "") if src.has("parent_ref") else src.get("parent", "")
			placement = KitDoc.mount_placement(parent, src["socket"], src.get("along", 0.5), src.get("spin", 0.0))
			var reason := MountRules.can_mount(work, spec["type"], "", parent, src["socket"])
			if reason != "":
				return {"work": work, "ids": ids, "reason": reason}
		var room_reason := RoomPieces.add_refusal(work, type_id, placement)
		if room_reason != "":
			return {"work": work, "ids": ids, "reason": room_reason}
		var item := {"id": id, "type": type_id, "params": ParamDef.sanitize(t.params, spec.get("params", {}), work["free_mode"]), "placement": placement, "locked": false}
		if placement["kind"] == "surface":
			RoomRules.keep_panel_inside(work["environment"], item)
		work["items"].append(item)
		if item["params"].has("plug") and not spec.get("params", {}).has("plug"):
			unplugged.append(id)
		refs[spec.get("ref", id)] = id
		ids.append(id)
	var hall := _hall_of(work)
	_settle(work, from)
	var moved := {}
	for id in ids:
		moved[id] = true
	for uid in updates:
		moved[uid] = true
	var check := {"base": from}
	var reason := _blocked(work, moved, check)
	if reason != "" and find_room:
		for id in ids:
			if not moved.has(work["items"][KitDoc.index_of(work, id)]["placement"].get("parent", "")):
				if _find_room(work, id, moved, check):
					# The root has moved, and a deck's top with it (and the
					# riser on it, which is checked again): the hall grows
					# round where it went, not where it was asked for.
					_put_hall(work, hall)
					_settle(work, from)
					reason = _blocked(work, moved, check)
				break
	# Last, so every input the batch names is taken and every piece is placed.
	if reason == "" and not unplugged.is_empty():
		var world := KitWorld.compute(work)
		for id in unplugged:
			work["items"][KitDoc.index_of(work, id)]["params"].merge(Patch.auto_plug(work, world, id), true)
	return {"work": work, "ids": ids, "reason": reason}


## Makes `work` the kit as one undo step. Only for a copy built from the
## current kit through try_add or with_changes.
func commit(work: Dictionary) -> void:
	if work == doc:
		return
	_settle(work, doc)
	_snapshot()
	doc = work
	changed.emit("items")


## Changes a piece's params. A change that would put pieces through each
## other is refused with a notice; one number changing (a slider) stops at
## the last value where they clear, like a drag.
func update_params(id: String, patch: Dictionary) -> void:
	var idx := KitDoc.index_of(doc, id)
	if idx < 0:
		return
	var it: Dictionary = doc["items"][idx]
	var t := PartRegistry.get_type(it["type"])
	if t == null:
		return
	var merged: Dictionary = it["params"].duplicate()
	merged.merge(patch, true)
	var clean := ParamDef.sanitize(t.params, merged, doc["free_mode"])
	if clean == it["params"]:
		return
	var check := {}
	var work := _with_params(idx, id, clean)
	if it["placement"]["kind"] == "surface":
		# A panel grown at an edge slides inside its surface, in the same step.
		RoomRules.keep_panel_inside(work["environment"], work["items"][idx])
	var reason := _blocked(work, {id: true}, check)
	if reason != "":
		var key: String = patch.keys()[0] if patch.size() == 1 else ""
		var from: Variant = it["params"].get(key)
		var to: Variant = clean.get(key)
		if key == "" or not (from is float or from is int) or not (to is float or to is int):
			notice.emit(reason)
			return
		var lo := 0.0
		var hi := 1.0
		var best := {}
		for i in STOP_STEPS:
			var mid := (lo + hi) * 0.5
			var p: Dictionary = it["params"].duplicate()
			p[key] = lerpf(float(from), float(to), mid)
			var try := _with_params(idx, id, ParamDef.sanitize(t.params, p, doc["free_mode"]))
			if _blocked(try, {id: true}, check) == "":
				lo = mid
				best = try
			else:
				hi = mid
		notice.emit(reason)
		if best.is_empty() or best["items"][idx]["params"] == it["params"]:
			return
		work = best
	if work == doc:
		# Put straight back (a scrim on a canopy's wall): nothing to undo,
		# but the fields show the kit again.
		changed.emit("params")
		return
	_snapshot()
	var before := doc
	doc = work
	var gone: int = (before["items"] as Array).size() - (work["items"] as Array).size()
	if gone > 0:
		_notice_removed(gone)
	changed.emit("params")


## The kit with item `idx` (`id`) given `params`, minus whatever was on
## sockets it no longer has. Stairs or a ramp (StageRules.STEPS) whose top
## end meets a top's edge keep it there, growing or shrinking away from it
## (StageRules.steps_regrown).
func _with_params(idx: int, id: String, params: Dictionary) -> Dictionary:
	var work: Dictionary = doc.duplicate(true)
	var it: Dictionary = work["items"][idx]
	if StageRules.STEPS.has(it["type"]):
		it["placement"] = StageRules.steps_regrown(doc, doc["items"][idx], params)
	it["params"] = params
	_drop_children_without_socket(work, id)
	_settle(work, doc, false)
	return work


func set_placement(id: String, placement: Dictionary) -> String:
	var idx := KitDoc.index_of(doc, id)
	if idx < 0:
		return "That piece no longer exists."
	var it: Dictionary = doc["items"][idx]
	var type_id: String = it["type"]
	var clean: Dictionary
	if RoomPieces.KINDS.has(placement["kind"]):
		# A panel moved to the other kind of surface swaps type, keeping its params.
		clean = RoomPieces.clean_placement(placement)
		type_id = RoomPieces.type_for_surface(type_id, clean.get("surface", ""))
		if not RoomPieces.fits(type_id, clean):
			return "A %s can't go there." % _type_name(it["type"]).to_lower()
	elif RoomPieces.is_room_type(type_id):
		return "A %s can't go there." % _type_name(type_id).to_lower()
	elif placement["kind"] == "mount":
		var reason := MountRules.can_mount(doc, it["type"], id, placement["parent"], placement["socket"])
		if reason != "":
			return reason
		clean = KitDoc.mount_placement(placement["parent"], placement["socket"], clampf(placement.get("along", 0.5), 0.0, 1.0), placement.get("spin", 0.0))
	else:
		var t := PartRegistry.get_type(it["type"])
		if t != null and not t.is_floor():
			return "A %s can't stand on the floor by itself." % t.name.to_lower()
		clean = KitDoc.floor_placement(placement.get("x", 0.0), placement.get("z", 0.0), placement.get("rot_y", 0.0))
	if clean == it["placement"] and type_id == it["type"]:
		return ""
	var work: Dictionary = doc.duplicate(true)
	work["items"][idx]["placement"] = clean
	work["items"][idx]["type"] = type_id
	_settle(work, doc)
	var reason := _blocked(work, {id: true}, {})
	if reason != "":
		return reason
	if work == doc:
		# Put straight back (a scrim on a canopy's wall): nothing to undo.
		changed.emit("items")
		return ""
	_snapshot()
	doc = work
	changed.emit("items")
	return ""


## Removes the pieces and what is mounted on them, unless the stage's rules
## refuse (StageRules.refusal: a piece built for you), with a notice.
func remove(ids: PackedStringArray) -> void:
	var gone := {}
	for id in ids:
		if KitDoc.index_of(doc, id) >= 0:
			gone[id] = true
			for d in KitDoc.descendants_of(doc, id):
				gone[d] = true
	if gone.is_empty():
		return
	var work: Dictionary = doc.duplicate(true)
	work["items"] = work["items"].filter(func(it): return not gone.has(it["id"]))
	_settle(work, doc)
	var reason := StageRules.refusal(doc, work)
	if reason != "":
		notice.emit(reason)
		return
	_snapshot()
	doc = work
	changed.emit("items")
	var carried := 0
	for id in gone:
		if not ids.has(id):
			carried += 1
	if carried > 0:
		_notice_removed(carried)


func set_locked(ids: PackedStringArray, locked: bool) -> void:
	var touched := false
	for id in ids:
		var idx := KitDoc.index_of(doc, id)
		if idx >= 0 and doc["items"][idx]["locked"] != locked:
			if not touched:
				_snapshot()
				touched = true
			doc["items"][idx]["locked"] = locked
	if touched:
		changed.emit("items")


## Sets how often the playable pieces among `ids` are played, as one undo
## step. Locked pieces too: nothing moves.
func set_importance(ids: PackedStringArray, value: String) -> void:
	if Importance.clean(value) == "":
		return
	var targets: Array[int] = []
	for id in ids:
		var idx := KitDoc.index_of(doc, id)
		if idx >= 0 and Importance.playable(doc["items"][idx]["type"]) and Importance.of(doc, doc["items"][idx]) != value:
			targets.append(idx)
	if targets.is_empty():
		return
	_snapshot()
	for idx in targets:
		doc["items"][idx]["importance"] = value
	changed.emit("importance")


## Moves the unlocked floor pieces among `ids` by (dx, dz) metres, or as far
## as they go before meeting a piece; the whole way when that spot is clear,
## even past a piece. Returns the move made.
func move_floor(ids: PackedStringArray, dx: float, dz: float) -> Vector2:
	var t := _edit_floor(ids, func(p: Dictionary, f: float) -> void:
		p["x"] = float(p["x"]) + dx * f
		p["z"] = float(p["z"]) + dz * f)
	return Vector2(dx, dz) * t


## Turns the unlocked floor pieces among `ids` about `center` (x, z), as far
## as they go before meeting a piece. Returns the degrees turned.
func rotate_floor(ids: PackedStringArray, degrees: float, center: Vector2) -> float:
	var t := _edit_floor(ids, func(p: Dictionary, f: float) -> void:
		var b := Basis(Vector3.UP, deg_to_rad(degrees * f))
		var v := b * Vector3(float(p["x"]) - center.x, 0, float(p["z"]) - center.y)
		p["x"] = center.x + v.x
		p["z"] = center.y + v.z
		p["rot_y"] = wrapf(float(p["rot_y"]) + degrees * f, -180.0, 180.0))
	return degrees * t


## Applies fn(placement, f) to the targets for the largest f in [0, 1] that
## puts no new pair through each other (f = 1 when the whole edit is clear).
## Returns f; 0 changes nothing. An edit that lands as the kit was (a deck
## turned less than an eighth stays at its quarter turn) is no edit: 0.
func _edit_floor(ids: PackedStringArray, fn: Callable) -> float:
	var targets: Array[int] = []
	var moved := {}
	for id in ids:
		var idx := KitDoc.index_of(doc, id)
		if idx >= 0 and doc["items"][idx]["placement"]["kind"] == "floor" and not doc["items"][idx]["locked"]:
			targets.append(idx)
			moved[id] = true
	blocked_by = ""
	if targets.is_empty():
		return 0.0
	var check := {"edited": moved.keys()}
	var f := 1.0
	var work := _floor_edit(targets, fn, f)
	blocked_by = _blocked(work, moved, check)
	if blocked_by != "":
		# Already touching (a drag pressed against a piece): don't move.
		if _blocked(_floor_edit(targets, fn, 1.0 / float(1 << STOP_STEPS)), moved, check) != "":
			return 0.0
		var lo := 0.0
		var hi := 1.0
		for i in STOP_STEPS:
			var mid := (lo + hi) * 0.5
			if _blocked(_floor_edit(targets, fn, mid), moved, check) == "":
				lo = mid
			else:
				hi = mid
		f = lo
		if f <= 0.0:
			return 0.0
		work = _floor_edit(targets, fn, f)
	if work == doc:
		return 0.0
	_snapshot()
	doc = work
	_announce("items")
	return f


func _floor_edit(targets: Array[int], fn: Callable, f: float) -> Dictionary:
	var work: Dictionary = doc.duplicate(true)
	for idx in targets:
		fn.call(work["items"][idx]["placement"], f)
	_settle(work, doc, false)
	return work


## Copies the pieces and everything mounted on them. Returns the new root ids.
func duplicate_items(ids: PackedStringArray) -> PackedStringArray:
	var roots: Array[String] = []
	for id in ids:
		if KitDoc.index_of(doc, id) < 0:
			continue
		var nested := false
		for other in ids:
			if other != id and KitDoc.descendants_of(doc, other).has(id):
				nested = true
		if not nested:
			roots.append(id)
	if roots.is_empty():
		return PackedStringArray()
	var work: Dictionary = doc.duplicate(true)
	var new_roots := PackedStringArray()
	var world := KitWorld.compute(doc)
	for root in roots:
		var map := {}
		var subtree: Array[String] = [root]
		subtree.append_array(Array(KitDoc.descendants_of(doc, root)))
		for old in subtree:
			map[old] = KitDoc.new_id()
		var root_item: Dictionary = KitDoc.find_item(doc, root).duplicate(true)
		var root_placement := _placement_for_copy(work, root_item, world)
		if root_placement.is_empty():
			notice.emit("Couldn't find a free mount for the copy of the %s." % _type_name(root_item["type"]).to_lower())
			continue
		if root_placement.has("_holder"):
			work["items"].append(root_placement["_holder"])
			root_placement.erase("_holder")
		var copied := {}
		for old in subtree:
			var copy: Dictionary = KitDoc.find_item(doc, old).duplicate(true)
			copy["id"] = map[old]
			copy["locked"] = false
			# Written out: a copy of the first snare is not the first itself.
			var importance := Importance.of(doc, KitDoc.find_item(doc, old))
			if importance != "":
				copy["importance"] = importance
			if old == root:
				copy["placement"] = root_placement
			else:
				copy["placement"]["parent"] = map[copy["placement"]["parent"]]
			work["items"].append(copy)
			copied[copy["id"]] = true
		var new_root: String = map[root]
		var holder: String = root_placement.get("parent", "") if root_placement.get("kind", "") == "mount" else ""
		if holder != "" and KitDoc.index_of(doc, holder) < 0:
			copied[holder] = true
			new_root = holder
		var hall := _hall_of(work)
		_settle(work, doc)
		var refused := _copy_refused(work, new_root, copied, root_item, hall)
		if refused != "":
			work["items"] = work["items"].filter(func(it: Dictionary) -> bool: return not copied.has(it["id"]))
			_put_hall(work, hall)
			notice.emit(refused)
			continue
		# One at a time, so each copy sees the inputs taken by those before it.
		for old in subtree:
			Patch.replug_copy(work, KitDoc.find_item(work, map[old]))
		new_roots.append(map[root])
	if new_roots.is_empty():
		return new_roots
	# After the last copy was nudged (_find_room) or left out.
	_settle(work, doc)
	_snapshot()
	doc = work
	changed.emit("items")
	return new_roots


## Why the copies `copied` in `work` (root `root_id`, a copy of `item`) can't
## go on, with every check a hand edit gets (_blocked); "" when they can,
## moved to where they can. A piece built for you can't be copied anywhere
## (StageRules.refusal). A deck's, a PA wing's or a dock's copy (STANDING),
## and a copy of stairs or a ramp (STEPS), goes edge to edge beside it, on
## the first side the store takes (_beside), as they can't overlap; when
## none, it is refused with the first side's reason. Any other moves to the
## nearest room (_find_room). `hall` is the hall before the copies went on
## (_hall_of): it grows round the side or the spot a copy lands at alone.
func _copy_refused(work: Dictionary, root_id: String, copied: Dictionary, item: Dictionary, hall: Array) -> String:
	var refused := StageRules.refusal(doc, work)
	if refused != "" and refused != StageRules.OVERLAP and refused != StageRules.STEPS_OVERLAP:
		return refused  # A piece built for you, wherever its copy goes.
	var check := {}
	if _goes_beside(item):
		var idx := KitDoc.index_of(work, root_id)
		var first := ""
		for spot in _beside(item):
			# The hall grows round this spot alone, not those tried before it.
			_put_hall(work, hall)
			work["items"][idx]["placement"] = spot
			_settle(work, doc)
			var why := _blocked(work, copied, check)
			if why == "":
				return ""
			if first == "":
				first = why
		return first
	if _blocked(work, copied, check) == "":
		return ""
	var none := "There is no room for a copy of the %s." % _type_name(item["type"]).to_lower()
	if not _find_room(work, root_id, copied, check):
		return none
	# It moved, and a top of its own with it (stairs, a ramp, truss): the
	# hall grows round where it went, not round the spot it was refused at.
	_put_hall(work, hall)
	_settle(work, doc)
	return none if _blocked(work, copied, check) != "" else ""


## Whether `item`'s copy goes beside it: a deck, a PA wing or a dock
## (STANDING), stairs or a ramp (STEPS), on the floor.
static func _goes_beside(item: Dictionary) -> bool:
	return (StageRules.STANDING.has(item["type"]) or StageRules.STEPS.has(item["type"])) and item["placement"]["kind"] == "floor"


## The spots edge to edge beside `item` (_goes_beside), turned as it is:
## past the +X, -X, +Z and -Z sides of its footprint (StageSurface.SOURCES,
## StageDecks.beside).
static func _beside(item: Dictionary) -> Array[Dictionary]:
	var p: Dictionary = item["placement"]
	var r: Rect2 = (StageSurface.SOURCES[item["type"]]["rect"] as Callable).call(item)
	var out: Array[Dictionary] = []
	for at in StageDecks.beside(r, r.size, r.get_center()):
		out.append(KitDoc.floor_placement(at.x, at.y, p["rot_y"]))
	return out


func _placement_for_copy(work: Dictionary, item: Dictionary, world: Dictionary) -> Dictionary:
	var p: Dictionary = item["placement"]
	if RoomPieces.is_room_piece(item):
		return RoomPieces.copy_placement(work, item)
	if p["kind"] == "floor":
		if _goes_beside(item):
			return _beside(item)[0]
		return KitDoc.floor_placement(float(p["x"]) + 0.25, p["z"], p["rot_y"])
	var parent := KitDoc.find_item(work, p["parent"])
	var ptype := PartRegistry.get_type(parent.get("type", ""))
	if ptype != null:
		var s := ptype.socket(parent["params"], p["socket"])
		if s != null and s.is_tube():
			var next := float(p["along"]) + 0.1
			next = fposmod(next, 1.0) if s.kind == Socket.HOOP else minf(next, 1.0)  # a hoop has no end
			return KitDoc.mount_placement(p["parent"], p["socket"], next, p["spin"])
		for other in ptype.sockets(parent["params"]):
			if MountRules.can_mount(work, item["type"], "", p["parent"], other.id) == "":
				return KitDoc.mount_placement(p["parent"], other.id, 0.5, p["spin"])
	var t := PartRegistry.get_type(item["type"])
	var holder := PartRegistry.get_type(t.default_holder) if t != null and t.default_holder != "" else null
	if holder == null:
		return {}
	for s in holder.sockets(holder.defaults()):
		if t.mounts_on.has(s.kind):
			var origin: Vector3 = (world["xforms"].get(item["id"], Transform3D.IDENTITY) as Transform3D).origin
			var hid := KitDoc.new_id()
			var placement := KitDoc.mount_placement(hid, s.id, 0.5, 0.0)
			placement["_holder"] = {"id": hid, "type": t.default_holder, "params": holder.defaults(), "placement": KitDoc.floor_placement(origin.x + 0.3, origin.z), "locked": false}
			return placement
	return {}


## Mirrors the whole kit (KitMirror), unless that would put pieces through
## each other (stand legs and pedals are not symmetric). The riser goes with
## it, and its decks follow it (StageRules.relay); the stage, its gear and
## what is mounted on them stay where they are.
func mirror_kit() -> void:
	var work := KitMirror.mirrored(doc)
	StageRules.relay(work)
	_settle(work, doc)
	var all := {}
	for it in doc["items"]:
		all[it["id"]] = true
	var reason := _blocked(work, all, {})
	if reason != "":
		notice.emit("Can't mirror the kit: %s" % reason)
		return
	_snapshot()
	doc = work
	changed.emit("items")


## Deck by deck: lays the stage out from the sliders again in place of the
## custom layout (StageRules.start_again), as one undo step. Nothing happens
## in Built for you.
func restart_stage() -> void:
	var work: Dictionary = doc.duplicate(true)
	StageRules.start_again(work)
	_settle(work, doc)
	if work == doc:
		return
	_snapshot()
	doc = work
	changed.emit("items")


# --- settings ------------------------------------------------------------

## Returns the value a setting would store (clamped/coerced), or null if invalid.
static func coerce_setting(path: String, value: Variant) -> Variant:
	if not _SETTINGS.has(path):
		return null
	var rule: Dictionary = _SETTINGS[path]
	match rule["type"]:
		TYPE_FLOAT:
			if typeof(value) != TYPE_FLOAT and typeof(value) != TYPE_INT:
				return null
			return clampf(float(value), rule["min"], rule["max"])
		TYPE_BOOL:
			return value if typeof(value) == TYPE_BOOL else null
		TYPE_STRING:
			if typeof(value) != TYPE_STRING:
				return null
			if rule.has("options") and not rule["options"].has(value):
				return null
			# A material id that can cover this kind of surface.
			if rule.has("material") and not (AcousticMaterials.MATERIALS.has(value)
					and AcousticMaterials.MATERIALS[value]["on"].has(rule["material"])):
				return null
			return value
	return null


static func setting_paths() -> Array:
	return _SETTINGS.keys()


## Sets the kit setting at `path` to `value` (coerce_setting), with what
## follows from it (RoomRules.after_setting), as one undo step. A stage
## width or depth the hall's walls stop short says so (StageRules.
## HALL_STOPS), once a gesture: a slider held past them sends every move.
func set_setting(path: String, value: Variant) -> void:
	if not _SETTINGS.has(path):
		push_error("Unknown kit setting '%s'" % path)
		return
	var v: Variant = coerce_setting(path, value)
	if v == null:
		return
	var keys := path.split(".")
	var target: Dictionary = doc
	for i in keys.size() - 1:
		target = target[keys[i]]
	var before: Variant = target[keys[-1]]
	if before == v:
		return
	var work: Dictionary = doc.duplicate(true)
	target = work
	for i in keys.size() - 1:
		target = target[keys[i]]
	target[keys[-1]] = v
	# Which syncs the surface too (StageRules.after_setting).
	RoomRules.after_setting(work, path, before)
	# A stage slider the hall's walls stopped says so, once a drag.
	if path in ["environment.stage.width", "environment.stage.depth"] \
			and StageRules.stopped_by_walls(work, keys[-1], float(v)) and not (_gesture_depth > 0 and _walls_told):
		_walls_told = _gesture_depth > 0
		notice.emit(StageRules.HALL_STOPS)
	# A limit may put the value straight back: then there is nothing to undo,
	# but whoever showed the value still has to hear.
	if work != doc:
		_snapshot()
		doc = work
	changed.emit("settings")


# --- changes (a tip's fix) -----------------------------------------------

## A copy of `base` with `changes` made in order, unchecked. A change is one of
## {"id", "params": patch}, sanitized as update_params does; {"id",
## "placement"}, a floor or mount placement cleaned as set_placement does; or
## {"setting", "value"}, coerced as set_setting does, then
## RoomRules.after_setting, told the value it replaced. A change naming a
## piece that isn't there or a setting that can't take the value is skipped.
static func with_changes(base: Dictionary, changes: Array) -> Dictionary:
	return _changed(base, changes)["work"]


## "" when `changes` are clean against `base` (default: the kit), else why
## not: a piece or setting that isn't there, a locked piece (or one with a
## locked piece on it), a mount the piece can't go on, a stage rule
## (StageRules.refusal), a new pair of pieces through each other or a piece
## newly through a wall (as a hand edit is checked), or a setting that leaves
## a piece outside the walls that wasn't.
func check_changes(changes: Array, base: Dictionary = {}) -> String:
	return _checked(changes, base)["reason"]


## Makes `changes` as one undo step if check_changes passes them, and returns
## ""; else returns the refusal and changes nothing.
func apply_changes(changes: Array) -> String:
	var r := _checked(changes, {})
	if r["reason"] != "":
		return r["reason"]
	if r["work"] == doc:
		return ""
	_snapshot()
	doc = r["work"]
	_announce("settings" if r["settings"] else "items")
	return ""


func _checked(changes: Array, base: Dictionary) -> Dictionary:
	var from: Dictionary = base if not base.is_empty() else doc
	var r := _changed(from, changes)
	if r["reason"] != "":
		return r
	var work: Dictionary = r["work"]
	for id in r["moved"]:
		var ids := KitDoc.descendants_of(from, id)
		ids.append(id)
		for d in ids:
			if KitDoc.find_item(from, d).get("locked", false):
				r["reason"] = "That piece is locked. Unlock it to move it."
				return r
	for id in r["mounts"]:
		var it := KitDoc.find_item(work, id)
		var p: Dictionary = it["placement"]
		r["reason"] = MountRules.can_mount(work, it["type"], id, p["parent"], p["socket"])
		if r["reason"] != "":
			return r
	r["reason"] = _blocked(work, r["moved"], {"base": from})
	if r["reason"] == "" and r["settings"]:
		r["reason"] = _new_outside(from, work)
	return r


## {"work": the changed copy, "moved": {id: true} of the pieces changed,
## "mounts": {id: true} of those given a mount, "settings": whether a setting
## changed, "reason": "" or why a change couldn't be made}.
static func _changed(base: Dictionary, changes: Array) -> Dictionary:
	var work: Dictionary = base.duplicate(true)
	var r := {"work": work, "moved": {}, "mounts": {}, "settings": false, "reason": ""}
	var refuse := func(reason: String) -> void:
		if r["reason"] == "":
			r["reason"] = reason
	for ch in changes:
		if ch.has("setting"):
			var path: String = ch["setting"]
			var v: Variant = coerce_setting(path, ch.get("value"))
			if v == null:
				refuse.call("That setting can't be changed.")
				continue
			var keys := path.split(".")
			var target: Dictionary = work
			for i in keys.size() - 1:
				target = target[keys[i]]
			var before: Variant = target.get(keys[-1])
			target[keys[-1]] = v
			RoomRules.after_setting(work, path, before)
			r["settings"] = true
			continue
		var id: String = ch.get("id", "")
		var idx := KitDoc.index_of(work, id)
		var t := PartRegistry.get_type(work["items"][idx]["type"]) if idx >= 0 else null
		if t == null:
			refuse.call("That piece is no longer in the kit.")
			continue
		var it: Dictionary = work["items"][idx]
		if ch.has("params"):
			var merged: Dictionary = it["params"].duplicate()
			merged.merge(ch["params"], true)
			it["params"] = ParamDef.sanitize(t.params, merged, work["free_mode"])
		if ch.has("placement"):
			var p: Dictionary = ch["placement"]
			match p.get("kind", ""):
				"mount":
					it["placement"] = KitDoc.mount_placement(p.get("parent", ""), p.get("socket", ""), clampf(p.get("along", 0.5), 0.0, 1.0), p.get("spin", 0.0))
					r["mounts"][id] = true
				"floor":
					if t.is_floor():
						it["placement"] = KitDoc.floor_placement(p.get("x", 0.0), p.get("z", 0.0), p.get("rot_y", 0.0))
						r["mounts"].erase(id)
					else:
						refuse.call("A %s can't stand on the floor by itself." % t.name.to_lower())
				_:
					refuse.call("A %s can't go there." % t.name.to_lower())
		r["moved"][id] = true
	# A setting's change has synced the surface already (RoomRules.after_setting).
	if not r["moved"].is_empty():
		_settle(work, base)
	return r


## "" when `after` has no piece outside the walls that `before` didn't,
## else a message naming the first.
static func _new_outside(before: Dictionary, after: Dictionary) -> String:
	var world := KitWorld.compute(after)
	var outside := RoomFit.outside_ids(after, world)
	if outside.is_empty():
		return ""
	var was := RoomFit.outside_ids(before, KitWorld.compute(before))
	for id in outside:
		if not was.has(id):
			var it := KitDoc.find_item(after, id)
			return "%s would go through %s." % [PartRegistry.get_type(it["type"]).parts_label(it["params"], after.get("units", "in")), RoomFit.blocked_by(after, world, id)]
	return ""


# --- helpers -------------------------------------------------------------

## Removes from `d` the pieces on sockets `parent_id` no longer has (and
## what is on them). Returns how many went.
func _drop_children_without_socket(d: Dictionary, parent_id: String) -> int:
	var parent := KitDoc.find_item(d, parent_id)
	var t := PartRegistry.get_type(parent["type"])
	var gone := {}
	for child in KitDoc.children_of(d, parent_id):
		var sid: String = KitDoc.find_item(d, child)["placement"]["socket"]
		if t.socket(parent["params"], sid) == null:
			gone[child] = true
			for c in KitDoc.descendants_of(d, child):
				gone[c] = true
	if not gone.is_empty():
		d["items"] = d["items"].filter(func(it): return not gone.has(it["id"]))
	return gone.size()


## Why `after`, an edit of the kit (or of check's "base"), can't land: a
## stage rule (StageRules.refusal), or a piece newly through a wall or
## another (_new_overlap); "" when it can.
func _blocked(after: Dictionary, moved: Dictionary, check: Dictionary) -> String:
	var reason := StageRules.refusal(check.get("base", doc), after)
	return reason if reason != "" else _new_overlap(after, moved, check)


## "" when `after` puts no new piece through a wall (RoomFit) and no new pair
## of pieces through each other, among `moved` ({id: true}) and anything
## mounted on them, that the current kit does not already have; otherwise a
## message naming the first new one, moved piece first. `check` ({}) carries
## what one edit's repeated checks can share; a "base" in it is the kit to
## compare with in place of the current one. Pieces in the background (the
## stage's structure, the rug) go through nothing (Overlap skips them), so
## an edit of those alone, with no walls, needs no look; but stairs and a
## ramp are solid to the kit (Overlap.steps_shape).
func _new_overlap(after: Dictionary, moved: Dictionary, check: Dictionary) -> String:
	if not check.has("only"):
		var only := {}
		var shaped := false
		for id in moved:
			var idx := KitDoc.index_of(after, id)
			if idx >= 0:
				only[id] = true
				for c in KitDoc.descendants_of(after, id):
					only[c] = true
		for id in only:
			var t := PartRegistry.get_type(KitDoc.find_item(after, id).get("type", ""))
			shaped = shaped or (t != null and (not t.background or StageRules.STEPS.has(t.id)))
		check["only"] = only
		check["shaped"] = shaped
	var only: Dictionary = check["only"]
	if only.is_empty():
		return ""
	var walls := RoomGeometry.enabled(after["environment"])
	if not check["shaped"] and not walls:
		return ""
	var world := _world_after(after, check)
	_checked_world = [after, world]
	var walled := _new_through_wall(after, world, only, check) if walls else ""
	if walled != "" or not check["shaped"]:
		return walled
	var pairs := Overlap.pairs(after, world, only)
	if pairs.is_empty():
		return ""
	if not check.has("before"):
		var base: Dictionary = check.get("base", doc)
		var was: Dictionary = _world_now[1] if not _world_now.is_empty() and is_same(_world_now[0], base) else KitWorld.compute(base)
		check["before"] = Overlap.pair_keys(base, was, only)
	var before: Dictionary = check["before"]
	var units: String = after.get("units", "in")
	for pair in pairs:
		var a: Dictionary = pair[0]
		var b: Dictionary = pair[1]
		if before.has(Overlap.key_of(a["id"], b["id"])):
			continue
		if not only.has(a["id"]):
			var swap := a
			a = b
			b = swap
		return "%s would go through %s." % [(a["type"] as PartType).parts_label(a["item"]["params"], units), (b["type"] as PartType).parts_label(b["item"]["params"], units)]
	return ""


## The world of `after`, an edit of the current kit (or of `check`'s
## "base"): when the edit moved floor pieces alone (its "edited", a few, as
## _edit_floor makes them) over the same surface, the world of the kit it
## was made from (_world_now) with those and what is mounted on them worked
## out again (KitWorld.compute_subtree: nothing else can move); else worked
## out whole.
func _world_after(after: Dictionary, check: Dictionary) -> Dictionary:
	var base: Dictionary = check.get("base", doc)
	var edited: Array = check.get("edited", [])
	if edited.is_empty() or edited.size() > _SUBTREE_MAX or _world_now.is_empty() or not is_same(_world_now[0], base) \
			or not is_same(after["environment"].get("surface"), base["environment"].get("surface")):
		return KitWorld.compute(after)
	var world: Dictionary = _world_now[1]
	for id: String in edited:
		world = KitWorld.compute_subtree(after, world, id)
	return world


## More pieces moved at once than this, their world is worked out whole:
## it is quicker.
const _SUBTREE_MAX := 4


## `_new_overlap` for the walls: the first of `only` that is through a wall
## (or the stage or riser) in `after` and wasn't in the current kit (or
## check's "base").
func _new_through_wall(after: Dictionary, world: Dictionary, only: Dictionary, check: Dictionary) -> String:
	if not RoomGeometry.enabled(after["environment"]):
		return ""
	var base: Dictionary = check.get("base", doc)
	for id in only:
		var through := RoomFit.blocked_by(after, world, id)
		if through == "":
			continue
		if not check.has("world"):
			check["world"] = KitWorld.compute(base)
		if RoomFit.blocked_by(base, check["world"], id) != "":
			continue
		var it := KitDoc.find_item(after, id)
		return "%s would go through %s." % [PartRegistry.get_type(it["type"]).parts_label(it["params"], after.get("units", "in")), through]
	return ""


## Moves `root_id` in `work` (with what is on it) to the nearest spot where
## `_blocked` finds nothing: floor spots in rings around it, or spots along
## its tube. Returns false, leaving it where it was, if none is clear.
func _find_room(work: Dictionary, root_id: String, moved: Dictionary, check: Dictionary) -> bool:
	var idx := KitDoc.index_of(work, root_id)
	if idx < 0:
		return false
	var p: Dictionary = work["items"][idx]["placement"]
	var start: Dictionary = p.duplicate()
	var tries: Array[Dictionary] = []
	if p["kind"] == "floor":
		for ring in range(1, ROOM_RINGS + 1):
			for k in 8:
				var a := TAU * k / 8.0
				var spot := start.duplicate()
				spot["x"] = float(start["x"]) + cos(a) * ROOM_STEP * ring
				spot["z"] = float(start["z"]) + sin(a) * ROOM_STEP * ring
				tries.append(spot)
	elif p["kind"] == "mount":
		var parent := KitDoc.find_item(work, p["parent"])
		var pt := PartRegistry.get_type(parent.get("type", ""))
		var s := pt.socket(parent["params"], p["socket"]) if pt != null else null
		if s != null and s.is_tube():
			for k in range(1, int(1.0 / ROOM_ALONG_STEP) + 1):
				for side in [1.0, -1.0]:
					var along: float = float(start["along"]) + side * k * ROOM_ALONG_STEP
					if along >= 0.0 and along <= 1.0:
						var spot := start.duplicate()
						spot["along"] = along
						tries.append(spot)
	for spot in tries:
		work["items"][idx]["placement"] = spot
		if _blocked(work, moved, check) == "":
			return true
	work["items"][idx]["placement"] = start
	return false


func _notice_removed(n: int) -> void:
	notice.emit("1 piece was removed because its mount went away." if n == 1 else "%d pieces were removed because their mount went away." % n)


func _type_name(type_id: String) -> String:
	var t := PartRegistry.get_type(type_id)
	return t.name if t != null else type_id
