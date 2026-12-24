class_name KitFile
## Reads and writes *.drumkit.json files, repairing what it can.

const EXTENSION := ".drumkit.json"
## version -> Callable(raw doc) -> raw doc, upgrading to version + 1.
static var MIGRATIONS := {1: _cymbals_by_type}
## Marks a raw item a migration rewrote from the single "Cymbal" (never saved).
const _FROM_CYMBAL := "_from_cymbal"


## Decimal places a kit file keeps (a nanometre, a billionth of a degree).
## Godot reads about one long number in eight back one step off in its last
## digit; numbers rounded to this many places read back to the same rounding,
## so saving an opened kit again gives the same file.
const DECIMALS := 9


static func serialize(doc: Dictionary) -> String:
	var out: Dictionary = _rounded(doc)
	# Always written, so the kit opens the same everywhere.
	for it in out["items"]:
		var value := Importance.of(doc, it)
		if value != "":
			it["importance"] = value
	return JSON.stringify(out, "\t", true, true)


## A copy of `v` with every float rounded to DECIMALS places.
static func _rounded(v: Variant) -> Variant:
	match typeof(v):
		TYPE_FLOAT:
			return String.num(v, DECIMALS).to_float()
		TYPE_DICTIONARY:
			var out := {}
			for k in v:
				out[k] = _rounded(v[k])
			return out
		TYPE_ARRAY:
			var out := []
			for e in v:
				out.append(_rounded(e))
			return out
	return v


## {"doc": Dictionary, "notes": PackedStringArray} or {"error": String}.
static func parse(text: String) -> Dictionary:
	var json := JSON.new()
	if text.strip_edges() == "" or json.parse(text) != OK or typeof(json.data) != TYPE_DICTIONARY:
		return {"error": "This isn't a drum kit file."}
	var raw: Dictionary = json.data
	if raw.get("format", "") != KitDoc.FORMAT:
		return {"error": "This isn't a drum kit file."}
	var version := int(raw.get("version", 1)) if typeof(raw.get("version", 1)) in [TYPE_INT, TYPE_FLOAT] else 1
	if version > KitDoc.VERSION:
		return {"error": "This kit was made by a newer version of the app."}
	while version < KitDoc.VERSION:
		if MIGRATIONS.has(version):
			raw = MIGRATIONS[version].call(raw)
		version += 1
	var notes := PackedStringArray()
	var doc := KitDoc.new_doc(str(raw["name"]) if typeof(raw.get("name")) == TYPE_STRING else "Untitled kit")
	# The room starts as the file's own setting has it, so a file without a
	# room (version 2), or with parts of one, gets that setting's.
	var mode: Variant = KitStore.coerce_setting("environment.mode", _dig(raw, "environment.mode"))
	if mode != null:
		doc["environment"]["room"].merge(RoomRules.defaults(mode), true)
	for path in KitStore.setting_paths():
		if path == "name":
			continue
		var v: Variant = _dig(raw, path)
		if v != null:
			var clean: Variant = KitStore.coerce_setting(path, v)
			if clean != null:
				_put(doc, path, clean)
	# The room each setting keeps while the other is in use.
	doc["environment"]["room"]["saved"] = RoomRules.clean_saved(_dig(raw, "environment.room.saved"))
	var items: Array = []
	var unknown: Array[String] = []
	var seen_ids := {}
	var resized := 0
	# The room pieces put away while the walls are off are cleaned like the
	# rest, then go back where the walls say (RoomRules.place_pieces). So are
	# the pieces each setting keeps with its saved room ("" is the kit's own).
	var raw_items: Array = []
	var raw_where: Array[String] = []
	var lists := {"": [raw.get("items", []), _dig(raw, "environment.room.hidden_pieces")]}
	for setting: String in doc["environment"]["room"]["saved"]:
		lists[setting] = [_dig(raw, "environment.room.saved.%s.pieces" % setting)]
	for where: String in lists:
		for list: Variant in lists[where]:
			if typeof(list) == TYPE_ARRAY:
				raw_items.append_array(list)
				for i in (list as Array).size():
					raw_where.append(where)
	var saved_pieces := {}
	for n in raw_items.size():
		var r: Variant = raw_items[n]
		if typeof(r) != TYPE_DICTIONARY:
			continue
		var placement := _clean_placement(r.get("placement"))
		# A panel takes the type of the surface it is on.
		var type_id := RoomPieces.type_for_surface(str(r.get("type", "")), placement.get("surface", ""))
		var t := PartRegistry.get_type(type_id)
		if t == null:
			unknown.append(type_id)
			continue
		var id: String = str(r.get("id", ""))
		if id == "" or seen_ids.has(id):
			id = KitDoc.new_id()
		seen_ids[id] = true
		var params: Dictionary = r["params"] if typeof(r.get("params")) == TYPE_DICTIONARY else {}
		var clean := ParamDef.sanitize(t.params, params, doc["free_mode"])
		if r.get(_FROM_CYMBAL, false) and params.has("size") and clean["size"] != params["size"]:
			resized += 1
		var item := {
			"id": id,
			"type": type_id,
			"params": clean,
			"placement": placement,
			"locked": r.get("locked", false) if typeof(r.get("locked")) == TYPE_BOOL else false,
		}
		# Missing or unknown, it starts at its type's value (Importance.of).
		var importance := Importance.clean(r.get("importance"))
		if importance != "" and Importance.playable(type_id):
			item["importance"] = importance
		if raw_where[n] != "":
			(saved_pieces.get_or_add(raw_where[n], []) as Array).append(item)
		else:
			items.append(item)
	if resized > 0:
		notes.append("Adjusted 1 cymbal size to fit its new catalog entry." if resized == 1 else "Adjusted %d cymbal sizes to fit their new catalog entries." % resized)
	if unknown.size() > 0:
		var names := ", ".join(unknown.map(func(n): return "'%s'" % n))
		notes.append("Skipped %d unknown part%s: %s." % [unknown.size(), "" if unknown.size() == 1 else "s", names])
	var accepted := _accepted_ids(doc, items)
	# A room piece (by its type or its place) is dropped for having no valid
	# place; any other piece for the mount it needs not being there.
	var removed := 0
	var homeless := 0
	for it in items:
		if accepted.has(it["id"]):
			continue
		if RoomPieces.is_room_piece(it) or RoomPieces.is_room_type(it["type"]):
			homeless += 1
		else:
			removed += 1
	doc["items"] = items.filter(func(it): return accepted.has(it["id"]))
	# A saved room keeps only room pieces with a valid place.
	for setting: String in saved_pieces:
		var keep: Array = []
		for it: Dictionary in saved_pieces[setting]:
			if RoomPieces.is_room_piece(it) and RoomPieces.fits(it["type"], it["placement"]):
				keep.append(it)
			else:
				homeless += 1
		if not keep.is_empty():
			doc["environment"]["room"]["saved"][setting]["pieces"] = keep
	if removed > 0:
		notes.append("Removed 1 piece whose mount was missing." if removed == 1 else "Removed %d pieces whose mount was missing." % removed)
	if homeless > 0:
		notes.append("Removed 1 room piece that had no valid place." if homeless == 1 else "Removed %d room pieces that had no valid place." % homeless)
	RoomRules.enforce(doc)
	RoomRules.place_pieces(doc)
	RoomRules.keep_pieces_inside(doc)
	RoomRules.sync_trap_heights(doc)
	return {"doc": doc, "notes": notes}


## Version 1 to 2: the single "Cymbal" becomes the entry for its Type, with
## its size, weight, finish, rivets and upside down kept; holes switched on
## become O-Zone holes. An unknown or missing Type opens as a crash.
static func _cymbals_by_type(raw: Dictionary) -> Dictionary:
	var items: Variant = raw.get("items", [])
	if typeof(items) != TYPE_ARRAY:
		return raw
	for r in items:
		if typeof(r) != TYPE_DICTIONARY or r.get("type") != "cymbal":
			continue
		var old: Dictionary = r["params"] if typeof(r.get("params")) == TYPE_DICTIONARY else {}
		var kind: Variant = old.get("kind", "crash")
		var to: Array = Cymbal.from_kind(kind if typeof(kind) == TYPE_STRING else "crash")
		var params: Dictionary = (to[1] as Dictionary).duplicate()
		for k in ["size", "weight", "finish"]:
			if old.has(k):
				params[k] = old[k]
		params["holes"] = "o_zone" if old.get("holes", false) is bool and old.get("holes", false) else "none"
		for k in ["rivets", "inverted"]:
			params[k] = old.get(k, false) if old.get(k, false) is bool else false
		r["type"] = to[0]
		r["params"] = params
		r[_FROM_CYMBAL] = true
	return raw


static func save(path: String, doc: Dictionary) -> Error:
	if FilePaths.is_uri(path):
		# An Android picker URI: no temporary file beside it to rename.
		return FilePaths.write_text(path, serialize(doc))
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(serialize(doc))
	f.close()
	var abs_path := ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(abs_path)
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), abs_path)


static func load_path(path: String) -> Dictionary:
	var shown := FilePaths.display_name(path)
	if not FilePaths.is_uri(path) and not FileAccess.file_exists(path):
		return {"error": "Couldn't read %s." % shown}
	var text := FileAccess.get_file_as_string(path)
	if text == "" and FileAccess.get_open_error() != OK:
		return {"error": "Couldn't read %s." % shown}
	return parse(text)


static func _clean_placement(p: Variant) -> Dictionary:
	if typeof(p) != TYPE_DICTIONARY:
		return KitDoc.floor_placement(0, 0)
	if p.get("kind", "") == "mount":
		return KitDoc.mount_placement(str(p.get("parent", "")), str(p.get("socket", "")), clampf(_num(p.get("along"), 0.5), 0.0, 1.0), _num(p.get("spin"), 0.0))
	if RoomPieces.KINDS.has(p.get("kind", "")):
		return RoomPieces.clean_placement(p)
	return KitDoc.floor_placement(_num(p.get("x"), 0.0), _num(p.get("z"), 0.0), _num(p.get("rot_y"), 0.0))


static func _num(v: Variant, fallback: float) -> float:
	return float(v) if typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT else fallback


## Floor items and room pieces are accepted where their type fits
## (RoomPieces.fits); mounted items are accepted once their parent is, if the
## mount rules allow them there. Whatever never gets accepted is dropped.
static func _accepted_ids(base_doc: Dictionary, items: Array) -> Dictionary:
	var work: Dictionary = base_doc.duplicate(true)
	work["items"] = []
	var accepted := {}
	for it in items:
		var kind: String = it["placement"]["kind"]
		if (kind == "floor" or RoomPieces.KINDS.has(kind)) and RoomPieces.fits(it["type"], it["placement"]):
			work["items"].append(it)
			accepted[it["id"]] = true
	var progress := true
	while progress:
		progress = false
		for it in items:
			if accepted.has(it["id"]) or it["placement"]["kind"] != "mount" or not accepted.has(it["placement"]["parent"]):
				continue
			if MountRules.can_mount(work, it["type"], it["id"], it["placement"]["parent"], it["placement"]["socket"]) == "":
				work["items"].append(it)
				accepted[it["id"]] = true
				progress = true
	return accepted


static func _dig(d: Dictionary, path: String) -> Variant:
	var cur: Variant = d
	for k in path.split("."):
		if typeof(cur) != TYPE_DICTIONARY or not cur.has(k):
			return null
		cur = cur[k]
	return cur


static func _put(d: Dictionary, path: String, value: Variant) -> void:
	var keys := path.split(".")
	var cur: Dictionary = d
	for i in keys.size() - 1:
		cur = cur[keys[i]]
	cur[keys[-1]] = value
