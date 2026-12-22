class_name FileActions
extends Node
## New, Open, Save and Save As for *.drumkit.json files, with native file
## dialogs. Load problems are reported; nothing here ever crashes on a bad file.

signal toast_requested(text: String)
signal path_changed(path: String)

const EXTENSION := ".drumkit.json"
const FILTER := "*.drumkit.json ; Drum kit"

## Android's picker hands back a URI. Saves there pass no filter: Godot's
## FileDialog adds the filter's extension to a saved path that lacks it, which
## breaks a URI ending in a document id (Downloads, Drive).
static var android := OS.has_feature("android")

var store: KitStore
var current_path := ""


func bind(p_store: KitStore) -> void:
	store = p_store


## Starts an empty kit (one undo step back to the previous kit).
func new_kit() -> void:
	store.replace_doc(KitDoc.new_doc())
	_set_path("")
	toast_requested.emit("New empty kit. Undo brings the previous one back.")


## Forgets the open file (a starter was loaded): Save then asks for a file
## instead of overwriting the one that was open.
func forget_path() -> void:
	_set_path("")


## Opens a kit file as one undo step (Undo brings the previous kit back).
## Returns "" or the reason it couldn't be opened.
func open_path(path: String) -> String:
	var r := KitFile.load_path(path)
	if r.has("error"):
		_report("Couldn't open %s" % FilePaths.display_name(path), r["error"])
		return r["error"]
	store.replace_doc(r["doc"])
	_set_path(path)
	var notes: Array = r.get("notes", [])
	if notes.is_empty():
		toast_requested.emit("Opened %s." % FilePaths.display_name(path))
	else:
		_report("Opened %s with changes" % FilePaths.display_name(path), "\n".join(notes.map(func(n): return "•  " + String(n))))
	return ""


## Saves the kit. Returns "" or the reason it couldn't be saved.
func save_path(path: String) -> String:
	var p := with_extension(path)
	var err := KitFile.save(p, store.doc)
	if err != OK:
		var reason := "Couldn't save %s (%s)." % [FilePaths.display_name(p), error_string(err)]
		_report("Save failed", reason)
		return reason
	_set_path(p)
	toast_requested.emit("Saved %s." % FilePaths.display_name(p))
	return ""


func save() -> void:
	if current_path == "":
		save_as_dialog()
	else:
		save_path(current_path)


func open_dialog() -> void:
	var d := _dialog(FileDialog.FILE_MODE_OPEN_FILE, "Open kit")
	d.file_selected.connect(func(path: String) -> void: open_path(path))
	d.popup_centered_ratio(0.6)


func save_as_dialog() -> void:
	var d := _dialog(FileDialog.FILE_MODE_SAVE_FILE, "Save kit as")
	d.current_file = safe_name(store.doc["name"]) + EXTENSION
	d.file_selected.connect(func(path: String) -> void: save_path(path))
	d.popup_centered_ratio(0.6)


## "kit" and "kit.json" become "kit.drumkit.json"; a picker URI is unchanged.
static func with_extension(path: String) -> String:
	return FilePaths.with_extension(path, EXTENSION)


static func safe_name(n: String) -> String:
	var out := ""
	for ch in n.strip_edges():
		out += ch if ch.is_valid_filename() and ch != " " else ("-" if ch == " " else "")
	return out if out != "" else "kit"


## A native save dialog for an export (parts list, screenshot), starting in
## Documents with `file_name`. Calls `on_selected` with the chosen path.
static func export_dialog(parent: Node, title: String, filter: String, file_name: String, on_selected: Callable) -> FileDialog:
	var d := make_dialog(FileDialog.FILE_MODE_SAVE_FILE, title, filter)
	d.current_dir = OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS)
	d.current_file = file_name
	d.canceled.connect(d.queue_free)
	d.file_selected.connect(func(path: String) -> void:
		on_selected.call(path)
		d.queue_free())
	parent.add_child(d)
	d.popup_centered_ratio(0.6)
	return d


## A native file dialog showing `filter` (none for an Android save).
static func make_dialog(mode: FileDialog.FileMode, title: String, filter: String) -> FileDialog:
	var d := FileDialog.new()
	d.file_mode = mode
	d.access = FileDialog.ACCESS_FILESYSTEM
	d.use_native_dialog = true
	d.title = title
	if not (android and mode == FileDialog.FILE_MODE_SAVE_FILE):
		d.filters = PackedStringArray([filter])
	return d


func _dialog(mode: FileDialog.FileMode, title: String) -> FileDialog:
	var d := make_dialog(mode, title, FILTER)
	if current_path != "" and not FilePaths.is_uri(current_path):
		d.current_dir = current_path.get_base_dir()
	else:
		d.current_dir = OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS)
	d.canceled.connect(d.queue_free)
	d.file_selected.connect(func(_p: String) -> void: d.queue_free())
	add_child(d)
	return d


func _report(title: String, text: String) -> void:
	var d := AcceptDialog.new()
	d.title = title
	d.dialog_text = text
	d.dialog_autowrap = true
	d.min_size = Vector2i(420, 0)
	d.confirmed.connect(d.queue_free)
	d.canceled.connect(d.queue_free)
	add_child(d)
	d.popup_centered()


func _set_path(p: String) -> void:
	current_path = p
	path_changed.emit(p)
