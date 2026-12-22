class_name ToolsTab
extends VBoxContainer
## The touch layouts' Tools tab: Measure, Mirror kit, Parts list and
## Screenshot. Measure, Mirror and Screenshot are the desktop toolbar's own
## buttons, moved here.

signal parts_list_pressed

var parts_list: Button
var _scroll := ScrollContainer.new()
var _box := VBoxContainer.new()


func _init() -> void:
	name = "ToolsTab"
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(_scroll)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 10)
	_scroll.add_child(margin)
	_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_box.add_theme_constant_override("separation", 8)
	margin.add_child(_box)
	parts_list = Button.new()
	parts_list.text = "Parts list"
	parts_list.focus_mode = Control.FOCUS_NONE
	parts_list.pressed.connect(func() -> void: parts_list_pressed.emit())
	_fit(parts_list)
	_box.add_child(parts_list)


func scroll_container() -> ScrollContainer:
	return _scroll


## Moves the buttons in, in order. Parts list sits third, after the first two.
func adopt(buttons: Array[Button]) -> void:
	for b in buttons:
		if b.get_parent() == null:
			_box.add_child(b)
		elif b.get_parent() != _box:
			b.reparent(_box, false)
		_fit(b)
	_box.move_child(parts_list, mini(2, _box.get_child_count() - 1))


func _fit(b: Button) -> void:
	b.custom_minimum_size.y = LayoutRules.TOUCH_TARGET
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
