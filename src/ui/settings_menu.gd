class_name SettingsMenu
extends MenuButton
## Settings ▸ Quality: Normal / High detail and the effect switches. Writes to
## AppSettings; the app applies what changes. Items the running graphics can't
## do, or that need High detail, are greyed out with the reason as tooltip.

const ID_NORMAL := 0
const ID_HIGH := 1
const EFFECT_ID0 := 10
const LABELS := {
	"soft_shadows": "Soft shadows", "ambient_occlusion": "Ambient occlusion",
	"screen_reflections": "Screen reflections", "glow": "Glow",
	"sharper_shadows": "Sharper shadows (heavy)", "live_reflections": "Live reflections (heavy)",
	"bounced_light": "Bounced light (heavy)", "smooth_edges": "Extra-smooth edges (heavy)",
}
const HEAVY_TIP := " For strong graphics cards; can slow down laptops."
const TIPS := {
	"normal": "The models as they have always been: quick on any computer.",
	"high": "Very detailed models with real-world metal, wood and finish surfaces. Smooth on laptops.",
	"soft_shadows": "Shadows with soft edges, like real lights.",
	"ambient_occlusion": "Soft shading in corners, under drums and where parts meet.",
	"screen_reflections": "Shiny surfaces reflect what's on screen.",
	"glow": "A gentle glow around the brightest highlights.",
	"sharper_shadows": "Crisper, more detailed shadows." + HEAVY_TIP,
	"live_reflections": "Reflections follow every change as it happens, not just when you stop." + HEAVY_TIP,
	"bounced_light": "Light bounces off the floor and drums onto everything nearby." + HEAVY_TIP,
	"smooth_edges": "Smoother edges on thin rods and rims." + HEAVY_TIP,
}

var settings: AppSettings
var renderer: String = RenderingServer.get_current_rendering_method()


func _init() -> void:
	name = "SettingsMenu"
	text = "Settings"
	flat = false
	focus_mode = Control.FOCUS_NONE
	var pm := get_popup()
	pm.hide_on_checkable_item_selection = false
	pm.add_separator("Quality")
	pm.add_radio_check_item("Normal", ID_NORMAL)
	pm.add_radio_check_item("High detail", ID_HIGH)
	pm.add_separator("Effects")
	for i in AppSettings.EFFECTS.size():
		pm.add_check_item(LABELS[AppSettings.EFFECTS[i]], EFFECT_ID0 + i)
	pm.id_pressed.connect(choose)


func bind(s: AppSettings) -> void:
	settings = s
	s.changed.connect(func(_k: String) -> void: refresh())
	refresh()


## What choosing a menu item does.
func choose(id: int) -> void:
	if settings == null:
		return
	if id == ID_NORMAL or id == ID_HIGH:
		settings.set_value("detail", "high" if id == ID_HIGH else "normal")
		return
	var i := id - EFFECT_ID0
	if i < 0 or i >= AppSettings.EFFECTS.size():
		return
	var key: String = AppSettings.EFFECTS[i]
	if _reason(key) != "":
		return
	settings.set_value(key, not bool(settings.get_value(key)))


func refresh() -> void:
	if settings == null:
		return
	var pm := get_popup()
	var high: bool = settings.get_value("detail") == "high"
	pm.set_item_checked(pm.get_item_index(ID_NORMAL), not high)
	pm.set_item_checked(pm.get_item_index(ID_HIGH), high)
	pm.set_item_tooltip(pm.get_item_index(ID_NORMAL), TIPS["normal"])
	pm.set_item_tooltip(pm.get_item_index(ID_HIGH), TIPS["high"])
	for i in AppSettings.EFFECTS.size():
		var key: String = AppSettings.EFFECTS[i]
		var idx := pm.get_item_index(EFFECT_ID0 + i)
		var why := _reason(key)
		pm.set_item_checked(idx, bool(settings.get_value(key)))
		pm.set_item_disabled(idx, why != "")
		pm.set_item_tooltip(idx, why if why != "" else TIPS[key])


## {"checked", "disabled", "tooltip"} of an item: "normal", "high" or an effect key.
func item_state(key: String) -> Dictionary:
	var pm := get_popup()
	var id := ID_NORMAL if key == "normal" else (ID_HIGH if key == "high" else EFFECT_ID0 + AppSettings.EFFECTS.find(key))
	var idx := pm.get_item_index(id)
	return {"checked": pm.is_item_checked(idx), "disabled": pm.is_item_disabled(idx), "tooltip": pm.get_item_tooltip(idx)}


func _reason(key: String) -> String:
	return QualityRules.unavailable_reason(key, renderer, str(settings.get_value("detail")))
