class_name StatusBar
extends PanelContainer
## Bottom bar: footprint, piece count, warnings and the parts list button.

signal warnings_pressed
signal parts_list_pressed

var footprint: Label
var pieces: Label
var warnings: Button
var parts_list: Button
var file_label: Label


func _ready() -> void:
	name = "StatusBar"
	theme_type_variation = "StatusPanel"
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	add_child(row)
	footprint = _label(row, "Footprint —")
	footprint.tooltip_text = "Width × depth of the kit on the floor."
	row.add_child(VSeparator.new())
	pieces = _label(row, "0 pieces")
	row.add_child(VSeparator.new())
	warnings = _button(row, "No warnings")
	warnings.pressed.connect(func() -> void: warnings_pressed.emit())
	warnings.disabled = true
	parts_list = _button(row, "Parts list")
	parts_list.pressed.connect(func() -> void: parts_list_pressed.emit())
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	file_label = _label(row, "")
	file_label.theme_type_variation = "DimLabel"


func show_doc(doc: Dictionary) -> void:
	var n: int = doc["items"].size()
	pieces.text = "1 piece" if n == 1 else "%d pieces" % n


func show_footprint(text: String) -> void:
	footprint.text = "Footprint " + (text if text != "" else "—")


func show_warnings(count: int) -> void:
	warnings.text = "No warnings" if count == 0 else ("1 warning" if count == 1 else "%d warnings" % count)
	warnings.disabled = count == 0
	warnings.theme_type_variation = "" if count == 0 else "WarnButton"


func show_file(path: String) -> void:
	file_label.text = path.get_file() if path != "" else "Not saved to a file"


func _label(row: HBoxContainer, text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(l)
	return l


func _button(row: HBoxContainer, text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.theme_type_variation = "FlatRow"
	b.focus_mode = Control.FOCUS_NONE
	row.add_child(b)
	return b
