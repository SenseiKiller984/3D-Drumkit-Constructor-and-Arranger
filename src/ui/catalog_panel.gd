class_name CatalogPanel
extends PanelContainer
## The parts catalog: collapsible categories and subcategories, a search box
## and the starter kits. Click an entry to add it, or drag it into the 3D view.
## The Room section shows only while the walls are on (set_room_shown), the
## Stage section only on Stage and Outdoor (set_stage_shown), and its Decks
## and Steps & ramps entries are off while the stage is Built for you
## (set_stage_build).

signal add_requested(type_id: String)
signal starter_requested(kit_name: String)

const WIDTH := 260
const CATEGORY_NAMES := {
	"drums": "Drums", "cymbals": "Cymbals", "hardware": "Hardware",
	"percussion": "Percussion", "electronic": "Electronics", "sound": "Sound", "stage": "Stage", "room": "Room",
}
const DRAG_KIND := "catalog_part"
## The subsections of a category in the order a stage goes up, where
## that isn't the order of their parts' names; any other comes after.
const SUBCATEGORY_ORDER := {"stage": ["Decks", "Steps & ramps", "Truss & rigging", "Canopy & scrim"]}
## The Stage subsections placed by hand: off in Built for you, with BY_HAND_TIP.
const BY_HAND := ["Decks", "Steps & ramps"]
const BY_HAND_TIP := "Choose Deck by deck on the Kit tab to place these by hand."

var _search: LineEdit
var _scroll: ScrollContainer
var _list: VBoxContainer
## Sections in display order: {"header": Button, "body": VBoxContainer,
## "parent": section or null, "open": bool, "entries": [{"button", "type"}]}
var _sections: Array[Dictionary] = []
var _empty: Label
## Whether the Room section is shown and searched: the walls are on.
var _room_shown := false
## Whether the Stage section is shown and searched: there is a stage.
var _stage_shown := false
## Whether the Stage pieces placed by hand (BY_HAND) are on: Deck by deck.
var _by_hand := true


## True when the part's words hold the query, in any case: its name,
## description and section, the names of its switches and of the choices it
## offers (a Zil-Bel, O-Zone holes), but not its measurements. Hyphens,
## slashes and spaces count alike ("hihat", "hi hat" and "hi-hat" all match),
## and a query of several words matches when each of them is there.
static func matches(t: PartType, query: String) -> bool:
	var q := _words(query)
	if q == "":
		return true
	var text := _search_text(t)
	if text.contains(q) or text.replace(" ", "").contains(q.replace(" ", "")):
		return true
	for w in q.split(" "):
		if not text.contains(w):
			return false
	return true


## Lower case, with hyphens, slashes, underscores and runs of spaces as one space.
static func _words(text: String) -> String:
	var out := text.to_lower()
	for c in ["-", "/", "_", "(", ")", ",", "."]:
		out = out.replace(c, " ")
	while out.contains("  "):
		out = out.replace("  ", " ")
	return out.strip_edges()


static func _search_text(t: PartType) -> String:
	var parts: PackedStringArray = [t.name, t.description, t.subcategory]
	for d in t.params:
		if d.kind == "bool":
			parts.append(d.label)
		elif d.kind == "enum":
			for o in d.options:
				parts.append(str(o[1]))
	return _words(" ".join(parts))


func _ready() -> void:
	name = "Catalog"
	theme_type_variation = "SidePanel"
	custom_minimum_size.x = WIDTH
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	add_child(col)
	var title := Label.new()
	title.text = "CATALOG"
	title.theme_type_variation = "SectionLabel"
	col.add_child(title)
	_search = LineEdit.new()
	_search.placeholder_text = "Search parts"
	_search.clear_button_enabled = true
	_search.text_changed.connect(func(_t: String) -> void: _apply_filter())
	col.add_child(_search)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	_scroll = scroll
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 1)
	scroll.add_child(_list)
	_empty = Label.new()
	_empty.text = "No parts match."
	_empty.theme_type_variation = "DimLabel"
	_empty.visible = false
	_list.add_child(_empty)
	rebuild()


func scroll_container() -> ScrollContainer:
	return _scroll


## Touch mode: a swipe scrolls the list, a tap adds a part, and a part held
## still for a moment can then be dragged into the 3D view.
func set_touch(on: bool) -> void:
	var have := _scroll.get_node_or_null("TouchScroll")
	if on and have == null:
		TouchScroll.new().attach(_scroll)
	elif not on and have != null:
		have.queue_free()


## Rebuilds the list from the registry and the starter kits.
func rebuild() -> void:
	for s in _sections:
		s["header"].queue_free()
		s["body"].queue_free()
	_sections.clear()
	var by_cat := {}
	for t in PartRegistry.all():
		if not by_cat.has(t.category):
			by_cat[t.category] = []
		by_cat[t.category].append(t)
	for cat in PartRegistry.CATEGORY_ORDER:
		if not by_cat.has(cat):
			continue
		var sec := _section(CATEGORY_NAMES.get(cat, cat.capitalize()), _list, null, cat == "drums")
		var subs := {}
		var order: Array[String] = []
		for sub: String in SUBCATEGORY_ORDER.get(cat, []):
			subs[sub] = []
			order.append(sub)
		for t in by_cat[cat]:
			var sub: String = t.subcategory
			if not subs.has(sub):
				subs[sub] = []
				order.append(sub)
			subs[sub].append(t)
		order = order.filter(func(sub: String) -> bool: return not subs[sub].is_empty())
		for sub in order:
			var target := sec
			if sub != "" and order.size() > 1:
				target = _section(sub, sec["body"], sec, true)
			for t in subs[sub]:
				_entry(target, t.name, t.description, func() -> void: add_requested.emit(t.id), t.id)
	var starters := _section("Starter kits", _list, null, true)
	for kit in StarterKits.names():
		_entry(starters, kit, "Load the %s starter kit." % kit, func() -> void: starter_requested.emit(kit), "")
	_apply_by_hand()
	_apply_filter()


## The entry button for a part type, for tests and the smoke run.
func entry_for(type_id: String) -> Button:
	for s in _sections:
		for e in s["entries"]:
			if e["type"] == type_id:
				return e["button"]
	return null


## Shows the Room section and lets search find its pieces (walls on), or
## hides it and keeps them out of search (walls off).
func set_room_shown(on: bool) -> void:
	if on == _room_shown:
		return
	_room_shown = on
	_apply_filter()


## Shows the Stage section and lets search find its pieces (on Stage and
## Outdoor), or hides it and keeps them out of search (on the Floor).
func set_stage_shown(on: bool) -> void:
	if on == _stage_shown:
		return
	_stage_shown = on
	_apply_filter()


## Turns the Stage section's Decks and Steps & ramps entries off while the
## stage is Built for you (`build` "auto"), their tooltip saying where to
## place them by hand, and on again Deck by deck ("decks").
func set_stage_build(build: String) -> void:
	if (build != "auto") == _by_hand:
		return
	_by_hand = build != "auto"
	_apply_by_hand()


func _apply_by_hand() -> void:
	for s in _sections:
		for e in s["entries"]:
			var t := PartRegistry.get_type(e["type"]) if e["type"] != "" else null
			if t != null and t.category == "stage" and BY_HAND.has(t.subcategory):
				var b: Button = e["button"]
				b.disabled = not _by_hand
				b.tooltip_text = e["tip"] if _by_hand else BY_HAND_TIP


func set_query(q: String) -> void:
	_search.text = q
	_apply_filter()


func _section(title: String, parent: Control, parent_sec: Variant, open: bool) -> Dictionary:
	var header := Button.new()
	header.theme_type_variation = "HeaderRow"
	header.text = title if parent_sec == null else title
	header.alignment = HORIZONTAL_ALIGNMENT_LEFT
	header.focus_mode = Control.FOCUS_NONE
	header.add_theme_font_size_override("font_size", 14 if parent_sec == null else 13)
	if parent_sec != null:
		header.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
	parent.add_child(header)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 0)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_child(body)
	parent.add_child(margin)
	var sec := {"header": header, "body": body, "box": margin, "parent": parent_sec, "open": open, "entries": []}
	header.pressed.connect(func() -> void:
		sec["open"] = not sec["open"]
		_apply_filter())
	_sections.append(sec)
	return sec


func _entry(sec: Dictionary, text: String, tip: String, on_press: Callable, type_id: String) -> void:
	var b := Button.new()
	b.theme_type_variation = "FlatRow"
	b.text = text
	b.tooltip_text = tip
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(on_press)
	if type_id != "":
		b.set_drag_forwarding(func(_at: Vector2) -> Variant:
			if b.disabled:
				return null
			var preview := Label.new()
			preview.text = text
			preview.add_theme_color_override("font_color", UiTheme.ACCENT)
			b.set_drag_preview(preview)
			return {"kind": DRAG_KIND, "type": type_id}, Callable(), Callable())
	sec["body"].add_child(b)
	sec["entries"].append({"button": b, "type": type_id, "text": text, "tip": tip})


func _apply_filter() -> void:
	var q := _search.text.strip_edges() if _search != null else ""
	var searching := q != ""
	var any := false
	# Children first so a parent knows whether anything below it matched.
	var shown := {}
	for i in range(_sections.size() - 1, -1, -1):
		var s := _sections[i]
		var count := 0
		for e in s["entries"]:
			var t := PartRegistry.get_type(e["type"]) if e["type"] != "" else null
			var hit: bool = (matches(t, q) if t != null else (q == "" or String(e["text"]).to_lower().contains(q.to_lower())))
			if t != null and ((t.category == "room" and not _room_shown) or (t.category == "stage" and not _stage_shown)):
				hit = false
			e["button"].visible = hit
			if hit:
				count += 1
		for j in range(i + 1, _sections.size()):
			if _sections[j]["parent"] == s:
				count += shown.get(j, 0)
		shown[i] = count
		var open: bool = searching or s["open"]
		s["header"].visible = count > 0
		s["header"].icon = UiTheme.arrow_icon(open)
		s["box"].visible = count > 0 and open
		if s["parent"] == null and count > 0:
			any = true
	if _empty != null:
		_empty.visible = not any
		_list.move_child(_empty, _list.get_child_count() - 1)
