class_name PlanAdd
## Works out what to create when the user adds a part from the catalog.


## Returns {"specs": [new item spec, ...]} or {"error": reason}.
static func plan(doc: Dictionary, type_id: String, selected_id: String, at: Vector2, clamp_type: String = "multi_clamp") -> Dictionary:
	var t := PartRegistry.get_type(type_id)
	if t == null:
		return {"error": "Unknown part."}
	if t.is_floor():
		return {"specs": [_floor_spec("r0", type_id, at)]}
	var sel := KitDoc.find_item(doc, selected_id) if selected_id != "" else {}
	if not sel.is_empty():
		var stype := PartRegistry.get_type(sel["type"])
		if stype != null:
			for s in stype.sockets(sel["params"]):
				if t.mounts_on.has(s.kind) and MountRules.can_mount(doc, type_id, "", selected_id, s.id) == "":
					return {"specs": [{"ref": "r0", "type": type_id, "params": {}, "placement": KitDoc.mount_placement(selected_id, s.id, 0.5, 0.0)}]}
			if t.mounts_on.has(Socket.CLAMP_OUT) and PartRegistry.get_type(clamp_type) != null:
				for s in stype.sockets(sel["params"]):
					if s.is_tube():
						return {"specs": [
							{"ref": "r0", "type": clamp_type, "params": {}, "placement": KitDoc.mount_placement(selected_id, s.id, 0.6, 0.0)},
							{"ref": "r1", "type": type_id, "params": {}, "placement": _mount_ref("r0", "out")},
						]}
	if t.default_holder != "":
		var holder := PartRegistry.get_type(t.default_holder)
		if holder != null:
			for s in holder.sockets(holder.defaults()):
				if t.mounts_on.has(s.kind):
					return {"specs": [_floor_spec("r0", t.default_holder, at), {"ref": "r1", "type": type_id, "params": {}, "placement": _mount_ref("r0", s.id)}]}
	return {"error": "Select a stand or mount for the %s first." % t.name.to_lower()}


static func _floor_spec(ref: String, type_id: String, at: Vector2) -> Dictionary:
	return {"ref": ref, "type": type_id, "params": {}, "placement": KitDoc.floor_placement(at.x, at.y)}


static func _mount_ref(parent_ref: String, socket: String) -> Dictionary:
	return {"kind": "mount", "parent_ref": parent_ref, "socket": socket, "along": 0.5, "spin": 0.0}
