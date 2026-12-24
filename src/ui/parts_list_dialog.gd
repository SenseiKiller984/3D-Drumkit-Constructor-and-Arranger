class_name PartsListDialog
extends AcceptDialog
## The kit's parts list as a table, grouped by category, with Copy, Save CSV…
## and Save text… buttons. What they give also has the input list.

signal toast_requested(text: String)

var table: Tree
var _rows: Array[Dictionary] = []
var _inputs: Array[Dictionary] = []
var _kit_name := ""


func _init() -> void:
	name = "PartsListDialog"
	title = "Parts list"
	ok_button_text = "Close"
	min_size = Vector2i(560, 480)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	add_child(box)
	table = Tree.new()
	table.name = "Table"
	table.columns = 2
	table.column_titles_visible = true
	table.set_column_title(0, "Item")
	table.set_column_title(1, "Qty")
	table.set_column_expand(1, false)
	table.set_column_custom_minimum_width(1, 60)
	table.hide_root = true
	table.select_mode = Tree.SELECT_ROW
	table.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(table)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 8)
	box.add_child(buttons)
	_button(buttons, "Copy", "Copy the list as text.", copy_to_clipboard)
	_button(buttons, "Save CSV…", "Save the list for a spreadsheet.", func() -> void:
		FileActions.export_dialog(self, "Save parts list", "*.csv ; CSV spreadsheet", FileActions.safe_name(_kit_name) + "-parts.csv", func(p: String) -> void: _report(save_csv(p), p)))
	_button(buttons, "Save text…", "Save the list as plain text.", func() -> void:
		FileActions.export_dialog(self, "Save parts list", "*.txt ; Text file", FileActions.safe_name(_kit_name) + "-parts.txt", func(p: String) -> void: _report(save_text(p), p)))
	confirmed.connect(hide)


## Fills the table from a kit and opens the dialog.
func show_for(doc: Dictionary) -> void:
	fill(doc)
	popup_centered()


func fill(doc: Dictionary) -> void:
	var world := KitWorld.compute(doc)
	_rows = PartsList.rows(doc, world)
	_inputs = InputList.rows(doc, world)
	_kit_name = str(doc.get("name", "Kit"))
	title = "Parts list — %s" % _kit_name
	table.clear()
	var root := table.create_item()
	var cat := ""
	var group: TreeItem
	for r in _rows:
		if r["category"] != cat:
			cat = r["category"]
			group = table.create_item(root)
			group.set_text(0, cat)
			group.set_selectable(0, false)
			group.set_selectable(1, false)
			group.set_custom_color(0, UiTheme.ACCENT)
		var row := table.create_item(group)
		row.set_text(0, r["label"])
		row.set_text(1, str(r["qty"]))
		row.set_text_alignment(1, HORIZONTAL_ALIGNMENT_RIGHT)


func rows() -> Array[Dictionary]:
	return _rows


func copy_to_clipboard() -> void:
	DisplayServer.clipboard_set(PartsList.to_text(_rows, _kit_name, _inputs))
	toast_requested.emit("Parts list copied.")


## UTF-8 with a byte-order mark, so spreadsheet apps (Excel on Windows) read
## "×" and other non-ASCII labels correctly.
func save_csv(path: String) -> Error:
	return _write(FilePaths.with_extension(path, ".csv"), PartsList.to_csv(_rows, _inputs), true)


func save_text(path: String) -> Error:
	return _write(FilePaths.with_extension(path, ".txt"), PartsList.to_text(_rows, _kit_name, _inputs))


## Writes straight to the path or picker URI.
func _write(path: String, text: String, bom := false) -> Error:
	var data := PackedByteArray([0xEF, 0xBB, 0xBF]) if bom else PackedByteArray()
	data.append_array(text.to_utf8_buffer())
	return FilePaths.write_bytes(path, data)


func _report(err: Error, path: String) -> void:
	var shown := FilePaths.display_name(path)
	toast_requested.emit("Saved %s." % shown if err == OK else "Couldn't save %s (%s)." % [shown, error_string(err)])


func _button(row: HBoxContainer, text: String, tip: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.tooltip_text = tip
	b.pressed.connect(on_press)
	row.add_child(b)
	return b
