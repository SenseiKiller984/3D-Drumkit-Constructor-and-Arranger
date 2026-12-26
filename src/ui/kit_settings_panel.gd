class_name KitSettingsPanel
extends VBoxContainer
## What the properties panel shows with nothing selected, and for a deck built
## for you: kit name, the setting and its stage, the riser, rug, drummer
## height and free mode. The Environment section's rows, in order:
## - Setting: Floor (Practice room while the walls are on), Stage or Outdoor;
## - outdoors, Time of day and Crowd reaches;
## - on a stage, Build, Deck set and Deck top;
## - in Built for you, the stage's sliders and switches, and outdoors the
##   Roof canopy;
## - on a stage, Skirt;
## - in Deck by deck, a button to start again from the sliders;
## - the drum riser's rows, then Add rug.
## Each row shows the doc's value after every change (refresh), so a slider
## asked past what the stage's rules allow (StageRules.snap_sizes) ends
## where they put it; one the hall's walls stop also says so, through the
## store's notice (StageRules.HALL_STOPS).

signal add_rug_requested

const RESTART := "Start again from the sliders"
const TIMES := [["night", "Night"], ["day", "Day"]]
const BUILDS := [["auto", "Built for you"], ["decks", "Deck by deck"]]
const DECK_SETS := [["metric", "Metric, 2 × 1 m"], ["imperial", "Imperial, 4 × 8 ft"]]
## [setting path, label] of the sliders, in metres (shown as ft or m).
const STAGE_SIZES := [
	["environment.stage.width", "Stage width"],
	["environment.stage.depth", "Stage depth"],
	["environment.stage.height", "Stage height"],
]
const RISER_SIZES := [
	["environment.riser.width", "Riser width"],
	["environment.riser.depth", "Riser depth"],
	["environment.riser.height", "Riser height"],
	["environment.riser.x", "Riser left/right"],
	["environment.riser.z", "Riser front/back"],
]
## [setting path, label] of the Built for you switches, on any stage.
const STAGE_SWITCHES := [
	["environment.stage.stairs", "Stairs"],
	["environment.stage.ramp", "Loading ramp"],
	["environment.stage.wings", "PA wings"],
]
## The sizes that snap to the deck set's grid: their sliders run over its
## whole steps, a deck at a time.
const GRIDDED := ["environment.stage.width", "environment.stage.depth", "environment.riser.width", "environment.riser.depth"]

var store: KitStore
var fields := {}  # setting path -> ParamField
var name_edit: LineEdit


## The layout depends on these; anything else is a value refresh.
static func shape_of(doc: Dictionary) -> String:
	var env: Dictionary = doc["environment"]
	return "settings|%s|%s|%s|%s|%s|%s|%s" % [doc["units"], doc["free_mode"], env["mode"], env["stage"]["build"],
		env["deck_set"], env["riser"]["enabled"], RoomGeometry.enabled(env)]


## The range of the setting at `path`, [min, max] in metres: the store's
## limits, or for a size that snaps to the grid (GRIDDED) the whole steps of
## `deck_set` inside them (8-64 ft across in imperial).
static func limits(path: String, deck_set: String) -> Array[float]:
	var rule: Dictionary = KitStore._SETTINGS[path]
	var lo: float = rule["min"]
	var hi: float = rule["max"]
	if GRIDDED.has(path):
		return [StageDecks.snap(lo, deck_set, lo, hi), StageDecks.snap(hi, deck_set, lo, hi)]
	return [lo, hi]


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
	var env: Dictionary = doc["environment"]
	var floor_name := "Practice room" if RoomGeometry.enabled(env) else "Floor"
	_field(ParamDef.choice("environment.mode", "Setting", [["floor", floor_name], ["stage", "Stage"], ["outdoor", "Outdoor"]], "floor"))
	if Setting.is_outdoor(env):
		_field(ParamDef.choice("environment.outdoor.time", "Time of day", TIMES, "night"))
		_number("environment.outdoor.crowd", "Crowd reaches")
	if Setting.has_stage(env):
		var by_hand: bool = env["stage"]["build"] == "decks"
		_field(ParamDef.choice("environment.stage.build", "Build", BUILDS, "auto"))
		_field(ParamDef.choice("environment.deck_set", "Deck set", DECK_SETS, "metric"))
		_field(ParamDef.choice("environment.stage.top", "Deck top", StageCommon.TOPS, "black"))
		if not by_hand:
			for n in STAGE_SIZES:
				_number(n[0], n[1])
			for n in STAGE_SWITCHES:
				_field(ParamDef.boolean(n[0], n[1], false))
			if Setting.is_outdoor(env):
				_field(ParamDef.boolean("environment.stage.canopy", "Roof canopy", false))
		_field(ParamDef.boolean("environment.stage.skirt", "Skirt", false))
		if by_hand:
			var again := Button.new()
			again.text = RESTART
			again.tooltip_text = "Lay the stage out from the sliders again, in place of your own layout."
			again.pressed.connect(func() -> void: store.restart_stage())
			add_child(again)
	_field(ParamDef.boolean("environment.riser.enabled", "Drum riser", false))
	if env["riser"]["enabled"]:
		for n in RISER_SIZES:
			_number(n[0], n[1])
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


func _field(d: ParamDef) -> ParamField:
	var f := ParamField.create(d, _read(store.doc, d.key), store.doc["units"], false)
	var path := d.key
	f.bind_to(store, func(v: Variant) -> void: store.set_setting(path, v))
	if f.option != null:
		# Each choice shown whole ("Imperial, 4 × 8 ft"), not cut short.
		f.option.clip_text = false
		f.option.fit_to_longest_item = true
	fields[path] = f
	add_child(f)
	return f


## A slider for the setting at `path`, in metres (shown as ft or m).
func _number(path: String, label: String) -> void:
	var deck_set: String = store.doc["environment"]["deck_set"]
	var lim := limits(path, deck_set)
	var f := _field(ParamDef.number(path, label, "m", lim[0], lim[1], float(_read(store.doc, path))))
	if GRIDDED.has(path):
		f.set_slider_step(StageDecks.grid(deck_set))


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
