class_name PropertiesPanel
extends PanelContainer
## Right panel. Nothing selected: kit settings. One piece: its parameters
## (not hidden ones), position or mount (for a room piece: the surface and
## where on it, or the corner), and Duplicate/Delete/Lock; but a deck built
## for you (built_deck) shows the kit settings it is built from, a stage deck
## with BUILT_NOTE, and the stage's other pieces built for you (stairs, a
## ramp, a PA wing, the dock) have PIECE_NOTE over their own page.
## Several: count, Duplicate, Delete and Rotate ±15°.
## The layout is rebuilt only when its shape changes
## (selection, type, units, free mode, mount, a panel's surface and that
## surface's size); otherwise values refresh in place, so a slider keeps
## working while the store updates under it.

signal select_requested(ids: PackedStringArray)
signal toast_requested(text: String)
signal add_rug_requested

const WIDTH := 300
const POSITION_RANGE_CM := 1500.0
## The surfaces a panel can go on and the corners a trap can stand in.
const SURFACE_CHOICES := [["front", "Front wall"], ["back", "Back wall"], ["left", "Left wall"], ["right", "Right wall"], ["ceiling", "Ceiling"]]
const CORNER_CHOICES := [["back_left", "Back left"], ["back_right", "Back right"], ["front_left", "Front left"], ["front_right", "Front right"]]
## Above the kit settings for a selected stage deck built for you (Built for
## you): Deck by deck frees it. Not for a riser deck, which no way of
## building frees.
const BUILT_NOTE := "This deck is built for you from these settings. To move one deck, choose Deck by deck."
## Over the page of a piece of the stage's structure Built for you lays out
## that isn't a deck (stairs, a ramp, a PA wing, the dock): its edits are
## refused with the same words (StageRules.BUILT_OWN).
const PIECE_NOTE := StageRules.BUILT_OWN

var store: KitStore
var selection := PackedStringArray()
## "param:<key>", "x", "z", "rot_y", "along", "spin", "surface", "u", "v",
## "corner" -> ParamField
var fields := {}
## The one piece's "How often you play it" choice, null if it isn't playable.
var importance_choice: OptionButton
var _body: VBoxContainer
var _shape := ""
var _settings: KitSettingsPanel
var _title: Label
var _subtitle: Label
var _lock_btn: Button
var _socket_opt: OptionButton
var _socket_ids: Array = []
var _parent_label: Label
var _count_label: Label
## The kit's current warnings; those naming the selected piece are listed.
var warnings: Array = []
var _warn_box: VBoxContainer
var _refreshing := false
var _refresh_again := false
var _scroll: ScrollContainer
## With nothing selected: the kit settings (desktop), or only a hint (the
## touch layouts, whose Kit tab has the kit settings).
var kit_when_empty := true:
	set(v):
		kit_when_empty = v
		refresh()


func _ready() -> void:
	name = "Properties"
	theme_type_variation = "SidePanel"
	custom_minimum_size.x = WIDTH
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	_scroll = scroll
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_right", 8)
	scroll.add_child(margin)
	_body = VBoxContainer.new()
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_child(_body)


func bind(p_store: KitStore) -> void:
	store = p_store
	refresh()


func set_warnings(list: Array) -> void:
	warnings = list
	_fill_warnings()


## The "⚠ …" lines shown for the selected piece.
func warning_lines() -> PackedStringArray:
	var out := PackedStringArray()
	if _warn_box != null and is_instance_valid(_warn_box):
		for c in _warn_box.get_children():
			out.append((c as Label).text)
	return out


func _fill_warnings() -> void:
	if _warn_box == null or not is_instance_valid(_warn_box):
		return
	for c in _warn_box.get_children():
		_warn_box.remove_child(c)
		c.queue_free()
	if selection.size() == 1:
		for w in KitWarnings.for_item(warnings, selection[0]):
			var l := Label.new()
			l.text = "⚠ " + str(w["message"])
			l.theme_type_variation = "WarnLabel"
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_warn_box.add_child(l)
	_warn_box.visible = _warn_box.get_child_count() > 0


func show_selection(ids: PackedStringArray) -> void:
	selection = ids
	refresh()


## The field for one of the selected piece's parameters.
func field(key: String) -> ParamField:
	return fields.get("param:" + key)


func settings_panel() -> KitSettingsPanel:
	return _settings


func scroll_container() -> ScrollContainer:
	return _scroll


func refresh() -> void:
	if store == null or _body == null:
		return
	if _refreshing:
		# A store change from inside a refresh: run once more afterwards.
		_refresh_again = true
		return
	_refreshing = true
	var shape := _shape_now()
	if shape != _shape:
		_rebuild(shape)
	else:
		_update()
	_refreshing = false
	if _refresh_again:
		_refresh_again = false
		refresh()


## Whether `it` is a deck built for you: one of the stage's in Built for you,
## or of the riser's in either way of building. Its settings are the kit's.
static func built_deck(it: Dictionary) -> bool:
	return it.get("type", "") == "stage_deck" and it.get("built", "") in ["stage", "riser"]


func _shape_now() -> String:
	var doc := store.doc
	if selection.is_empty():
		return KitSettingsPanel.shape_of(doc) if kit_when_empty else "hint"
	if selection.size() > 1:
		return "multi|" + ",".join(selection)
	var it := KitDoc.find_item(doc, selection[0])
	if it.is_empty():
		return "missing"
	if built_deck(it):
		return "built|%s|%s" % [it["built"], KitSettingsPanel.shape_of(doc)]
	var p: Dictionary = it["placement"]
	# A built piece's note comes and goes with its mark (Deck by deck frees it).
	var s := "one|%s|%s|%s|%s|%s|%s" % [it["id"], it["type"], doc["units"], doc["free_mode"], p["kind"], it.get("built", "")]
	if p["kind"] == "mount":
		s += "|%s|%s" % [p["parent"], p["socket"]]
	elif p["kind"] == "surface":
		# The Across and Height fields run the surface's size.
		s += "|%s|%s" % [p["surface"], RoomGeometry.surface_size(doc["environment"], p["surface"])]
	return s


func _rebuild(shape: String) -> void:
	_shape = shape
	for c in _body.get_children():
		_body.remove_child(c)
		c.queue_free()
	fields.clear()
	_settings = null
	_socket_opt = null
	_warn_box = null
	importance_choice = null
	if selection.is_empty() and not kit_when_empty:
		var hint := Label.new()
		hint.text = "Tap a piece to edit it."
		hint.theme_type_variation = "DimLabel"
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_body.add_child(hint)
	elif selection.is_empty():
		_build_settings()
	elif selection.size() > 1:
		_build_multi()
	else:
		var it := KitDoc.find_item(store.doc, selection[0])
		if built_deck(it):
			# The riser's decks follow its settings in either way of
			# building, so the note's way to move one doesn't apply.
			if it["built"] == "stage":
				_label(BUILT_NOTE).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_build_settings()
		elif not it.is_empty():
			if it.get("built", "") == "stage" and StageRules.STRUCTURE.has(it["type"]):
				_label(PIECE_NOTE).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_build_single(it)
	_update()


func _build_settings() -> void:
	_settings = KitSettingsPanel.new()
	_body.add_child(_settings)
	_settings.build(store)
	_settings.add_rug_requested.connect(func() -> void: add_rug_requested.emit())


func _update() -> void:
	if _settings != null:
		_settings.refresh()
		return
	if selection.size() > 1:
		_update_multi()
		return
	var it := KitDoc.find_item(store.doc, selection[0]) if selection.size() == 1 else {}
	if it.is_empty():
		return
	var t := PartRegistry.get_type(it["type"])
	if t == null:
		return
	_title.text = t.parts_label(it["params"], store.doc["units"])
	var sub := t.name if t.name != _title.text else ""
	if it["locked"]:
		sub += ("  ·  " if sub != "" else "") + "Locked"
	_subtitle.text = sub
	_subtitle.visible = sub != ""
	if importance_choice != null:
		importance_choice.select(Importance.VALUES.find(Importance.of(store.doc, it)))
	for d in t.params:
		var f: ParamField = fields.get("param:" + d.key)
		if f == null:
			continue
		if d.kind == "ref":
			var choices := _ref_choices(d)
			f.set_choices(choices)
			# A plug into a piece that has been removed reads as not plugged in.
			if d.key in Patch.PLUG_KEYS and not choices.any(func(c: Array) -> bool: return c[0] == it["params"][d.key]):
				f.set_value("")
				continue
		f.set_value(it["params"][d.key])
	var p: Dictionary = it["placement"]
	if p["kind"] == "floor":
		fields["x"].set_value(float(p["x"]) * 100.0)
		fields["z"].set_value(float(p["z"]) * 100.0)
		fields["rot_y"].set_value(float(p["rot_y"]))
		for k in ["x", "z", "rot_y"]:
			fields[k].set_editable(not it["locked"])
	elif p["kind"] == "mount":
		var parent := KitDoc.find_item(store.doc, p["parent"])
		var pt := PartRegistry.get_type(parent.get("type", ""))
		_parent_label.text = pt.parts_label(parent["params"], store.doc["units"]) if pt != null else "?"
		_fill_sockets(it, parent, pt)
		if fields.has("along"):
			fields["along"].set_value(float(p["along"]) * fields["along"].def.max_value)  # 100 % or 360°
		fields["spin"].set_value(float(p["spin"]))
	elif p["kind"] == "surface":
		fields["surface"].set_value(p["surface"])
		fields["u"].set_value(float(p["u"]) * 100.0)
		fields["v"].set_value(float(p["v"]) * 100.0)
		for k in ["surface", "u", "v"]:
			fields[k].set_editable(not it["locked"])
	elif p["kind"] == "corner":
		fields["corner"].set_value(p["corner"])
		fields["corner"].set_editable(not it["locked"])
	_lock_btn.text = "Unlock" if it["locked"] else "Lock"
	_lock_btn.set_pressed_no_signal(it["locked"])
	_fill_warnings()


# --- one piece -----------------------------------------------------------

func _build_single(it: Dictionary) -> void:
	var t := PartRegistry.get_type(it["type"])
	if t == null:
		_label("Unknown part '%s'." % it["type"], "WarnLabel")
		return
	var id: String = it["id"]
	_title = _label("", "TitleLabel")
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_subtitle = _label("", "DimLabel")
	_warn_box = VBoxContainer.new()
	_warn_box.name = "Warnings"
	_body.add_child(_warn_box)
	if Importance.playable(it["type"]):
		_build_importance(id)
	var groups: Array[String] = []
	for d in t.params:
		if not d.hidden and not groups.has(d.group):
			groups.append(d.group)
	for g in groups:
		_section(g if g != "" else "Setup")
		for d in t.params:
			if d.group != g or d.hidden:
				continue
			var key := d.key
			var f := ParamField.create(d, it["params"][key], store.doc["units"], store.doc["free_mode"])
			f.bind_to(store, func(v: Variant) -> void: store.update_params(id, {key: v}))
			fields["param:" + key] = f
			_body.add_child(f)
	var p: Dictionary = it["placement"]
	if p["kind"] == "floor":
		_section("Position")
		_place_field("x", "Left / right", "cm", -POSITION_RANGE_CM, POSITION_RANGE_CM, id)
		_place_field("z", "Front / back", "cm", -POSITION_RANGE_CM, POSITION_RANGE_CM, id)
		_place_field("rot_y", "Rotation", "deg", -180.0, 180.0, id)
	elif p["kind"] == "mount":
		_section("Mount")
		var row := HBoxContainer.new()
		var l := Label.new()
		l.text = "On"
		row.add_child(l)
		_parent_label = Label.new()
		_parent_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_parent_label.clip_text = true
		_parent_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		row.add_child(_parent_label)
		var sel := Button.new()
		sel.text = "Select"
		sel.tooltip_text = "Select the piece this is mounted on."
		sel.pressed.connect(func() -> void: select_requested.emit(PackedStringArray([p["parent"]])))
		row.add_child(sel)
		_body.add_child(row)
		var srow := HBoxContainer.new()
		var sl := Label.new()
		sl.text = "Mount point"
		sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		srow.add_child(sl)
		_socket_opt = OptionButton.new()
		_socket_opt.custom_minimum_size.x = ParamField.CONTROL_WIDTH
		_socket_opt.clip_text = true
		_socket_opt.item_selected.connect(func(i: int) -> void: _choose_socket(id, i))
		srow.add_child(_socket_opt)
		_body.add_child(srow)
		var parent := KitDoc.find_item(store.doc, p["parent"])
		var pt := PartRegistry.get_type(parent.get("type", ""))
		var s := pt.socket(parent["params"], p["socket"]) if pt != null else null
		if s != null and s.kind == Socket.HOOP:
			_place_field("along", "Around the hoop", "deg", 0.0, 360.0, id)
		elif s != null and s.is_tube():
			_place_field("along", "Position on tube", "%", 0.0, 100.0, id)
		_place_field("spin", "Turn", "deg", -180.0, 180.0, id)
	elif p["kind"] == "surface":
		_section("Position")
		var extent := RoomGeometry.surface_size(store.doc["environment"], p["surface"]) * 100.0
		_room_field(ParamDef.choice("surface", "On", SURFACE_CHOICES, p["surface"]), id)
		_room_field(ParamDef.number("u", "Across", "cm", 0.0, extent.x, 0.0), id)
		_room_field(ParamDef.number("v", "From front wall" if p["surface"] == "ceiling" else "Height", "cm", 0.0, extent.y, 0.0), id)
	elif p["kind"] == "corner":
		_section("Position")
		_room_field(ParamDef.choice("corner", "Corner", CORNER_CHOICES, p["corner"]), id)
	_section("")
	var buttons := HBoxContainer.new()
	_body.add_child(buttons)
	_action(buttons, "Duplicate", "Copy this piece and everything on it.", func() -> void: _duplicate())
	_action(buttons, "Delete", "Remove this piece and everything on it.", func() -> void: _delete())
	_lock_btn = _action(buttons, "Lock", "A locked piece can't be moved.", func() -> void:
		var cur := KitDoc.find_item(store.doc, id)
		store.set_locked(PackedStringArray([id]), not cur.get("locked", false)))
	_lock_btn.toggle_mode = true
	if t.description != "":
		var desc := _label(t.description, "DimLabel")
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.add_theme_font_size_override("font_size", 12)


## A choice of the four importance values, in Importance.VALUES order.
static func importance_option() -> OptionButton:
	var o := OptionButton.new()
	o.custom_minimum_size.x = ParamField.CONTROL_WIDTH
	o.clip_text = true
	o.fit_to_longest_item = false
	for v in Importance.VALUES:
		o.add_item(Importance.LABELS[v])
	return o


func _build_importance(id: String) -> void:
	var row := HBoxContainer.new()
	_body.add_child(row)
	var l := Label.new()
	l.text = "How often you play it"
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 60
	row.add_child(l)
	importance_choice = importance_option()
	importance_choice.item_selected.connect(func(i: int) -> void:
		store.set_importance(PackedStringArray([id]), Importance.VALUES[i]))
	row.add_child(importance_choice)


func _place_field(key: String, label: String, unit: String, lo: float, hi: float, id: String) -> void:
	var d := ParamDef.number(key, label, unit, lo, hi, 0.0)
	var f := ParamField.create(d, 0.0, store.doc["units"], false)
	f.bind_to(store, func(v: Variant) -> void: _apply_place(id, key, float(v)))
	fields[key] = f
	_body.add_child(f)


func _apply_place(id: String, key: String, v: float) -> void:
	var it := KitDoc.find_item(store.doc, id)
	if it.is_empty():
		return
	var p: Dictionary = it["placement"].duplicate()
	match key:
		"x", "z":
			p[key] = v / 100.0
		"along":
			p[key] = v / fields[key].def.max_value
		_:
			p[key] = v
	var reason := store.set_placement(id, p)
	if reason != "":
		toast_requested.emit(reason)
		refresh.call_deferred()


## A room piece's Position field `d`, keyed by its placement key.
func _room_field(d: ParamDef, id: String) -> void:
	var f := ParamField.create(d, d.default_value, store.doc["units"], false)
	f.bind_to(store, func(v: Variant) -> void: _apply_room(id, d.key, v))
	fields[d.key] = f
	_body.add_child(f)


## Moves a room piece from its Position fields. A panel keeps its u and v
## when it goes onto another surface, and stays inside its surface
## (RoomRules.clamp_panel) rather than being refused at an edge.
func _apply_room(id: String, key: String, v: Variant) -> void:
	var it := KitDoc.find_item(store.doc, id)
	if it.is_empty():
		return
	var p: Dictionary = it["placement"].duplicate()
	p[key] = float(v) / 100.0 if key == "u" or key == "v" else v
	if p["kind"] == "surface":
		var uv := RoomRules.clamp_panel(store.doc["environment"], p["surface"], AcousticPanel.panel_size(it["params"]), Vector2(p["u"], p["v"]))
		p = KitDoc.surface_placement(p["surface"], uv.x, uv.y)
	var reason := store.set_placement(id, p)
	if reason != "":
		toast_requested.emit(reason)
	# Show where it went: inside its surface, or where it was if refused.
	refresh.call_deferred()


func _fill_sockets(it: Dictionary, parent: Dictionary, pt: PartType) -> void:
	if _socket_opt == null:
		return
	_socket_opt.clear()
	_socket_ids.clear()
	var t := PartRegistry.get_type(it["type"])
	if pt == null or t == null:
		return
	var cur: String = it["placement"]["socket"]
	for s in pt.sockets(parent["params"]):
		if not t.mounts_on.has(s.kind):
			continue
		if s.id != cur and MountRules.can_mount(store.doc, it["type"], it["id"], parent["id"], s.id) != "":
			continue
		_socket_ids.append(s.id)
		_socket_opt.add_item(s.label if s.label != "" else s.id)
	_socket_opt.select(_socket_ids.find(cur))


func _choose_socket(id: String, i: int) -> void:
	if i < 0 or i >= _socket_ids.size():
		return
	var it := KitDoc.find_item(store.doc, id)
	if it.is_empty() or it["placement"]["socket"] == _socket_ids[i]:
		return
	var p: Dictionary = it["placement"].duplicate()
	p["socket"] = _socket_ids[i]
	var reason := store.set_placement(id, p)
	if reason != "":
		toast_requested.emit(reason)
		refresh()


func _ref_choices(d: ParamDef) -> Array:
	var plug := d.key in Patch.PLUG_KEYS
	var out := [["", "Not plugged in" if plug else "None"]]
	for other in store.doc["items"]:
		if d.ref_types.has(other["type"]):
			var ot := PartRegistry.get_type(other["type"])
			if plug:
				out.append([other["id"], Patch.target_label(store.doc, other["id"])])
			else:
				out.append([other["id"], ot.parts_label(other["params"], store.doc["units"]) if ot != null else other["id"]])
	return out


# --- several pieces ------------------------------------------------------

func _build_multi() -> void:
	_count_label = _label("", "TitleLabel")
	_label("Floor pieces turn around their shared centre.", "DimLabel").autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_section("")
	var row := HBoxContainer.new()
	_body.add_child(row)
	_action(row, "Duplicate", "Copy the selected pieces.", func() -> void: _duplicate())
	_action(row, "Delete", "Remove the selected pieces.", func() -> void: _delete())
	var turn := HBoxContainer.new()
	_body.add_child(turn)
	_action(turn, "Rotate -15°", "Turn clockwise as seen from above.", func() -> void: _rotate(-15.0))
	_action(turn, "Rotate +15°", "Turn anticlockwise as seen from above.", func() -> void: _rotate(15.0))


func _update_multi() -> void:
	if _count_label != null:
		_count_label.text = "%d pieces selected" % selection.size()


func _rotate(degrees: float) -> void:
	if Interaction.floor_ids(store.doc, selection).is_empty():
		toast_requested.emit("Only pieces standing on the floor can be turned.")
		return
	var reason := Interaction.turn_floor(store, selection, degrees)
	if reason != "":
		toast_requested.emit(reason)


func _duplicate() -> void:
	var ids := store.duplicate_items(selection)
	if ids.size() > 0:
		select_requested.emit(ids)


func _delete() -> void:
	store.remove(selection)
	select_requested.emit(PackedStringArray())


# --- widgets -------------------------------------------------------------

func _label(text: String, variation: String = "") -> Label:
	var l := Label.new()
	l.text = text
	l.theme_type_variation = variation
	_body.add_child(l)
	return l


func _section(text: String) -> void:
	_body.add_child(HSeparator.new())
	if text != "":
		_label(text.to_upper(), "SectionLabel")


func _action(row: HBoxContainer, text: String, tip: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.tooltip_text = tip
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(on_press)
	row.add_child(b)
	return b
