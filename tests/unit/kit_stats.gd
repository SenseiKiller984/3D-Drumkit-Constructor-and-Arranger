class_name KitStats
extends RefCounted
## Test helper: builds a starter kit's pieces and measures what they draw.


## Every item of the starter kit, built on its own (no world transforms) and,
## in High detail, merged the way KitView merges it.
static func build_kit(kit_name: String) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for it in StarterKits.build(kit_name)["items"]:
		var t := PartRegistry.get_type(it["type"])
		if t != null:
			out.append(build_piece(t, it["params"]))
	return out


static func build_piece(t: PartType, p: Dictionary) -> Node3D:
	var n := t.build(p)
	if Detail.high():
		var merged := MeshMerge.merge(n)
		n.free()
		return merged
	return n


## How long reference_ms()'s fixed work takes on this project's test machine
## at full speed: the fastest of about 2,700 runs on 2026-12-22 (2.29 to
## 2.32 ms). Rebuild budgets are milliseconds at this speed.
const REFERENCE_MS := 2.3


## Does a fixed amount of work that uses none of the app's code (GDScript
## maths and one small mesh) and says how long it took, in ms: how fast the
## machine is running right now.
static func reference_ms() -> float:
	var t0 := Time.get_ticks_usec()
	var v := PackedVector3Array()
	v.resize(20000)
	for i in 20000:
		var a := i * 0.001
		v[i] = Vector3(cos(a), sin(a), a).normalized()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	ArrayMesh.new().add_surface_from_arrays(Mesh.PRIMITIVE_POINTS, arrays)
	return (Time.get_ticks_usec() - t0) / 1000.0


## `ms`, measured while the fixed work took `ref_ms`, as it would be at the
## reference speed.
static func at_reference_speed(ms: float, ref_ms: float) -> float:
	return ms * REFERENCE_MS / maxf(ref_ms, 0.001)


## How long `work` takes, in ms at the reference speed. A shared test machine
## can run at half speed for seconds at a time; the fixed work, timed just
## before and just after, takes that out, so only the cost of `work` counts.
static func timed(work: Callable) -> float:
	var before := reference_ms()
	var t0 := Time.get_ticks_usec()
	work.call()
	var ms := (Time.get_ticks_usec() - t0) / 1000.0
	return at_reference_speed(ms, (before + reference_ms()) * 0.5)


## Defaults, all-min and all-max parameter sets of a part type.
static func param_sets(t: PartType) -> Array:
	var lo := {}
	var hi := {}
	for d in t.params:
		match d.kind:
			"number":
				lo[d.key] = d.min_value
				hi[d.key] = d.max_value
			"enum":
				lo[d.key] = d.options[0][0]
				hi[d.key] = d.options[-1][0]
			"bool":
				lo[d.key] = false
				hi[d.key] = true
			_:
				lo[d.key] = d.default_value
				hi[d.key] = d.default_value
	return [["defaults", t.defaults()], ["min", lo], ["max", hi]]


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
