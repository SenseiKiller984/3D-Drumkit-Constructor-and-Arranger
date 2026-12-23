class_name TipsPanel
extends PanelPage
## The Tips page: the effort number, the arrangement tips with Show and Fix,
## and how often each piece is played. A view only: it shows what show_tips
## was last given and measures nothing itself; Show and Fix are asked of the
## owner. Tip rows are rebuilt each time. The importance list keeps a row for
## each piece: a reorder moves the rows and a new name or importance changes
## them in place; only a piece added or gone makes or frees a row, freed
## later, so a choice can refresh the page from inside its own signal.

signal show_requested(index: int)
signal fix_requested(index: int)

const CAPTION := "Lower is easier; 0 means every piece is in its zone."
const PIECES_TITLE := "How often you play each piece"

var store: KitStore
var _effort: Label
var _caption: Label
var _tips: VBoxContainer
var _pieces_head: VBoxContainer
var _pieces: VBoxContainer
var _rows: Array[Dictionary] = []
## The importance list's rows by piece id: {"row", "label", "choice"}.
var _piece_rows := {}


func _init() -> void:
	super()
	name = "Tips"


## "Effort: 62", then "→ …" while the fixes are pending (`after` < 0), or what
## all the fixes would bring it down to when that reads lower.
static func effort_line(effort: float, after: float) -> String:
	var line := "Effort: %d" % roundi(effort)
	if after < 0.0:
		return line + " → …"
	if roundi(after) < roundi(effort):
		return line + " → %d after all fixes" % roundi(after)
	return line


func build(p_store: KitStore) -> void:
	store = p_store
	_clear(_body)
	_rows.clear()
	_piece_rows.clear()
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
	_section(PIECES_TITLE, _pieces_head)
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


## The effort line, "" when there is none.
func effort_text() -> String:
	return _effort.text if _effort != null else ""


## {"label", "show", "fix"} of tip `i`; "show" is null for a tip about no piece.
func tip_row(i: int) -> Dictionary:
	return _rows[i]


## The importance list's choice for piece `id`, null if it isn't listed.
func importance_choice(id: String) -> OptionButton:
	return _piece_rows[id]["choice"] if _piece_rows.has(id) else null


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
	var wanted := {}
	for p in pieces:
		wanted[p["id"]] = true
	for id in _piece_rows.keys():
		if not wanted.has(id):
			var gone: Control = _piece_rows[id]["row"]
			_pieces.remove_child(gone)
			gone.queue_free()
			_piece_rows.erase(id)
	for i in pieces.size():
		var p: Dictionary = pieces[i]
		if not _piece_rows.has(p["id"]):
			_piece_rows[p["id"]] = _add_piece(p["id"])
		var r: Dictionary = _piece_rows[p["id"]]
		var label: Label = r["label"]
		var choice: OptionButton = r["choice"]
		if label.text != p["label"]:
			label.text = p["label"]
			choice.tooltip_text = p["label"]
		if (r["row"] as Control).get_index() != i:
			_pieces.move_child(r["row"], i)
		var at := Importance.VALUES.find(p["importance"])
		if choice.selected != at:
			choice.select(at)


## A new row for piece `id`, at the end of the list, its label still to set.
func _add_piece(id: String) -> Dictionary:
	var row := HBoxContainer.new()
	_pieces.add_child(row)
	var l := _text(row, "")
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.custom_minimum_size.x = 60
	var choice := PropertiesPanel.importance_option()
	choice.item_selected.connect(func(i: int) -> void:
		store.set_importance(PackedStringArray([id]), Importance.VALUES[i]))
	row.add_child(choice)
	return {"row": row, "label": l, "choice": choice}
