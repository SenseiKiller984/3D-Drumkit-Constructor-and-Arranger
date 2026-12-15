class_name KitStats
extends RefCounted
## Test helper: builds a starter kit's pieces and measures what they draw.


## Every item of the starter kit, built on its own (no world transforms).
static func build_kit(kit_name: String) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for it in StarterKits.build(kit_name)["items"]:
		var t := PartRegistry.get_type(it["type"])
		if t != null:
			out.append(t.build(it["params"]))
	return out


static func mesh_count(roots: Array[Node3D]) -> int:
	var n := 0
	for mi in _meshes(roots):
		n += 1
	return n


static func surface_count(roots: Array[Node3D]) -> int:
	var n := 0
	for mi in _meshes(roots):
		n += mi.mesh.get_surface_count()
	return n


static func triangles(roots: Array[Node3D]) -> int:
	var n := 0
	for mi in _meshes(roots):
		n += mesh_triangles(mi.mesh)
	return n


static func mesh_triangles(m: Mesh) -> int:
	var n := 0
	for s in m.get_surface_count():
		var a := m.surface_get_arrays(s)
		var idx: Variant = a[Mesh.ARRAY_INDEX]
		if idx != null and (idx as PackedInt32Array).size() > 0:
			n += (idx as PackedInt32Array).size() / 3
		else:
			n += (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	return n


## One line per mesh instance in tree order, hashed.
static func material_fingerprint(roots: Array[Node3D]) -> int:
	var lines := PackedStringArray()
	for mi in _meshes(roots):
		var m: Material = mi.material_override
		if m == null and mi.mesh.get_surface_count() > 0:
			m = mi.mesh.surface_get_material(0)
		lines.append(_describe(m))
	return "\n".join(lines).hash()


static func _describe(m: Material) -> String:
	if m is StandardMaterial3D:
		var s := m as StandardMaterial3D
		return "%s|%.3f|%.3f|%s|%s|%d|%s|%s" % [s.get_class(), s.metallic, s.roughness, s.albedo_color.to_html(), s.clearcoat_enabled, s.transparency, s.albedo_texture != null, s.normal_enabled]
	return m.get_class() if m != null else "none"


static func free_all(roots: Array[Node3D]) -> void:
	for r in roots:
		r.free()


static func _meshes(roots: Array[Node3D]) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for r in roots:
		_collect(r, out)
	return out


static func _collect(n: Node, out: Array[MeshInstance3D]) -> void:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null and (n as MeshInstance3D).visible:
		out.append(n)
	for c in n.get_children():
		_collect(c, out)
