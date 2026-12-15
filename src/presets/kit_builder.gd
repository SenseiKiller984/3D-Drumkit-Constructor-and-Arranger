class_name KitBuilder
extends RefCounted
## Small helper for writing kits in code (starter kits, tests). Positions are in
## centimetres; every item gets its type's defaults merged with the given params.

var _items: Array = []


func on_floor(type: String, x_cm: float, z_cm: float, rot_y: float = 0.0, params: Dictionary = {}) -> String:
	return _add(type, KitDoc.floor_placement(x_cm / 100.0, z_cm / 100.0, rot_y), params)


func on(parent_id: String, socket: String, type: String, params: Dictionary = {}, along: float = 0.5, spin: float = 0.0) -> String:
	return _add(type, KitDoc.mount_placement(parent_id, socket, along, spin), params)


func doc(p_name: String) -> Dictionary:
	var d := KitDoc.new_doc(p_name)
	d["items"] = _items.duplicate(true)
	return d


func _add(type: String, placement: Dictionary, params: Dictionary) -> String:
	var t := PartRegistry.get_type(type)
	if t == null:
		push_error("KitBuilder: unknown part type '%s'" % type)
		return ""
	var p := t.defaults()
	for key in params:
		var def := t.param(key)
		if def == null:
			push_error("KitBuilder: %s has no parameter '%s'" % [type, key])
			continue
		var v: Variant = def.coerce(params[key])
		if not def.in_range(v):
			push_error("KitBuilder: %s.%s = %s is out of range" % [type, key, params[key]])
		p[key] = v
	var id := KitDoc.new_id()
	while not KitDoc.find_item({"items": _items}, id).is_empty():
		id = KitDoc.new_id()
	_items.append({"id": id, "type": type, "params": p, "placement": placement, "locked": false})
	return id
