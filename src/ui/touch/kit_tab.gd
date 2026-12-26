class_name KitTab
extends VBoxContainer
## The touch layouts' Kit tab: Floor, Stage or Outdoor, Walls, inches or
## centimetres, Drummer and Reach (the desktop toolbar's own buttons, moved
## here), the kit's footprint, piece count and file (the status bar,
## stacked), and the kit settings that the desktop shows with nothing
## selected.

signal add_rug_requested

var store: KitStore
var _scroll := ScrollContainer.new()
var _toggles := GridContainer.new()
var _status_slot := VBoxContainer.new()
var _settings_slot := VBoxContainer.new()
var _settings: KitSettingsPanel
var _shape := ""
var _refreshing := false
var _refresh_again := false


func _init() -> void:
	name = "KitTab"
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(_scroll)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 10)
	_scroll.add_child(margin)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 12)
	margin.add_child(box)
	# Pairs side by side: Floor | Stage, Outdoor | Walls, in | cm, Drummer | Reach.
	_toggles.columns = 2
	_toggles.add_theme_constant_override("h_separation", 8)
	_toggles.add_theme_constant_override("v_separation", 8)
	box.add_child(_toggles)
	box.add_child(_status_slot)
	box.add_child(_settings_slot)


func scroll_container() -> ScrollContainer:
	return _scroll


func adopt(toggles: Array[Button], status: StatusBar) -> void:
	for b in toggles:
		_move(b, _toggles)
		b.custom_minimum_size.y = LayoutRules.TOUCH_TARGET
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if status != null:
		_move(status, _status_slot)


## Keeps `b`'s cell while `b` is hidden (Walls, outdoors), so the pairs
## after it stay side by side: a grid gives a hidden button no cell.
func hold_place_of(b: Button) -> void:
	var gap := Control.new()
	gap.name = "Gap"
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gap.visible = not b.visible
	_toggles.add_child(gap)
	_toggles.move_child(gap, b.get_index() + 1)
	b.visibility_changed.connect(func() -> void: gap.visible = not b.visible)


## Shows the kit settings for this store and keeps them up to date.
func build(p_store: KitStore) -> void:
	store = p_store
	store.changed.connect(func(_reason: String) -> void: refresh())
	refresh()


func settings_panel() -> KitSettingsPanel:
	return _settings


func refresh() -> void:
	if store == null:
		return
	if _refreshing:
		_refresh_again = true
		return
	_refreshing = true
	var shape := KitSettingsPanel.shape_of(store.doc)
	if _settings == null or shape != _shape:
		_shape = shape
		if _settings != null:
			_settings_slot.remove_child(_settings)
			_settings.queue_free()
		_settings = KitSettingsPanel.new()
		_settings_slot.add_child(_settings)
		_settings.build(store)
		_settings.add_rug_requested.connect(func() -> void: add_rug_requested.emit())
	_settings.refresh()
	_refreshing = false
	if _refresh_again:
		_refresh_again = false
		refresh()


func _move(c: Control, to: Control) -> void:
	if c.get_parent() == null:
		to.add_child(c)
	elif c.get_parent() != to:
		c.reparent(to, false)
