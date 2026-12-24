class_name RightPanel
extends VBoxContainer
## The desktop layout's right column: an Edit | Room | Mics | Tips row above
## the properties panel, the Room tab, the Mics page or the Tips page. (The
## touch layouts take the panels as their own tab pages.)

signal page_changed(id: String)

const PAGES := [["edit", "Edit"], ["room", "Room"], ["mics", "Mics"], ["tips", "Tips"]]

var _pages := {}
var _buttons := {}
var _current := ""


func _init() -> void:
	name = "RightPanel"
	add_theme_constant_override("separation", 0)


## `pages` is {"edit": PropertiesPanel, "room": RoomPanel, "mics": MicsPanel,
## "tips": TipsPanel}; the row has a button for each page given.
func setup(pages: Dictionary) -> void:
	_pages = pages
	var row := HBoxContainer.new()
	row.name = "PageRow"
	var group := ButtonGroup.new()
	for p in PAGES:
		var id: String = p[0]
		if not pages.has(id):
			continue
		var b := Button.new()
		b.text = p[1]
		b.toggle_mode = true
		b.button_group = group
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func() -> void: show_page(id))
		_buttons[id] = b
		row.add_child(b)
	add_child(row)
	for id in _pages:
		var page: Control = _pages[id]
		page.size_flags_vertical = Control.SIZE_EXPAND_FILL
		add_child(page)
	_set_page("edit")


func show_page(id: String) -> void:
	if _pages.has(id) and id != _current:
		_set_page(id)
		page_changed.emit(id)


func current() -> String:
	return _current


## The side panel's background, behind the row and whichever page shows.
func _draw() -> void:
	draw_style_box(get_theme_stylebox("panel", "SidePanel"), Rect2(Vector2.ZERO, size))


func _set_page(id: String) -> void:
	_current = id
	for pid in _pages:
		(_pages[pid] as Control).visible = pid == id
	# Set without a signal, the group doesn't let the others go.
	for pid in _buttons:
		(_buttons[pid] as Button).set_pressed_no_signal(pid == id)
