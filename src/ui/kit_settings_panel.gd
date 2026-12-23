class_name KitSettingsPanel
extends VBoxContainer
## What the properties panel shows with nothing selected: kit name,
## environment, stage and riser sizes, rug, drummer height and free mode.

signal add_rug_requested

## [setting path, label, unit, shown when] — "stage" only in stage mode,
## "riser" only with the riser on.
const NUMBERS := [
	["environment.stage.width", "Stage width", "m", "stage"],
	["environment.stage.depth", "Stage depth", "m", "stage"],
	["environment.stage.height", "Stage height", "m", "stage"],
	["environment.riser.width", "Riser width", "m", "riser"],
	["environment.riser.depth", "Riser depth", "m", "riser"],
	["environment.riser.height", "Riser height", "m", "riser"],
	["environment.riser.x", "Riser left/right", "m", "riser"],
	["environment.riser.z", "Riser front/back", "m", "riser"],
]

var store: KitStore
var fields := {}  # setting path -> ParamField
var name_edit: LineEdit


## The layout depends on these; anything else is a value refresh.
static func shape_of(doc: Dictionary) -> String:
	var env: Dictionary = doc["environment"]
	return "settings|%s|%s|%s|%s|%s" % [doc["units"], doc["free_mode"], env["mode"], env["riser"]["enabled"], RoomGeometry.enabled(env)]


func build(p_store: KitStore) -> void:
	store = p_store
	var doc := store.doc
	add_theme_constant_override("separation", 8)
	_title("Kit settings")
	var row := HBoxContainer.new()
	var l := Label.new()
	l.text = "Name"
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	name_edit = LineEdit.new()
	name_edit.custom_minimum_size.x = ParamField.CONTROL_WIDTH + 40
	name_edit.text = doc["name"]
	name_edit.text_submitted.connect(func(t: String) -> void:
		_set_name(t)
		name_edit.release_focus())
	name_edit.focus_exited.connect(func() -> void: _set_name(name_edit.text))
	row.add_child(name_edit)
	add_child(row)
	_section("Environment")
	var floor_name := "Practice room" if RoomGeometry.enabled(doc["environment"]) else "Floor"
	_field(ParamDef.choice("environment.mode", "Setting", [["floor", floor_name], ["stage", "Stage"]], "floor"))
	for n in NUMBERS:
		if n[3] == "stage" and doc["environment"]["mode"] == "stage":
			_number(n)
	_field(ParamDef.boolean("environment.riser.enabled", "Drum riser", false))
	if doc["environment"]["riser"]["enabled"]:
		for n in NUMBERS:
			if n[3] == "riser":
				_number(n)
	var rug := Button.new()
	rug.text = "Add rug"
	rug.tooltip_text = "Put a drum rug under the kit."
	rug.disabled = PartRegistry.get_type("drum_rug") == null
	rug.pressed.connect(func() -> void: add_rug_requested.emit())
	add_child(rug)
	_section("Drummer")
	var h: Dictionary = KitStore._SETTINGS["drummer.height_cm"]
	_field(ParamDef.number("drummer.height_cm", "Drummer height", "cm", h["min"], h["max"], 175.0))
	_section("Sizes")
	_field(ParamDef.boolean("free_mode", "Free sizes", false))
	var note := Label.new()
	note.text = "Free sizes allow values beyond what is sold. They are flagged in red."
	note.theme_type_variation = "DimLabel"
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.add_theme_font_size_override("font_size", 12)
	add_child(note)


func refresh() -> void:
	var doc := store.doc
	if not name_edit.has_focus():
		name_edit.text = doc["name"]
	for path in fields:
		(fields[path] as ParamField).set_value(_read(doc, path))


func _set_name(t: String) -> void:
	var n := t.strip_edges()
	if n != "" and n != store.doc["name"]:
		store.set_setting("name", n)
	else:
		name_edit.text = store.doc["name"]


func _field(d: ParamDef) -> void:
	var f := ParamField.create(d, _read(store.doc, d.key), store.doc["units"], false)
	var path := d.key
	f.bind_to(store, func(v: Variant) -> void: store.set_setting(path, v))
	fields[path] = f
	add_child(f)


func _number(n: Array) -> void:
	var rule: Dictionary = KitStore._SETTINGS[n[0]]
	_field(ParamDef.number(n[0], n[1], n[2], rule["min"], rule["max"], float(_read(store.doc, n[0]))))


func _title(text: String) -> void:
	var l := Label.new()
	l.text = text
	l.theme_type_variation = "TitleLabel"
	add_child(l)


func _section(text: String) -> void:
	var l := Label.new()
	l.text = text.to_upper()
	l.theme_type_variation = "SectionLabel"
	add_child(HSeparator.new())
	add_child(l)


static func _read(doc: Dictionary, path: String) -> Variant:
	var v: Variant = doc
	for k in path.split("."):
		v = v[k]
	return v
