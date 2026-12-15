class_name KitStore
extends RefCounted
## Owns the kit document. Every edit goes through here and can be undone.

signal changed(reason: String)  # "load" | "items" | "params" | "settings" | "undo" | "redo"
signal notice(text: String)

const MAX_HISTORY := 200
const _SETTINGS := {
	"name": {"type": TYPE_STRING},
	"units": {"type": TYPE_STRING, "options": ["in", "cm"]},
	"free_mode": {"type": TYPE_BOOL},
	"environment.mode": {"type": TYPE_STRING, "options": ["floor", "stage"]},
	"environment.stage.width": {"type": TYPE_FLOAT, "min": 2.0, "max": 20.0},
	"environment.stage.depth": {"type": TYPE_FLOAT, "min": 2.0, "max": 15.0},
	"environment.stage.height": {"type": TYPE_FLOAT, "min": 0.2, "max": 1.5},
	"environment.riser.enabled": {"type": TYPE_BOOL},
	"environment.riser.width": {"type": TYPE_FLOAT, "min": 1.0, "max": 4.0},
	"environment.riser.depth": {"type": TYPE_FLOAT, "min": 1.0, "max": 4.0},
	"environment.riser.height": {"type": TYPE_FLOAT, "min": 0.1, "max": 0.8},
	"environment.riser.x": {"type": TYPE_FLOAT, "min": -20.0, "max": 20.0},
	"environment.riser.z": {"type": TYPE_FLOAT, "min": -20.0, "max": 20.0},
	"drummer.visible": {"type": TYPE_BOOL},
	"drummer.height_cm": {"type": TYPE_FLOAT, "min": 150.0, "max": 200.0},
	"drummer.show_reach": {"type": TYPE_BOOL},
}

var doc: Dictionary
var _undo: Array[Dictionary] = []
var _redo: Array[Dictionary] = []
var _gesture_depth := 0
var _gesture_snapshot_taken := false


func _init(initial: Dictionary = {}) -> void:
	doc = initial.duplicate(true) if not initial.is_empty() else KitDoc.new_doc()


# --- history -------------------------------------------------------------

func begin_gesture() -> void:
	if _gesture_depth == 0:
		_gesture_snapshot_taken = false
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
	_undo.clear()
	_redo.clear()
	changed.emit("load")


## Swaps in a whole new kit (a starter, a new empty kit) as one undo step.
func replace_doc(d: Dictionary) -> void:
	_snapshot()
	doc = d.duplicate(true)
	changed.emit("load")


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
## Refuses the whole batch if any piece can't go on.
func add_items(specs: Array, updates: Dictionary = {}) -> PackedStringArray:
	var work: Dictionary = doc.duplicate(true)
	for uid in updates:
		var idx := KitDoc.index_of(work, uid)
		var ut := PartRegistry.get_type(work["items"][idx]["type"]) if idx >= 0 else null
		if ut == null:
			notice.emit("That piece is no longer in the kit.")
			return PackedStringArray()
		var merged: Dictionary = work["items"][idx]["params"].duplicate()
		merged.merge(updates[uid], true)
		work["items"][idx]["params"] = ParamDef.sanitize(ut.params, merged, work["free_mode"])
	var refs := {}
	var ids := PackedStringArray()
	for spec in specs:
		var t := PartRegistry.get_type(spec["type"])
		if t == null:
			notice.emit("Unknown part type '%s'." % spec["type"])
			return PackedStringArray()
		var id := KitDoc.new_id()
		var src: Dictionary = spec["placement"]
		var placement: Dictionary
		if src["kind"] == "floor":
			placement = KitDoc.floor_placement(src.get("x", 0.0), src.get("z", 0.0), src.get("rot_y", 0.0))
		else:
			var parent: String = refs.get(src["parent_ref"], "") if src.has("parent_ref") else src.get("parent", "")
			placement = KitDoc.mount_placement(parent, src["socket"], src.get("along", 0.5), src.get("spin", 0.0))
			var reason := MountRules.can_mount(work, spec["type"], "", parent, src["socket"])
			if reason != "":
				notice.emit(reason)
				return PackedStringArray()
		work["items"].append({"id": id, "type": spec["type"], "params": ParamDef.sanitize(t.params, spec.get("params", {}), work["free_mode"]), "placement": placement, "locked": false})
		refs[spec.get("ref", id)] = id
		ids.append(id)
	_snapshot()
	doc = work
	changed.emit("items")
	return ids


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
	_snapshot()
	doc["items"][idx]["params"] = clean
	_drop_children_without_socket(id)
	changed.emit("params")


func set_placement(id: String, placement: Dictionary) -> String:
	var idx := KitDoc.index_of(doc, id)
	if idx < 0:
		return "That piece no longer exists."
	var it: Dictionary = doc["items"][idx]
	var clean: Dictionary
	if placement["kind"] == "mount":
		var reason := MountRules.can_mount(doc, it["type"], id, placement["parent"], placement["socket"])
		if reason != "":
			return reason
		clean = KitDoc.mount_placement(placement["parent"], placement["socket"], clampf(placement.get("along", 0.5), 0.0, 1.0), placement.get("spin", 0.0))
	else:
		var t := PartRegistry.get_type(it["type"])
		if t != null and not t.is_floor():
			return "A %s can't stand on the floor by itself." % t.name.to_lower()
		clean = KitDoc.floor_placement(placement.get("x", 0.0), placement.get("z", 0.0), placement.get("rot_y", 0.0))
	if clean == it["placement"]:
		return ""
	_snapshot()
	doc["items"][idx]["placement"] = clean
	changed.emit("items")
	return ""


func remove(ids: PackedStringArray) -> void:
	var gone := {}
	for id in ids:
		if KitDoc.index_of(doc, id) >= 0:
			gone[id] = true
			for d in KitDoc.descendants_of(doc, id):
				gone[d] = true
	if gone.is_empty():
		return
	_snapshot()
	doc["items"] = doc["items"].filter(func(it): return not gone.has(it["id"]))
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


func move_floor(ids: PackedStringArray, dx: float, dz: float) -> void:
	_edit_floor(ids, func(p: Dictionary) -> void:
		p["x"] = float(p["x"]) + dx
		p["z"] = float(p["z"]) + dz)


func rotate_floor(ids: PackedStringArray, degrees: float, center: Vector2) -> void:
	var b := Basis(Vector3.UP, deg_to_rad(degrees))
	_edit_floor(ids, func(p: Dictionary) -> void:
		var v := b * Vector3(float(p["x"]) - center.x, 0, float(p["z"]) - center.y)
		p["x"] = center.x + v.x
		p["z"] = center.y + v.z
		p["rot_y"] = wrapf(float(p["rot_y"]) + degrees, -180.0, 180.0))


func _edit_floor(ids: PackedStringArray, fn: Callable) -> void:
	var targets: Array[int] = []
	for id in ids:
		var idx := KitDoc.index_of(doc, id)
		if idx >= 0 and doc["items"][idx]["placement"]["kind"] == "floor" and not doc["items"][idx]["locked"]:
			targets.append(idx)
	if targets.is_empty():
		return
	_snapshot()
	for idx in targets:
		fn.call(doc["items"][idx]["placement"])
	changed.emit("items")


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
		for old in subtree:
			var copy: Dictionary = KitDoc.find_item(doc, old).duplicate(true)
			copy["id"] = map[old]
			copy["locked"] = false
			if old == root:
				copy["placement"] = root_placement
			else:
				copy["placement"]["parent"] = map[copy["placement"]["parent"]]
			work["items"].append(copy)
		new_roots.append(map[root])
	if new_roots.is_empty():
		return new_roots
	_snapshot()
	doc = work
	changed.emit("items")
	return new_roots


func _placement_for_copy(work: Dictionary, item: Dictionary, world: Dictionary) -> Dictionary:
	var p: Dictionary = item["placement"]
	if p["kind"] == "floor":
		return KitDoc.floor_placement(float(p["x"]) + 0.25, p["z"], p["rot_y"])
	var parent := KitDoc.find_item(work, p["parent"])
	var ptype := PartRegistry.get_type(parent.get("type", ""))
	if ptype != null:
		var s := ptype.socket(parent["params"], p["socket"])
		if s != null and s.is_tube():
			return KitDoc.mount_placement(p["parent"], p["socket"], minf(float(p["along"]) + 0.1, 1.0), p["spin"])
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


func mirror_kit() -> void:
	_snapshot()
	doc = KitMirror.mirrored(doc)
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
			return value
	return null


static func setting_paths() -> Array:
	return _SETTINGS.keys()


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
	if target[keys[-1]] == v:
		return
	_snapshot()
	target = doc
	for i in keys.size() - 1:
		target = target[keys[i]]
	target[keys[-1]] = v
	changed.emit("settings")


# --- helpers -------------------------------------------------------------

func _drop_children_without_socket(parent_id: String) -> void:
	var parent := KitDoc.find_item(doc, parent_id)
	var t := PartRegistry.get_type(parent["type"])
	var gone := {}
	for child in KitDoc.children_of(doc, parent_id):
		var sid: String = KitDoc.find_item(doc, child)["placement"]["socket"]
		if t.socket(parent["params"], sid) == null:
			gone[child] = true
			for d in KitDoc.descendants_of(doc, child):
				gone[d] = true
	if gone.is_empty():
		return
	doc["items"] = doc["items"].filter(func(it): return not gone.has(it["id"]))
	_notice_removed(gone.size())


func _notice_removed(n: int) -> void:
	notice.emit("1 piece was removed because its mount went away." if n == 1 else "%d pieces were removed because their mount went away." % n)


func _type_name(type_id: String) -> String:
	var t := PartRegistry.get_type(type_id)
	return t.name if t != null else type_id
