class_name Autosave
extends Node
## Saves the kit shortly after every change and when the app closes.

const PATH := "user://autosave.drumkit.json"
const DELAY := 1.0

var path := PATH
var _store: KitStore
var _timer: Timer


func attach(store: KitStore) -> void:
	_store = store
	_timer = Timer.new()
	_timer.one_shot = true
	_timer.wait_time = DELAY
	_timer.timeout.connect(save_now)
	add_child(_timer)
	store.changed.connect(func(_reason): if is_inside_tree(): _timer.start())


func save_now() -> void:
	if _store != null:
		KitFile.save(path, _store.doc)


func _notification(what: int) -> void:
	# Closing the window, the app going to the background (Android may end it
	# there without warning) and the node going away all save.
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_PREDELETE and is_inside_tree():
		save_now()


## The autosaved kit, or {} when there is none or it can't be read.
static func restore(from_path: String = PATH) -> Dictionary:
	var r := KitFile.load_path(from_path)
	return r.get("doc", {})
