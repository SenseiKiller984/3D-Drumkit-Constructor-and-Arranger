class_name MeasureTool
extends Node3D
## A measuring tape in the 3D view. While active, the first click sets point
## A and the second point B; a line joins them with the distance on a label.
## A third click starts again; Esc clears.

const COLOR := Color(1.0, 0.78, 0.2)
const LINE_RADIUS := 0.0035
const DOT_RADIUS := 0.012
const LABEL_LIFT := Vector3(0, 0.06, 0)

var active := false
var label: Label3D
var _points: Array[Vector3] = []
var _units := "in"
var _mat: StandardMaterial3D
var _line: MeshInstance3D
var _dots: Array[MeshInstance3D] = []


func _init() -> void:
	name = "MeasureTool"
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = COLOR
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.no_depth_test = true
	_mat.render_priority = 2
	_line = MeshInstance3D.new()
	_line.name = "Line"
	var cyl := CylinderMesh.new()
	cyl.top_radius = LINE_RADIUS
	cyl.bottom_radius = LINE_RADIUS
	cyl.radial_segments = 8
	cyl.rings = 1
	_line.mesh = cyl
	_line.material_override = _mat
	_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_line)
	for i in 2:
		var dot := MeshInstance3D.new()
		dot.name = "Point%s" % ["A", "B"][i]
		var sphere := SphereMesh.new()
		sphere.radius = DOT_RADIUS
		sphere.height = DOT_RADIUS * 2.0
		sphere.radial_segments = 12
		sphere.rings = 6
		dot.mesh = sphere
		dot.material_override = _mat
		dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(dot)
		_dots.append(dot)
	label = Label3D.new()
	label.name = "Distance"
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.fixed_size = true
	label.pixel_size = 0.0009
	label.font_size = 30
	label.outline_size = 10
	label.modulate = Color.WHITE
	label.outline_modulate = Color(0.08, 0.08, 0.1)
	label.render_priority = 3
	label.outline_render_priority = 2
	add_child(label)
	_refresh()


func set_active(on: bool) -> void:
	active = on
	if not on:
		clear()


func set_units(display: String) -> void:
	_units = display
	_refresh()


func click(p: Vector3) -> void:
	if _points.size() >= 2:
		_points.clear()
	_points.append(p)
	_refresh()


func clear() -> void:
	_points.clear()
	_refresh()


func point_count() -> int:
	return _points.size()


func distance() -> float:
	return _points[0].distance_to(_points[1]) if _points.size() == 2 else 0.0


func _refresh() -> void:
	for i in 2:
		_dots[i].visible = i < _points.size()
		if i < _points.size():
			_dots[i].position = _points[i]
	var full := _points.size() == 2
	_line.visible = full
	label.visible = full
	if not full:
		return
	var a := _points[0]
	var b := _points[1]
	var d := a.distance_to(b)
	(_line.mesh as CylinderMesh).height = maxf(d, 1e-4)
	var y := (b - a) / d if d > 1e-6 else Vector3.UP
	var x := y.cross(Vector3.BACK if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	_line.transform = Transform3D(Basis(x, y, x.cross(y)), (a + b) * 0.5)
	label.position = (a + b) * 0.5 + LABEL_LIFT
	label.text = Units.format_length(d, _units)
