class_name StatusBar
extends PanelContainer
## Bottom bar: footprint, piece count, warnings and the parts list button.

signal warnings_pressed
signal parts_list_pressed
## A row of the warnings list was chosen: select these pieces.
signal warning_chosen(ids: PackedStringArray)

var footprint: Label
var pieces: Label
var warnings: Button
var parts_list: Button
var file_label: Label
## Shows what the app is busy with (e.g. "Preparing high detail…").
var activity_label: Label
var warning_popup: PopupPanel
var warning_list: ItemList
var _warnings: Array = []
var _row: BoxContainer
var _seps: Array[Control] = []
var _short := false
var _count := 0


func _ready() -> void:
	name = "StatusBar"
	theme_type_variation = "StatusPanel"
	var row := BoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	add_child(row)
	_row = row
	footprint = _label(row, "Footprint —")
	footprint.tooltip_text = "Width × depth of the kit on the floor."
	_seps.append(VSeparator.new())
	row.add_child(_seps[-1])
	pieces = _label(row, "0 pieces")
	_seps.append(VSeparator.new())
	row.add_child(_seps[-1])
	warnings = _button(row, "No warnings")
	warnings.pressed.connect(func() -> void:
		open_warning_list()
		warnings_pressed.emit())
	warnings.disabled = true
	warnings.tooltip_text = "Reach, overlap, range and cable warnings. Warnings never stop you doing anything."
	warning_popup = PopupPanel.new()
	warning_popup.name = "WarningPopup"
	warning_list = ItemList.new()
	warning_list.custom_minimum_size = Vector2(460, 40)
	warning_list.auto_height = true
	warning_list.item_clicked.connect(func(index: int, _at: Vector2, _button: int) -> void: choose_warning(index))
	warning_popup.add_child(warning_list)
	add_child(warning_popup)
	parts_list = _button(row, "Parts list")
	parts_list.pressed.connect(func() -> void: parts_list_pressed.emit())
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	_seps.append(spacer)
	file_label = _label(row, "")
	file_label.theme_type_variation = "DimLabel"
	activity_label = _label(row, "")
	activity_label.visible = false


## Lays the bar out top to bottom (the touch layouts' Kit tab).
func set_stacked(on: bool) -> void:
	_row.vertical = on
	for c in _seps:
		c.visible = not on


## The warnings button reads "⚠ n", even "⚠ 0" (the touch layouts' top bar
## badge, which must fit a 360 dp wide phone).
func set_short(on: bool) -> void:
	_short = on
	show_warnings(_count)


## "" hides it.
func show_activity(text: String) -> void:
	activity_label.text = text
	activity_label.visible = text != ""


func show_doc(doc: Dictionary) -> void:
	var n: int = doc["items"].size()
	pieces.text = "1 piece" if n == 1 else "%d pieces" % n


func show_footprint(text: String) -> void:
	footprint.text = "Footprint " + (text if text != "" else "—")


## Shows the kit's warnings: the count on the button and the rows of its list.
func show_warning_list(list: Array) -> void:
	_warnings = list.duplicate()
	show_warnings(list.size())
	warning_list.clear()
	for w in list:
		warning_list.add_item("⚠  " + str(w["message"]))
	if list.is_empty():
		warning_popup.hide()


func open_warning_list() -> void:
	if _warnings.is_empty():
		return
	var rows := mini(_warnings.size(), 10)
	warning_list.max_text_lines = 1
	var w := 480.0
	var row_h := 26.0
	if TouchMode.on:
		# Fits a phone: at most the window less a margin, with finger-sized rows.
		w = minf(460.0, get_viewport_rect().size.x - 32.0)
		row_h = LayoutRules.TOUCH_TARGET
		warning_list.custom_minimum_size.x = w - 20.0
	warning_popup.size = Vector2i(int(w), int(12 + rows * row_h))
	var at := warnings.get_screen_position()
	var y := int(at.y) - warning_popup.size.y - 4
	if y < 0:
		# The touch layouts' badge is in the top bar: open below it.
		y = int(at.y + warnings.size.y) + 4
	var x := int(at.x)
	if TouchMode.on:
		x = clampi(x, 16, maxi(16, int(get_viewport_rect().size.x) - warning_popup.size.x - 16))
	warning_popup.position = Vector2i(x, y)
	warning_popup.popup()


## Selects the pieces a row of the list names.
func choose_warning(index: int) -> void:
	if index < 0 or index >= _warnings.size():
		return
	warning_popup.hide()
	warning_chosen.emit(PackedStringArray(_warnings[index]["ids"]))


func show_warnings(count: int) -> void:
	_count = count
	if _short:
		warnings.text = "⚠ %d" % count
	elif count == 0:
		warnings.text = "No warnings"
	else:
		warnings.text = "1 warning" if count == 1 else "%d warnings" % count
	warnings.disabled = count == 0
	warnings.theme_type_variation = "" if count == 0 else "WarnButton"


func show_file(path: String) -> void:
	file_label.text = FilePaths.display_name(path) if path != "" else "Not saved to a file"


func _label(row: BoxContainer, text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(l)
	return l


func _button(row: BoxContainer, text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.theme_type_variation = "FlatRow"
	b.focus_mode = Control.FOCUS_NONE
	row.add_child(b)
	return b
