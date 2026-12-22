class_name AcousticPanel
extends PartType
## An absorbent panel: fibre board wrapped in fabric, hung flat on a wall
## ("wall_panel") or a few cm below the ceiling ("ceiling_panel"). Both share
## these params, so a panel put on the other kind of surface swaps type and
## keeps them (RoomPieces.type_for_surface). Local space: the back face at
## z = 0, centred in X and Y, the thickness along +Z (into the room), X across
## the surface and Y up it.

## Metres a ceiling panel hangs below the ceiling.
const CEILING_GAP := 0.05
## Each size's (across, up) in cm.
const SIZES := {"60x60": Vector2(60, 60), "60x120": Vector2(60, 120), "120x120": Vector2(120, 120)}
const _KINDS := {
	"wall_panel": ["Wall panel", "wall", "An absorbent panel hung on a wall. It takes the first bounces and the ring out of the room."],
	"ceiling_panel": ["Ceiling panel", "ceiling", "An absorbent panel hung flat just below the ceiling, over the kit."],
}
## High detail: the rounding of the board's edges, how far in from them the
## face is set, and how far the face stands out, metres.
const EDGE_RADIUS := 0.015
const FACE_INSET := 0.02
const FACE_DEPTH := 0.003


func _init(type_id: String = "wall_panel") -> void:
	var k: Array = _KINDS[type_id]
	id = type_id
	name = k[0]
	category = "room"
	description = k[2]
	mounts_on = PackedStringArray([k[1]])
	in_footprint = false
	background = false
	var thick := []
	for cm in AcousticMaterials.PANEL:
		thick.append([cm, "%s cm" % cm])
	params = [
		ParamDef.choice("size", "Size", [["60x60", "60 × 60 cm"], ["60x120", "60 × 120 cm"], ["120x120", "120 × 120 cm"]], "60x120").in_group("Size"),
		ParamDef.boolean("turned", "On its side", false).in_group("Size"),
		ParamDef.choice("thickness", "Thickness", thick, "10").in_group("Size"),
		ParamDef.color("color", "Colour", "#3c4048").in_group("Finish"),
	]


## (across, up) in metres as it hangs: on its side, a 60 × 120 is 120 across.
static func panel_size(p: Dictionary) -> Vector2:
	var cm: Vector2 = SIZES.get(p.get("size", ""), SIZES["60x120"])
	if p.get("turned", false):
		cm = Vector2(cm.y, cm.x)
	return cm / 100.0


static func thickness_m(p: Dictionary) -> float:
	return str(p.get("thickness", "10")).to_float() / 100.0


func build(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "AcousticPanel"
	var s := panel_size(p)
	var t := thickness_m(p)
	var c := DrumCommon.color_of(p)
	if not Detail.high():
		var mat := StandardMaterial3D.new()
		mat.albedo_color = c
		mat.roughness = 1.0
		var slab := MeshKit.box(Vector3(s.x, s.y, t), mat)
		slab.position = Vector3(0, 0, t * 0.5)
		root.add_child(slab)
		return root
	# The board in its fabric with rounded edges, and the face set in from
	# them, standing out a little. Pbr's "cloth" is the stage's black cloth;
	# "binding" is the same weave in a colour.
	var body_t := t - FACE_DEPTH
	var body := MeshKit.instance(MeshKit.rounded_box(Vector3(s.x, s.y, body_t), minf(EDGE_RADIUS, body_t * 0.3), 4),
		Pbr.surface("binding", c), MeshKit.at(Vector3(0, 0, body_t * 0.5)))
	body.name = "Board"
	root.add_child(body)
	var face := MeshKit.box(Vector3(s.x - FACE_INSET * 2.0, s.y - FACE_INSET * 2.0, FACE_DEPTH), Pbr.surface("binding", c.lightened(0.05)))
	face.name = "Face"
	face.position = Vector3(0, 0, t - FACE_DEPTH * 0.5)
	root.add_child(Detail.tag(face, "panel_face"))
	return root


## "Wall panel 60 × 120 × 10 cm": its size as sold, whichever way it hangs.
func parts_label(p: Dictionary, display: String) -> String:
	var cm: Vector2 = SIZES.get(p.get("size", ""), SIZES["60x120"])
	var t := thickness_m(p) * 100.0
	return "%s %s × %s × %s %s" % [name, _shown(cm.x, display), _shown(cm.y, display), _shown(t, display), display]


static func _shown(cm: float, display: String) -> String:
	return Units.trim(Units.from_m(cm / 100.0, display))
