class_name DrumCommon
## Shared parameters and helpers for every drum part type.

const HEAD_OPTIONS := [["coated", "Coated"], ["clear", "Clear"], ["black", "Black"]]
const SHELL_MATERIALS := [["wood", "Wood"], ["brass", "Brass"], ["steel", "Steel"], ["aluminium", "Aluminium"], ["acrylic", "Acrylic"]]


## finish, color, hardware (group "Finish") and top_head / bottom_head (group "Heads").
static func finish_params(top_default := "coated", bottom_default := "clear", top_label := "Top head", bottom_label := "Bottom head") -> Array[ParamDef]:
	return [
		ParamDef.choice("finish", "Finish", Materials.DRUM_FINISHES, "lacquer").in_group("Finish"),
		ParamDef.color("color", "Colour", "#8c1c1c").in_group("Finish"),
		ParamDef.choice("hardware", "Hardware", Materials.HARDWARE_FINISHES, "chrome").in_group("Finish"),
		ParamDef.choice("top_head", top_label, HEAD_OPTIONS, top_default).in_group("Heads"),
		ParamDef.choice("bottom_head", bottom_label, HEAD_OPTIONS, bottom_default).in_group("Heads"),
	]


static func color_of(p: Dictionary) -> Color:
	var hex := str(p.get("color", "#8c1c1c"))
	return Color.html(hex) if Color.html_is_valid(hex) else Color(0.55, 0.11, 0.11)


## Options for DrumShell.build from a drum's params.
static func shell_opts(p: Dictionary) -> Dictionary:
	return {
		"finish": p.get("finish", "lacquer"),
		"color": color_of(p),
		"hardware": p.get("hardware", "chrome"),
		"top_head": p.get("top_head", "coated"),
		"bottom_head": p.get("bottom_head", "clear"),
	}


## Material for a non-wood shell (snares), or null for a wood shell.
static func shell_material(shell: String, p: Dictionary) -> Material:
	match shell:
		"brass":
			var m := StandardMaterial3D.new()
			m.albedo_color = Color(0.80, 0.64, 0.34)
			m.metallic = 1.0
			m.roughness = 0.22
			return m
		"steel":
			return Materials.hardware("chrome")
		"aluminium":
			return Materials.hardware("brushed")
		"acrylic":
			var a := StandardMaterial3D.new()
			var c := color_of(p)
			a.albedo_color = Color(c.r, c.g, c.b, 0.45)
			a.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			a.roughness = 0.05
			a.metallic_specular = 0.8
			return a
	return null


static func label(prefix: String, p: Dictionary, display: String) -> String:
	return "%s %s" % [prefix, Units.size_label(float(p.get("diameter", 0.0)), float(p.get("depth", 0.0)), display)]


## A hand strike point at the centre of a batter head facing +Y.
static func batter_strike(pos: Vector3, radius: float) -> Dictionary:
	return {"id": "batter", "label": "Batter head", "limb": "hand", "pos": pos, "normal": Vector3.UP, "ring": radius * 0.3}


static func upright_cylinder(center: Vector3, radius: float, half_height: float) -> Dictionary:
	return {"type": "cylinder", "center": center, "axis": Vector3.UP, "radius": radius, "half_height": half_height}
