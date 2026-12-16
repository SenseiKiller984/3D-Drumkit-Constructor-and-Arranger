class_name MeshMerge
## Merges a built piece into one mesh per material, so a High detail piece
## costs a handful of draw calls however many sub-parts it has. Tiny parts
## (Detail.tiny) go into their own meshes that cast no shadow and hide beyond
## Detail.TINY_FADE.


## A new root (same name) holding "Merged_%d" and "Tiny_%d" mesh instances.
## The caller frees `root`.
static func merge(root: Node3D) -> Node3D:
	var groups := {}  # key -> {"mat", "tiny", "parts": [[mesh, surface, xform]]}
	var order: Array = []
	_collect(root, Transform3D.IDENTITY, false, groups, order, true)
	var out := Node3D.new()
	if root.name != &"":
		out.name = root.name
	var n_main := 0
	var n_tiny := 0
	for key in order:
		var g: Dictionary = groups[key]
		var mesh := _build(g["parts"])
		if mesh == null:
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = g["mat"]
		if g["tiny"]:
			mi.name = "Tiny_%d" % n_tiny
			n_tiny += 1
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visibility_range_end = Detail.TINY_FADE
			mi.visibility_range_end_margin = Detail.TINY_FADE_MARGIN
			mi.set_meta("detail_tiny", true)
		else:
			mi.name = "Merged_%d" % n_main
			n_main += 1
		out.add_child(mi)
	return out


static func _collect(n: Node, xf: Transform3D, tiny: bool, groups: Dictionary, order: Array, is_root: bool) -> void:
	if n is Node3D and not (n as Node3D).visible:
		return
	var here := xf if is_root else xf * (n as Node3D).transform
	var t := tiny or bool(n.get_meta("detail_tiny", false))
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		var mi := n as MeshInstance3D
		for s in mi.mesh.get_surface_count():
			var mat: Material = mi.material_override if mi.material_override != null else mi.mesh.surface_get_material(s)
			var key := "%d|%s" % [mat.get_instance_id() if mat != null else 0, t]
			if not groups.has(key):
				groups[key] = {"mat": mat, "tiny": t, "parts": []}
				order.append(key)
			groups[key]["parts"].append([mi.mesh, s, here])
	for c in n.get_children():
		if c is Node3D:
			_collect(c, here, t, groups, order, false)


static func _build(parts: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	var any := false
	for p in parts:
		var mesh: Mesh = p[0]
		var s: int = p[1]
		var indexed := true
		if mesh is ArrayMesh:
			var am := mesh as ArrayMesh
			if am.surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
				continue
			indexed = (am.surface_get_format(s) & Mesh.ARRAY_FORMAT_INDEX) != 0
		var src := mesh
		var src_s := s
		var make_tangents := _needs_tangents(mesh, s)
		if not indexed or make_tangents:
			var ix := SurfaceTool.new()
			ix.create_from(mesh, s)
			if not indexed:
				ix.index()
			if make_tangents:
				ix.generate_tangents()
			src = ix.commit()
			src_s = 0
		st.append_from(src, src_s, p[2])
		any = true
	if not any:
		return null
	return st.commit()


## Whether surface `s` of `mesh` came without tangents of its own. Godot gives
## such an ArrayMesh stand-ins that ignore the texture, which merging would
## keep and normal maps would show; primitives and MeshKit's meshes (marked
## "tangents") have real ones. Without UVs and normals there is nothing to
## make them from.
static func _needs_tangents(mesh: Mesh, s: int) -> bool:
	if not (mesh is ArrayMesh) or mesh.get_meta("tangents", false):
		return false
	var need := Mesh.ARRAY_FORMAT_TEX_UV | Mesh.ARRAY_FORMAT_NORMAL
	return ((mesh as ArrayMesh).surface_get_format(s) & need) == need
