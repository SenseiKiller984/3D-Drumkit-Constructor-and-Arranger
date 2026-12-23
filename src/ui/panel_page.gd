class_name PanelPage
extends VBoxContainer
## What the right panel's pages (Room, Tips) share: a scrolling, padded body
## and the headings, wrapped text and buttons put in it.

var _scroll := ScrollContainer.new()
var _body := VBoxContainer.new()


func _init() -> void:
	custom_minimum_size.x = PropertiesPanel.WIDTH
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(_scroll)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 10)
	_scroll.add_child(margin)
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 8)
	margin.add_child(_body)


func scroll_container() -> ScrollContainer:
	return _scroll


## A separator and an uppercase heading, at the end of `to` (the body if null).
func _section(text: String, to: Control = null) -> void:
	var into: Control = _body if to == null else to
	into.add_child(HSeparator.new())
	_text(into, text, "SectionLabel").uppercase = true


func _text(to: Control, text: String, variation: String = "") -> Label:
	var l := Label.new()
	l.text = text
	l.theme_type_variation = variation
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	to.add_child(l)
	return l


func _button(to: Control, text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if TouchMode.on:
		b.custom_minimum_size.y = LayoutRules.TOUCH_TARGET
	to.add_child(b)
	return b


static func _clear(c: Control) -> void:
	for child in c.get_children():
		c.remove_child(child)
		child.queue_free()
