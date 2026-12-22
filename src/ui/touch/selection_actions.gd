class_name SelectionActions
extends PanelContainer
## The touch layouts' buttons over the 3D view for the selection: turn left
## and right 15°, duplicate and delete (Q, E, Ctrl+D and Delete on desktop).

signal turn(degrees: float)
signal duplicate_pressed
signal delete_pressed

## px between the buttons and the point they float above.
const GAP_ABOVE := 24.0
## px above the view's bottom edge when there is no point to float above.
const GAP_BOTTOM := 16.0
## px kept between the buttons and the panel.
const GAP_PANEL := 8.0

var _row := HBoxContainer.new()


func _init() -> void:
	name = "SelectionActions"
	mouse_filter = Control.MOUSE_FILTER_STOP
	_row.add_theme_constant_override("separation", 6)
	add_child(_row)
	# ⟲ ⟳ ⧉ 🗑, drawn (see TouchIcons).
	_button("turn_left", "Turn left 15°", func() -> void: turn.emit(Interaction.KEY_TURN))
	_button("turn_right", "Turn right 15°", func() -> void: turn.emit(-Interaction.KEY_TURN))
	_button("duplicate", "Duplicate", func() -> void: duplicate_pressed.emit())
	_button("delete", "Delete", func() -> void: delete_pressed.emit())


## Where the buttons' top-left corner goes, for a box of `box` px:
## centred above `anchor` (a view point, or null), else at the bottom centre
## of `view`; always inside `view`; and clear of `avoid` (the panel).
static func place(anchor: Variant, box: Vector2, view: Rect2, avoid: Rect2) -> Vector2:
	var p: Vector2
	if anchor is Vector2 and view.has_point(anchor):
		p = Vector2(anchor.x - box.x * 0.5, anchor.y - GAP_ABOVE - box.y)
	else:
		p = Vector2(view.position.x + (view.size.x - box.x) * 0.5, view.end.y - GAP_BOTTOM - box.y)
	p = _inside(p, box, view)
	if avoid.has_area() and Rect2(p, box).intersects(avoid):
		p.y = avoid.position.y - GAP_PANEL - box.y
		p = _inside(p, box, view)
	return p


static func _inside(p: Vector2, box: Vector2, view: Rect2) -> Vector2:
	return Vector2(
		clampf(p.x, view.position.x, maxf(view.position.x, view.end.x - box.x)),
		clampf(p.y, view.position.y, maxf(view.position.y, view.end.y - box.y)))


func _button(icon_name: String, tip: String, on_press: Callable) -> void:
	var b := Button.new()
	TouchIcons.apply(b, icon_name)
	b.tooltip_text = tip
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(LayoutRules.TOUCH_TARGET, LayoutRules.TOUCH_TARGET)
	b.pressed.connect(on_press)
	_row.add_child(b)
