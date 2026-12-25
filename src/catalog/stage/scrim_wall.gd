class_name ScrimWall
extends PartType
## A scrim, true to scale: a THICK sheet of windwall mesh, solid vinyl or
## heavy drape cloth, hanging from a scrim socket. On a roof canopy's wall
## it is as long as the wall and drops to the ground (StageRig keeps it so);
## under a truss it is the width and drop you set, centred below it, as a
## backdrop. It doesn't change the hall's sound. Local space: the middle of
## its top edge at the origin, its width along X, hanging down -Y.

## Metres thick.
const THICK := 0.01
const KINDS := [["mesh", "Mesh (windwall)"], ["solid", "Solid (vinyl)"], ["drape", "Drape (heavy cloth)"]]
const COLOURS := [["#141414", "Black"], ["#4a4a4a", "Dark grey"], ["#e6e6e6", "White"], ["#1b2640", "Navy"]]
## How much of the light a windwall's mesh stops.
const MESH_ALPHA := 0.55


func _init() -> void:
	id = "scrim_wall"
	name = "Scrim wall"
	category = "stage"
	subcategory = "Canopy & scrim"
	description = "A mesh, vinyl or drape scrim, for a roof canopy's walls or as a backdrop under a truss."
	mounts_on = PackedStringArray([Socket.SCRIM])
	in_footprint = false
	default_holder = "box_truss"
	overlap_inset = THICK
	params = [
		ParamDef.choice("kind", "Kind", KINDS, "mesh").in_group("Finish"),
		ParamDef.choice("colour", "Colour", COLOURS, "#141414").in_group("Finish"),
		ParamDef.number("width", "Width", "m", 1.0, 24.0, 6.0).in_group("Size"),
		ParamDef.number("drop", "Drop", "m", 1.0, 10.0, 4.0).in_group("Size"),
	]


## Hangs `scrim` as it does from `holder`, its parent, in free mode `free`
## or not: centred on its socket; on a roof canopy's wall laid along it
## (RoofCanopy.WALLS), as long as it and down to the ground; under a truss
## straight along it, with its own width and drop.
static func hang(scrim: Dictionary, holder: Dictionary, free: bool) -> void:
	var at: Dictionary = scrim["placement"]
	at["along"] = 0.5
	at["spin"] = 0.0
	if holder["type"] != "roof_canopy":
		return
	var t := PartRegistry.get_type("scrim_wall")
	var p: Dictionary = scrim["params"]
	at["spin"] = RoofCanopy.WALLS.get(at["socket"], 0.0)
	p["width"] = t.param("width").clamp_value(RoofCanopy.wall_length(holder["params"], at["socket"]), free)
	p["drop"] = t.param("drop").clamp_value(float(holder["params"]["clear"]), free)


func build(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "ScrimWall"
	var box := BoxMesh.new()
	box.size = Vector3(float(p["width"]), float(p["drop"]), THICK)
	var mi := MeshKit.instance(box, _material(p["kind"], Color.html(p["colour"])), Transform3D(Basis.IDENTITY, Vector3(0, -float(p["drop"]) * 0.5, 0)))
	mi.name = "Sheet"
	root.add_child(mi)
	return root


## Windwall mesh see-through, vinyl satin, a drape matte cloth; in High
## the mesh's fine grid and the drape's pleats show.
static func _material(kind: String, colour: Color) -> StandardMaterial3D:
	if Detail.high():
		return Pbr.surface({"mesh": "windwall", "solid": "vinyl", "drape": "drape"}.get(kind, "vinyl"), colour)
	if kind == "mesh":
		var m := Materials.plastic(Color(colour, MESH_ALPHA), 0.8)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		return m
	return Materials.plastic(colour, 0.95 if kind == "drape" else 0.55)


func parts_label(p: Dictionary, display: String) -> String:
	return "Scrim wall, %s × %s, %s" % [Units.format_short(float(p["width"]), display), Units.format_short(float(p["drop"]), display), p["kind"]]
