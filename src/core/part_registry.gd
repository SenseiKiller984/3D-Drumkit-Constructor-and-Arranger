class_name PartRegistry
## Global list of part types, keyed by id.

const CATEGORY_ORDER := ["drums", "cymbals", "hardware", "percussion", "electronic", "sound", "stage", "room"]

static var _types: Dictionary = {}


static func register(t: PartType) -> void:
	if _types.has(t.id):
		push_error("Part type '%s' registered twice" % t.id)
		return
	_types[t.id] = t


static func get_type(type_id: String) -> PartType:
	return _types.get(type_id, null)


static func all() -> Array[PartType]:
	var out: Array[PartType] = []
	for t in _types.values():
		out.append(t)
	out.sort_custom(func(a: PartType, b: PartType) -> bool:
		var ca := CATEGORY_ORDER.find(a.category)
		var cb := CATEGORY_ORDER.find(b.category)
		if ca != cb:
			return ca < cb
		return a.name.naturalnocasecmp_to(b.name) < 0)
	return out


static func clear() -> void:
	_types.clear()
