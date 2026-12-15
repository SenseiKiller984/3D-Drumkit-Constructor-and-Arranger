class_name KitFile
## Reads and writes *.drumkit.json files, repairing what it can.

const EXTENSION := ".drumkit.json"
const MIGRATIONS := {}  # version -> Callable(doc) -> doc, upgrading to version + 1


## Decimal places a kit file keeps (a nanometre, a billionth of a degree).
## Godot reads about one long number in eight back one step off in its last
## digit; numbers rounded to this many places read back to the same rounding,
## so saving an opened kit again gives the same file.
const DECIMALS := 9


static func serialize(doc: Dictionary) -> String:
	return JSON.stringify(_rounded(doc), "\t", true, true)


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
	for path in KitStore.setting_paths():
		if path == "name":
			continue
		var v: Variant = _dig(raw, path)
		if v != null:
			var clean: Variant = KitStore.coerce_setting(path, v)
			if clean != null:
				_put(doc, path, clean)
	var items: Array = []
	var unknown: Array[String] = []
	var seen_ids := {}
	var raw_items: Variant = raw.get("items", [])
	for r in (raw_items if typeof(raw_items) == TYPE_ARRAY else []):
		if typeof(r) != TYPE_DICTIONARY:
			continue
		var type_id: String = str(r.get("type", ""))
		var t := PartRegistry.get_type(type_id)
		if t == null:
			unknown.append(type_id)
			continue
		var id: String = str(r.get("id", ""))
		if id == "" or seen_ids.has(id):
			id = KitDoc.new_id()
		seen_ids[id] = true
		var params: Dictionary = r["params"] if typeof(r.get("params")) == TYPE_DICTIONARY else {}
		items.append({
			"id": id,
			"type": type_id,
			"params": ParamDef.sanitize(t.params, params, doc["free_mode"]),
			"placement": _clean_placement(r.get("placement")),
			"locked": r.get("locked", false) if typeof(r.get("locked")) == TYPE_BOOL else false,
		})
	if unknown.size() > 0:
		var names := ", ".join(unknown.map(func(n): return "'%s'" % n))
		notes.append("Skipped %d unknown part%s: %s." % [unknown.size(), "" if unknown.size() == 1 else "s", names])
	var accepted := _accepted_ids(doc, items)
	var removed := items.size() - accepted.size()
	doc["items"] = items.filter(func(it): return accepted.has(it["id"]))
	if removed > 0:
		notes.append("Removed 1 piece whose mount was missing." if removed == 1 else "Removed %d pieces whose mount was missing." % removed)
	return {"doc": doc, "notes": notes}


static func save(path: String, doc: Dictionary) -> Error:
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
	if not FileAccess.file_exists(path):
		return {"error": "Couldn't read %s." % path.get_file()}
	var text := FileAccess.get_file_as_string(path)
	if text == "" and FileAccess.get_open_error() != OK:
		return {"error": "Couldn't read %s." % path.get_file()}
	return parse(text)


static func _clean_placement(p: Variant) -> Dictionary:
	if typeof(p) != TYPE_DICTIONARY:
		return KitDoc.floor_placement(0, 0)
	if p.get("kind", "") == "mount":
		return KitDoc.mount_placement(str(p.get("parent", "")), str(p.get("socket", "")), clampf(_num(p.get("along"), 0.5), 0.0, 1.0), _num(p.get("spin"), 0.0))
	return KitDoc.floor_placement(_num(p.get("x"), 0.0), _num(p.get("z"), 0.0), _num(p.get("rot_y"), 0.0))


static func _num(v: Variant, fallback: float) -> float:
	return float(v) if typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT else fallback


## Floor items are accepted; mounted items are accepted once their parent is,
## if the mount rules allow them there. Whatever never gets accepted is dropped.
static func _accepted_ids(base_doc: Dictionary, items: Array) -> Dictionary:
	var work: Dictionary = base_doc.duplicate(true)
	work["items"] = []
	var accepted := {}
	for it in items:
		if it["placement"]["kind"] == "floor":
			work["items"].append(it)
			accepted[it["id"]] = true
	var progress := true
	while progress:
		progress = false
		for it in items:
			if accepted.has(it["id"]) or not accepted.has(it["placement"]["parent"]):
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
