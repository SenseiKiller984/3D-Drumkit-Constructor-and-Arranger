class_name TabStrip
extends PanelContainer
## A row (or, sideways, a column) of finger-sized tab buttons.
##
## Pressing a tab emits tab_pressed. Pressing the open tab again unpresses it,
## so the owner can close what that tab opened. set_current changes which tab
## shows as pressed without emitting anything.

signal tab_pressed(id: String)

var current := ""

var _box := BoxContainer.new()
var _group := ButtonGroup.new()
var _buttons := {}

func _init() -> void:
	_group.allow_unpress = true
	_box.add_theme_constant_override("separation", 2)
	add_child(_box)

## Replaces the tabs. Each tab is {"id": String, "label": String}; an id named
## again takes no second button.
func set_tabs(tabs: Array) -> void:
	for b: Button in _buttons.values():
		_box.remove_child(b)
		b.queue_free()
	_buttons.clear()
	for t: Dictionary in tabs:
		var id: String = t["id"]
		if _buttons.has(id):
			continue
		var b := Button.new()
		b.text = t["label"]
		b.name = "Tab_" + id
		b.toggle_mode = true
		b.button_group = _group
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(LayoutRules.TOUCH_TARGET, LayoutRules.TOUCH_TARGET)
		b.pressed.connect(_on_pressed.bind(id))
		_buttons[id] = b
		_box.add_child(b)
	_size_buttons()
	set_current(current if _buttons.has(current) else "")

## Lays the tabs out top to bottom (a rail) instead of left to right.
func set_vertical(on: bool) -> void:
	_box.vertical = on
	_size_buttons()

## Shows id as the pressed tab ("" for none), without emitting tab_pressed.
func set_current(id: String) -> void:
	current = id
	for key: String in _buttons:
		(_buttons[key] as Button).set_pressed_no_signal(key == id)

func button_for(id: String) -> Button:
	return _buttons.get(id)

func _size_buttons() -> void:
	for b: Button in _buttons.values():
		# A rail is as wide as its longest label; a bar's tabs share its width
		# and cut their labels short rather than widen it.
		b.clip_text = not _box.vertical
		b.theme_type_variation = "" if _box.vertical else "TabButton"
		if _box.vertical:
			b.size_flags_horizontal = Control.SIZE_FILL
			b.size_flags_vertical = Control.SIZE_FILL
		else:
			# Equal minimum widths and the same expand ratio share the width equally.
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.size_flags_vertical = Control.SIZE_FILL

func _on_pressed(id: String) -> void:
	var b: Button = _buttons[id]
	current = id if b.button_pressed else ""
	tab_pressed.emit(id)
