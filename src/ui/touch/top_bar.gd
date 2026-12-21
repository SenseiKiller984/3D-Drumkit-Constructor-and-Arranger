class_name TopBar
extends PanelContainer
## The touch layouts' top bar: ☰ (the file menu), ↶ ↷, View, ⚙ (Settings) and
## the warning badge. It holds the desktop toolbar's own controls, moved here,
## so their signals and the toolbar's refresh keep working.

const SEPARATION := 4

var _row := HBoxContainer.new()


func _init() -> void:
	name = "TopBar"
	theme_type_variation = "ToolbarPanel"
	_row.add_theme_constant_override("separation", SEPARATION)
	add_child(_row)


func adopt(menu: MenuButton, undo: Button, redo: Button, view: MenuButton, settings: MenuButton, warnings: Button) -> void:
	for c: Control in [menu, undo, redo, view, settings]:
		_take(c)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row.add_child(gap)
	_take(warnings)


func _take(c: Control) -> void:
	if c.get_parent() == null:
		_row.add_child(c)
	elif c.get_parent() != _row:
		c.reparent(_row, false)
	c.custom_minimum_size = Vector2(LayoutRules.TOUCH_TARGET, LayoutRules.TOUCH_TARGET)
	c.size_flags_horizontal = Control.SIZE_FILL
	c.size_flags_vertical = Control.SIZE_FILL
