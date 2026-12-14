class_name KitView
extends Node3D
## The kit in 3D: one node per item, built from its part type. An item's
## meshes are rebuilt only when its type or params change; every change
## re-places all items from KitWorld. Each item node carries a StaticBody3D
## (collision layer 2) for picking.

const PICK_LAYER := 2
const KINDS := ["selected", "warning", "hover"]

var rebuild_count := 0
var _store: KitStore
var _nodes := {}  # id -> Node3D
var _hashes := {}  # id -> int
var _world := {"xforms": {}, "orphans": PackedStringArray()}
var _highlight := {"selected": PackedStringArray(), "warning": PackedStringArray(), "hover": PackedStringArray()}
var _overlay_cache := {}


func bind(store: KitStore) -> void:
	if _store != null and _store.changed.is_connected(_on_changed):
		_store.changed.disconnect(_on_changed)
	_store = store
	_store.changed.connect(_on_changed)
	sync()


func node_for(id: String) -> Node3D:
	return _nodes.get(id, null)


func latest_world() -> Dictionary:
	return _world


func item_id_from(collider: Object) -> String:
	if collider == null or not is_instance_valid(collider) or not collider.has_meta("item_id"):
		return ""
	return str(collider.get_meta("item_id"))


## Replaces the set of items shown with `kind` ("selected", "warning", "hover").
## An empty kind clears every highlight.
func set_highlight(ids: PackedStringArray, kind: String) -> void:
	if kind == "":
		for k in KINDS:
			_highlight[k] = PackedStringArray()
	elif _highlight.has(kind):
		_highlight[kind] = ids
	for id in _nodes:
		_apply_overlay(id)


func _on_changed(_reason: String) -> void:
	sync()


func sync() -> void:
	var doc := _store.doc
	_world = KitWorld.compute(doc)
	var xforms: Dictionary = _world["xforms"]
	var seen := {}
	for it in doc["items"]:
		var id: String = it["id"]
		seen[id] = true
		var h := (str(it["type"]) + JSON.stringify(it["params"], "", true)).hash()
		if not _nodes.has(id) or _hashes.get(id) != h:
			_rebuild(id, it)
			_hashes[id] = h
		var n: Node3D = _nodes[id]
		if xforms.has(id):
			n.transform = xforms[id]
			n.visible = true
		else:
			n.visible = false
	for id in _nodes.keys():
		if not seen.has(id):
			_dispose(_nodes[id])
			_nodes.erase(id)
			_hashes.erase(id)


func _rebuild(id: String, it: Dictionary) -> void:
	if _nodes.has(id):
		_dispose(_nodes[id])
	var holder := Node3D.new()
	holder.name = "Item_" + id
	var t := PartRegistry.get_type(it["type"])
	if t != null:
		var mesh_root := t.build(it["params"])
		mesh_root.name = "Mesh"
		holder.add_child(mesh_root)
		holder.add_child(_pick_body(id, mesh_root))
	add_child(holder)
	_nodes[id] = holder
	rebuild_count += 1
	_apply_overlay(id)


## Detach a node now (so lookups never see it) and free it safely.
func _dispose(n: Node) -> void:
	if n.get_parent() == self:
		remove_child(n)
	n.free()


func _pick_body(id: String, mesh_root: Node3D) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "Pick"
	body.collision_layer = 1 << (PICK_LAYER - 1)
	body.collision_mask = 0
	body.set_meta("item_id", id)
	_add_shapes(body, mesh_root, mesh_root.transform)
	return body


func _add_shapes(body: StaticBody3D, n: Node, xf: Transform3D) -> void:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		var mesh: Mesh = (n as MeshInstance3D).mesh
		var shape := CollisionShape3D.new()
		shape.shape = mesh.create_trimesh_shape()
		shape.transform = xf
		body.add_child(shape)
	for c in n.get_children():
		if c is Node3D:
			_add_shapes(body, c, xf * (c as Node3D).transform)


func _apply_overlay(id: String) -> void:
	var n: Node3D = _nodes.get(id, null)
	if n == null:
		return
	var key := ""
	for k in KINDS:
		if (_highlight[k] as PackedStringArray).has(id):
			key += k + ";"
	var mat: Material = _overlay(key)
	_set_overlay(n, mat)


func _set_overlay(n: Node, mat: Material) -> void:
	if n is MeshInstance3D:
		(n as MeshInstance3D).material_overlay = mat
	for c in n.get_children():
		_set_overlay(c, mat)


## A chained overlay for a combination of highlight kinds, cached by key.
func _overlay(key: String) -> Material:
	if key == "":
		return null
	if _overlay_cache.has(key):
		return _overlay_cache[key]
	var chain: Array[Material] = []
	if key.contains("warning;"):
		chain.append(Highlights.tint(Color(1.0, 0.12, 0.08, 0.38)))
	if key.contains("hover;"):
		chain.append(Highlights.tint(Color(1.0, 0.85, 0.55, 0.16)))
	if key.contains("selected;"):
		chain.append(Highlights.outline(Color(1.0, 0.62, 0.16), 0.004))
	for i in range(chain.size() - 1):
		chain[i].next_pass = chain[i + 1]
	_overlay_cache[key] = chain[0]
	return chain[0]
