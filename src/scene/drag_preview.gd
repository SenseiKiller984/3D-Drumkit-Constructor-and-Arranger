class_name DragPreview
extends Node3D
## A see-through copy of what a drop would add, shown while a catalog part is
## dragged over the 3D view: pale where the spot is clear, red where the drop
## would be refused. Shows a DropPlan.compute result. Models are built at
## Normal detail (quick to build, and the shape the overlap check uses), cast
## no shadow, and are kept for reuse while the drag goes on.

const CLEAR_COLOR := Color(1, 1, 1, 0.4)
const BLOCKED_COLOR := Color(1.0, 0.15, 0.1, 0.45)

## True while the shown result would be refused.
var blocked := false
## Models built so far (a model is reused for the same type and params).
var build_count := 0
var _clear_mat := _ghost(CLEAR_COLOR, false)
var _blocked_mat := _ghost(BLOCKED_COLOR, true)
var _pool := {}  # type + params JSON -> Array of models
var _shown: Array[Node3D] = []


func _init() -> void:
	name = "DragPreview"
	visible = false


## `glow`: the blocked colour also glows, so thin tubes read red, not beige,
## against the floor and the lit kit.
static func _ghost(color: Color, glow: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = color
	m.roughness = 0.6
	if glow:
		m.emission_enabled = true
		m.emission = Color(color.r, color.g, color.b) * 0.6
	return m


## Shows result `r`'s new pieces where they would go; hides the preview when
## there is nothing to show.
func show_result(r: Dictionary) -> void:
	if r.is_empty() or r.get("error", "") != "" or (r["ids"] as PackedStringArray).is_empty():
		hide_preview()
		return
	blocked = r["reason"] != ""
	var mat := material()
	for n in _shown:
		n.visible = false
	_shown.clear()
	var xforms: Dictionary = KitWorld.compute(r["work"])["xforms"]
	var used := {}
	for id in r["ids"]:
		var it := KitDoc.find_item(r["work"], id)
		var key := str(it["type"]) + JSON.stringify(it["params"], "", true)
		var n := _take(key, used.get(key, 0), it)
		used[key] = used.get(key, 0) + 1
		if n == null:
			continue
		n.transform = xforms.get(id, Transform3D.IDENTITY)
		n.visible = true
		_paint(n, mat)
		_shown.append(n)
	visible = not _shown.is_empty()


func hide_preview() -> void:
	visible = false
	blocked = false


func piece_count() -> int:
	return _shown.size()


func piece(i: int) -> Node3D:
	return _shown[i]


func material() -> StandardMaterial3D:
	return _blocked_mat if blocked else _clear_mat


## Every geometry instance under the shown models.
func geometry() -> Array[GeometryInstance3D]:
	var out: Array[GeometryInstance3D] = []
	for n in _shown:
		_collect(n, out)
	return out


## The `index`-th pooled model for `key`, built when the pool has too few.
func _take(key: String, index: int, it: Dictionary) -> Node3D:
	var list: Array = _pool.get(key, [])
	if index < list.size():
		return list[index]
	var t := PartRegistry.get_type(it["type"])
	if t == null:
		return null
	var n := Detail.build_normal(t, it["params"])
	_no_shadows(n)
	add_child(n)
	list.append(n)
	_pool[key] = list
	build_count += 1
	return n


static func _no_shadows(n: Node) -> void:
	if n is GeometryInstance3D:
		(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in n.get_children():
		_no_shadows(c)


static func _paint(n: Node, mat: Material) -> void:
	if n is GeometryInstance3D:
		(n as GeometryInstance3D).material_override = mat
	for c in n.get_children():
		_paint(c, mat)


static func _collect(n: Node, out: Array[GeometryInstance3D]) -> void:
	if n is GeometryInstance3D:
		out.append(n)
	for c in n.get_children():
		_collect(c, out)
