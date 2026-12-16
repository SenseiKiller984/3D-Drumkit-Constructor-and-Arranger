class_name DimensionLines
extends Node3D
## Architect-style dimension lines around the kit's footprint for the top
## view: the width along the audience side and the depth along the right
## side, each with end ticks and a label.

const COLOR := Color(0.86, 0.88, 0.92)
const OFFSET := 0.22
const TICK := 0.06
const Y := 0.012
const SIDES := 6
## Room a view needs around the footprint to show the lines and labels.
const MARGIN := 0.42

var _mat: StandardMaterial3D
var _labels: Array[Label3D] = []


func _init() -> void:
	name = "DimensionLines"
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = COLOR
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED


## Draws the lines for a footprint (XZ rect, metres); an empty rect clears them.
func show_rect(r: Rect2, display: String) -> void:
	for c in get_children():
		remove_child(c)
		c.free()
	_labels.clear()
	if r.size.x <= 0.0 or r.size.y <= 0.0:
		return
	var front := r.position.y - OFFSET
	var right := r.end.x + OFFSET
	_dimension(Vector3(r.position.x, Y, front), Vector3(r.end.x, Y, front), Vector3(0, 0, 1), r.size.x, display)
	_dimension(Vector3(right, Y, r.position.y), Vector3(right, Y, r.end.y), Vector3(-1, 0, 0), r.size.y, display)


## Label texts, width first.
func labels() -> PackedStringArray:
	var out := PackedStringArray()
	for l in _labels:
		out.append(l.text)
	return out


func _dimension(a: Vector3, b: Vector3, toward_kit: Vector3, length: float, display: String) -> void:
	add_child(_rod(a, b, 0.004))
	for p in [a, b]:
		add_child(_rod(p - toward_kit * TICK, p + toward_kit * TICK, 0.004))
		# Extension line back to the footprint edge.
		add_child(_rod(p + toward_kit * TICK, p + toward_kit * OFFSET, 0.002))
	var l := Label3D.new()
	l.text = Units.format_length(length, display)
	l.position = (a + b) * 0.5 - toward_kit * 0.09 + Vector3(0, 0.02, 0)
	l.rotation = Vector3(-PI / 2, 0, 0)
	if toward_kit.x != 0.0:
		l.rotation = Vector3(-PI / 2, PI / 2, 0)
	l.pixel_size = 0.0016
	l.font_size = 48
	l.outline_size = 12
	l.modulate = COLOR
	l.outline_modulate = Color(0.08, 0.08, 0.1)
	l.no_depth_test = true
	l.double_sided = true
	add_child(l)
	_labels.append(l)


## One rod of the lines, six-sided at every detail level: they are an
## overlay, not part of a model.
func _rod(a: Vector3, b: Vector3, radius: float) -> MeshInstance3D:
	var mi := MeshKit.tube(a, b, radius, _mat, SIDES)
	(mi.mesh as CylinderMesh).radial_segments = SIDES
	return mi
