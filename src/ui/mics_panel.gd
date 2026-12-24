class_name MicsPanel
extends PanelPage
## The Mics page: what to mic, the "Mic up the kit" button, what it did, and
## the input list (which mic picks up what, how it's held and its cable). A
## view only: it shows what show_inputs and show_result were last given.
## The rows are rebuilt each time; a row is one button, to open its piece.

signal mic_up_requested(choice: String, vocal: bool)
signal row_pressed(id: String)

const CHOICES := [[MicUp.EVERY, "Every drum"], [MicUp.BASICS, "Basics: kick, snare and two overheads"]]
## [a row's key, header, share of the width]
const COLUMNS := [
	["input", "In", 0.55],
	["picks_up", "Picks up", 1.15],
	["mic", "Mic", 1.3],
	["held_by", "Held by", 1.1],
	["cable", "Cable", 0.95],
]
## The table's text is small: five columns share a phone's width.
const CELL_FONT_SIZE := 11
const COLUMN_GAP := 4

var _choice := OptionButton.new()
var _vocal := CheckBox.new()
var _result: Label
var _summary: Label
var _head: MarginContainer
var _list := VBoxContainer.new()
var _buttons: Array[Button] = []


func _init() -> void:
	super()
	name = "Mics"
	for c in CHOICES:
		_choice.add_item(c[1])
	_choice.focus_mode = Control.FOCUS_NONE
	# The long choice is cut short rather than widening the page.
	_choice.fit_to_longest_item = false
	_choice.clip_text = true
	_body.add_child(_choice)
	_vocal.text = "Vocal mic for the drummer"
	_vocal.focus_mode = Control.FOCUS_NONE
	_body.add_child(_vocal)
	_button(_body, "Mic up the kit").pressed.connect(func() -> void:
		mic_up_requested.emit(CHOICES[_choice.selected][0], _vocal.button_pressed))
	_result = _text(_body, "")
	_result.visible = false
	_body.add_child(HSeparator.new())
	_summary = _text(_body, "", "DimLabel")
	_head = _cells(COLUMNS.map(func(c: Array) -> String: return c[1]), "DimLabel")
	_head.visible = false
	_body.add_child(_head)
	_body.add_child(_list)


## Shows InputList.rows' rows under InputList.summary's line.
func show_inputs(rows: Array, summary: String) -> void:
	_summary.text = summary
	_head.visible = not rows.is_empty()
	_clear(_list)
	_buttons.clear()
	for r: Dictionary in rows:
		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		_list.add_child(row)
		var button := _button(row, "")
		var id: String = r["id"]
		button.pressed.connect(func() -> void: row_pressed.emit(id))
		_buttons.append(button)
		# Drawn over the button, and sizing the row as its text wraps.
		row.add_child(_cells(COLUMNS.map(func(c: Array) -> String: return r[c[0]]), ""))


## What Mic up did; "" hides the line.
func show_result(text: String) -> void:
	_result.text = text
	_result.visible = text != ""


## The button of row `i`.
func row_button(i: int) -> Button:
	return _buttons[i]


## One line of the table, `texts` in their columns. It lets every press by.
func _cells(texts: Array, variation: String) -> MarginContainer:
	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 4)
	var line := HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_constant_override("separation", COLUMN_GAP)
	margin.add_child(line)
	for i in COLUMNS.size():
		var l := _text(line, texts[i], variation)
		l.add_theme_font_size_override("font_size", CELL_FONT_SIZE)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.size_flags_stretch_ratio = COLUMNS[i][2]
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return margin
