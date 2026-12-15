class_name Gong
extends PartType
## Hanging gong: chau (flat face, turned-back rim), wind (flat, no rim) or
## tam-tam (slightly domed, small rim). Local origin is the gong's centre; it
## hangs `size/2 + 5 cm` below its hanger with the face toward +Z.

const KINDS := [["chau", "Chau gong"], ["wind", "Wind gong"], ["tam_tam", "Tam-tam"]]
const HANG_GAP := 0.05
const THICK := 0.003


func _init() -> void:
	id = "gong"
	name = "Gong"
	category = "cymbals"
	subcategory = "Gongs"
	description = "Chau gong, wind gong or tam-tam, 20–60 in, hung on a gong stand."
	mounts_on = PackedStringArray([Socket.GONG_HANG])
	default_holder = "gong_stand"
	params = [
		ParamDef.choice("kind", "Type", KINDS, "chau"),
		ParamDef.number("size", "Size", "in", 20, 60, 32, 1.0),
		ParamDef.choice("finish", "Finish", [["traditional", "Traditional"], ["dark", "Dark"]], "traditional"),
	]


func _r(p: Dictionary) -> float:
	return Units.to_m(p["size"], "in") * 0.5


func mount_offset(p: Dictionary) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(0, -(_r(p) + HANG_GAP), 0))


## Closed lathe profile (radius, y) with +y the face; outside on the left.
func _profile(p: Dictionary) -> PackedVector2Array:
	var r := _r(p)
	var t := THICK
	match p["kind"]:
		"wind":
			return PackedVector2Array([Vector2(0, t), Vector2(r - t, t), Vector2(r, t * 0.5), Vector2(r - t, 0), Vector2(0, 0)])
		"tam_tam":
			var out := PackedVector2Array()
			var dome := r * 0.04
			for i in 9:
				var u := float(i) / 8.0
				out.append(Vector2(u * (r - t), t + dome * cos(u * PI / 2.0)))
			var lip := r * 0.04
			out.append_array([Vector2(r, t), Vector2(r, -lip), Vector2(r - t, -lip), Vector2(r - t, 0)])
			for i in range(8, -1, -1):
				var u := float(i) / 8.0
				out.append(Vector2(u * (r - t), dome * cos(u * PI / 2.0)))
			return out
	var rim := r * 0.08
	return PackedVector2Array([Vector2(0, t), Vector2(r - t, t), Vector2(r, t), Vector2(r, -rim), Vector2(r - t, -rim), Vector2(r - t, 0), Vector2(0, 0)])


func build(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "Gong"
	var r := _r(p)
	var mat := Materials.cymbal(p.get("finish", "traditional"))
	var plate := MeshKit.lathe_instance(_profile(p), mat, 64)
	plate.transform = Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3.ZERO)  # lathe +Y -> +Z
	root.add_child(plate)
	var cord := Materials.plastic(Color(0.28, 0.12, 0.08), 0.8)
	for sx in [-1.0, 1.0]:
		var hole := Vector3(sx * r * 0.12, r * 0.94, 0)
		root.add_child(MeshKit.tube(hole, Vector3(sx * 0.01, r + HANG_GAP, 0), 0.0025, cord, 6))
	return root


func strike_points(p: Dictionary) -> Array[Dictionary]:
	return [{"id": "face", "label": "Gong face", "limb": "hand", "pos": Vector3(0, 0, THICK), "normal": Vector3(0, 0, 1), "ring": 0.5 * _r(p)}]


func collision_shapes(p: Dictionary) -> Array[Dictionary]:
	return [{"type": "cylinder", "center": Vector3.ZERO, "axis": Vector3(0, 0, 1), "radius": _r(p), "half_height": 0.03}]


func parts_label(p: Dictionary, display: String) -> String:
	var kind_name := "Gong"
	for k in KINDS:
		if k[0] == p.get("kind", "chau"):
			kind_name = k[1]
	return "%s %s" % [kind_name, Units.format_param(p["size"], "in", display)]
