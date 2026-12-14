class_name MountRules
## Decides whether a part may be mounted on a given socket.


## Returns "" when allowed, else a reason to show the user.
## `child_id` is "" for a part that doesn't exist yet.
static func can_mount(doc: Dictionary, child_type_id: String, child_id: String, parent_id: String, socket_id: String) -> String:
	var parent := KitDoc.find_item(doc, parent_id)
	if parent.is_empty():
		return "That piece no longer exists."
	var ptype := PartRegistry.get_type(parent["type"])
	var socket: Socket = ptype.socket(parent["params"], socket_id) if ptype != null else null
	if socket == null:
		return "%s has no '%s' mount." % [ptype.name if ptype != null else "That piece", socket_id]
	var ctype := PartRegistry.get_type(child_type_id)
	if ctype == null or not ctype.mounts_on.has(socket.kind):
		var cname := ctype.name.to_lower() if ctype != null else "piece"
		return "A %s can't go on a %s." % [cname, socket.label.to_lower()]
	if child_id != "" and (parent_id == child_id or KitDoc.descendants_of(doc, child_id).has(parent_id)):
		return "A piece can't be mounted on itself or on something mounted on it."
	if socket.capacity >= 0:
		var used := 0
		for it in doc["items"]:
			var p: Dictionary = it["placement"]
			if it["id"] != child_id and p["kind"] == "mount" and p["parent"] == parent_id and p["socket"] == socket_id:
				used += 1
		if used >= socket.capacity:
			return "That mount is already in use."
	return ""
