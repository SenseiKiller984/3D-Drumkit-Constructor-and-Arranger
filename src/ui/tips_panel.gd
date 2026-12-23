class_name TipsPanel
extends VBoxContainer
## The Tips page: the effort number, the arrangement tips with Show and Fix,
## and how often each piece is played. A view only: it shows what show_tips
## was last given and measures nothing itself; Show and Fix are asked of the
## owner. Tip rows are rebuilt each time; the importance list is rebuilt only
## when its pieces or their order change, so a choice can refresh the page
## from inside its own signal.

signal show_requested(index: int)
signal fix_requested(index: int)

const CAPTION := "Lower is easier; 0 means every piece is in its zone."
const PIECES_TITLE := "How often you play each piece"

var store: KitStore
var _scroll := ScrollContainer.new()
var _body := VBoxContainer.new()
var _effort: Label
var _caption: Label
var _tips: VBoxContainer
var _pieces_head: VBoxContainer
var _pieces: VBoxContainer
var _rows: Array[Dictionary] = []
var _choices := {}  # id -> OptionButton
## The ids and labels the importance list was built from.
var _listed := []


func _init() -> void:
	name = "Tips"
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


## "Effort: 62", then "→ …" while the fixes are pending (`after` < 0), or what
## all the fixes would bring it down to.
static func effort_line(effort: float, after: float) -> String:
	var line := "Effort: %d" % roundi(effort)
	if after < 0.0:
		return line + " → …"
	if after < effort:
		return line + " → %d after all fixes" % roundi(after)
	return line


func build(p_store: KitStore) -> void:
	store = p_store
	_clear(_body)
	_rows.clear()
	_choices.clear()
	_listed = []
	_effort = _text(_body, "", "TitleLabel")
	_caption = _text(_body, CAPTION, "DimLabel")
	_effort.visible = false
	_caption.visible = false
	_tips = VBoxContainer.new()
	_tips.add_theme_constant_override("separation", 12)
	_body.add_child(_tips)
	_pieces_head = VBoxContainer.new()
	_pieces_head.visible = false
	_body.add_child(_pieces_head)
	_pieces_head.add_child(HSeparator.new())
	_text(_pieces_head, PIECES_TITLE, "SectionLabel").uppercase = true
	_pieces = VBoxContainer.new()
	_body.add_child(_pieces)


## Shows {"has_body", "effort", "after" (-1 while pending), "tips", "pieces"
## ({"id", "label", "importance"} in display order)}.
func show_tips(r: Dictionary) -> void:
	if store == null:
		return
	var has_body: bool = r["has_body"]
	_effort.visible = has_body
	_caption.visible = has_body
	_effort.text = effort_line(r["effort"], r["after"]) if has_body else ""
	_fill_tips(has_body, r["tips"])
	_fill_pieces(r["pieces"])


func scroll_container() -> ScrollContainer:
	return _scroll


## The effort line, "" when there is none.
func effort_text() -> String:
	return _effort.text if _effort != null else ""


## {"label", "show", "fix"} of tip `i`; "show" is null for a tip about no piece.
func tip_row(i: int) -> Dictionary:
	return _rows[i]


## The importance list's choice for piece `id`, null if it isn't listed.
func importance_choice(id: String) -> OptionButton:
	return _choices.get(id)


func _fill_tips(has_body: bool, tips: Array) -> void:
	_clear(_tips)
	_rows.clear()
	if not has_body:
		_text(_tips, Arrangement.NO_THRONE)
		return
	if tips.is_empty():
		_text(_tips, Arrangement.NO_TIPS)
	for i in tips.size():
		var tip: Dictionary = tips[i]
		var locked: bool = tip.get("locked", false)
		var box := VBoxContainer.new()
		_tips.add_child(box)
		var label := _text(box, tip["text"])
		if locked:
			_text(box, Arrangement.LOCKED, "DimLabel")
		var buttons := HBoxContainer.new()
		box.add_child(buttons)
		var show_btn: Button = null
		if not tip["ids"].is_empty():
			show_btn = _button(buttons, "Show")
			show_btn.pressed.connect(func() -> void: show_requested.emit(i))
		var fix_btn := _button(buttons, "Fix")
		fix_btn.visible = not locked and not tip["fix"].is_empty()
		fix_btn.pressed.connect(func() -> void: fix_requested.emit(i))
		_rows.append({"label": label, "show": show_btn, "fix": fix_btn})


func _fill_pieces(pieces: Array) -> void:
	_pieces_head.visible = not pieces.is_empty()
	var listed := pieces.map(func(p: Dictionary) -> Array: return [p["id"], p["label"]])
	if listed != _listed:
		_listed = listed
		_clear(_pieces)
		_choices.clear()
		for p in pieces:
			_add_piece(p["id"], p["label"])
	for p in pieces:
		(_choices[p["id"]] as OptionButton).select(Importance.VALUES.find(p["importance"]))


func _add_piece(id: String, label: String) -> void:
	var row := HBoxContainer.new()
	_pieces.add_child(row)
	var l := _text(row, label)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.custom_minimum_size.x = 60
	var choice := PropertiesPanel.importance_option()
	choice.tooltip_text = label
	choice.item_selected.connect(func(i: int) -> void:
		store.set_importance(PackedStringArray([id]), Importance.VALUES[i]))
	row.add_child(choice)
	_choices[id] = choice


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
