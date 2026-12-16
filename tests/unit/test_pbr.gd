extends TestCase
## High detail surfaces: what each part is made of decides how it reflects
## (spec §8.4), with texture maps the app generates itself.


func before_each() -> void:
	Detail.set_level("high")


func _metals() -> Array:
	var out := [Materials.hardware("chrome"), Materials.hardware("brushed")]
	for f in Materials.CYMBAL_FINISHES:
		out.append(Materials.cymbal(f[0]))
	for k in ["brass", "copper", "aluminium"]:
		out.append(Pbr.surface(k))
	return out


func _non_metals() -> Array:
	var out := [Materials.hardware("black"), Materials.drum("lacquer", Color.RED), Materials.drum("satin_fade", Color.BLUE), Materials.drum("pearl_white", Color.WHITE)]
	for k in ["coated", "clear", "black", "mesh"]:
		out.append(Materials.head(k))
	out.append_array([Materials.felt(), Materials.rubber(), Materials.plastic(Color.GRAY)])
	for k in ["carpet", "deck", "shell_interior"]:
		out.append(Pbr.surface(k))
	return out


func test_metal_or_not() -> void:
	for m in _metals():
		assert_eq((m as StandardMaterial3D).metallic, 1.0, "metal: %s" % m.resource_name)
	for m in _non_metals():
		assert_eq((m as StandardMaterial3D).metallic, 0.0, "not metal: %s" % m.resource_name)


func test_roughness_targets() -> void:
	assert_true(Materials.hardware("chrome").roughness <= 0.1, "chrome is a mirror")
	var brushed := Materials.hardware("brushed").roughness
	assert_true(brushed >= 0.2 and brushed <= 0.4, "brushed %.2f" % brushed)
	var powder := Materials.hardware("black").roughness
	assert_true(powder >= 0.35 and powder <= 0.55, "powder coat %.2f" % powder)
	assert_true(Materials.cymbal("brilliant").roughness <= 0.1, "brilliant cymbal")
	var trad := Materials.cymbal("traditional").roughness
	assert_true(trad >= 0.15 and trad <= 0.35, "traditional cymbal %.2f" % trad)
	assert_true(Materials.cymbal("raw").roughness >= 0.4, "raw cymbal")
	assert_true(Materials.cymbal("dark").roughness >= 0.35, "dark cymbal")
	var lacquer := Materials.drum("lacquer", Color.RED)
	assert_true(lacquer.clearcoat_enabled and lacquer.clearcoat_roughness <= 0.05, "lacquer has a glossy clear coat")
	var satin := Materials.drum("satin_fade", Color.RED)
	assert_true(satin.roughness >= 0.5 and not satin.clearcoat_enabled, "satin has no clear coat")
	assert_true(Materials.head("coated").roughness >= 0.7, "coated head")
	var clear := Materials.head("clear")
	assert_true(clear.roughness <= 0.1 and clear.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA, "clear head")
	assert_true(Materials.felt().roughness >= 0.9, "felt")
	assert_true(Materials.rubber().roughness >= 0.8, "rubber")
	assert_true(Pbr.surface("carpet").roughness >= 0.9, "carpet")


func _has_normal(m: StandardMaterial3D) -> bool:
	return m.normal_enabled and m.normal_texture != null


func test_generated_detail_present() -> void:
	var with_normal := {"brushed": Materials.hardware("brushed"), "powder": Materials.hardware("black"), "coated head": Materials.head("coated"), "felt": Materials.felt(), "carpet": Pbr.surface("carpet"), "deck": Pbr.surface("deck")}
	for f in ["traditional", "raw", "dark"]:
		with_normal["cymbal " + f] = Materials.cymbal(f)
	for f in ["wood_natural", "wood_dark", "wood_red"]:
		with_normal[f] = Materials.drum(f, Color.WHITE)
		assert_true(Materials.drum(f, Color.WHITE).albedo_texture != null, f + " has grain colour")
	for k in with_normal:
		assert_true(_has_normal(with_normal[k]), k + " has a generated normal map")
	assert_true(Materials.hardware("brushed").anisotropy_enabled, "brushed shine is stretched")
	for f in Materials.CYMBAL_FINISHES:
		assert_true(Materials.cymbal(f[0]).anisotropy_enabled, "cymbal shine is stretched: " + f[0])
	assert_true(Materials.drum("sparkle", Color.RED).metallic_texture != null, "sparkle flakes drive metalness")


func test_materials_shared_in_high_and_fresh_in_normal() -> void:
	assert_true(Materials.hardware("chrome") == Materials.hardware("chrome"), "High shares one chrome")
	Detail.set_level("normal")
	assert_false(Materials.hardware("chrome") == Materials.hardware("chrome"), "Normal makes a new one each call")


func test_maps_generate_fast() -> void:
	var best := INF
	for run in 3:
		SurfaceMaps.clear_cache()
		var t0 := Time.get_ticks_usec()
		SurfaceMaps.generate_all()
		best = minf(best, (Time.get_ticks_usec() - t0) / 1000.0)
	assert_true(SurfaceMaps.is_ready())
	assert_true(best <= 1500.0, "maps took %.0f ms (budget 1500)" % best)
	for n in SurfaceMaps.NAMES:
		var t := SurfaceMaps.get_map(n)
		assert_true(t != null, n)
		if t == null:
			continue
		assert_true(t.get_width() <= 512 and t.get_height() <= 512, "%s is %dx%d" % [n, t.get_width(), t.get_height()])
		if n.ends_with("_normal"):
			var img := t.get_image()
			var blue := 0.0
			for y in range(0, img.get_height(), maxi(1, img.get_height() / 16)):
				for x in range(0, img.get_width(), maxi(1, img.get_width() / 16)):
					blue += img.get_pixel(x, y).b
			var samples := ceili(img.get_height() / float(maxi(1, img.get_height() / 16))) * ceili(img.get_width() / float(maxi(1, img.get_width() / 16)))
			assert_true(blue / samples > 0.7, "%s mostly faces outward (blue %.2f)" % [n, blue / samples])


func test_normal_mapped_meshes_have_tangents() -> void:
	for t in PartRegistry.all():
		for set in KitStats.param_sets(t):
			var root := KitStats.build_piece(t, set[1])
			for mi in root.find_children("*", "MeshInstance3D", true, false):
				var m := mi as MeshInstance3D
				if m.mesh == null:
					continue
				for s in m.mesh.get_surface_count():
					var mat := m.material_override if m.material_override != null else m.mesh.surface_get_material(s)
					if mat is StandardMaterial3D and (mat as StandardMaterial3D).normal_enabled:
						assert_true(_real_tangents(m.mesh, s), "%s (%s) %s has tangents" % [t.id, set[0], m.name])
			root.free()


## True when a surface has tangents at right angles to its normals (an
## ArrayMesh reports the tangent flag even when it was given none).
func _real_tangents(mesh: Mesh, s: int) -> bool:
	if mesh is ArrayMesh and not ((mesh as ArrayMesh).surface_get_format(s) & Mesh.ARRAY_FORMAT_TANGENT):
		return false
	var a := mesh.surface_get_arrays(s)
	var tans = a[Mesh.ARRAY_TANGENT]
	var norms: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	if tans == null or (tans as PackedFloat32Array).size() != norms.size() * 4:
		return false
	var good := 0
	var step := maxi(1, norms.size() / 50)
	var seen := 0
	for i in range(0, norms.size(), step):
		var tv := Vector3(tans[i * 4], tans[i * 4 + 1], tans[i * 4 + 2])
		seen += 1
		if tv.length() > 0.5 and absf(tv.normalized().dot(norms[i])) < 0.1:
			good += 1
	return good >= seen * 0.9


## Every material override under root, unmerged.
func _materials_of(type_id: String) -> Array:
	var t := PartRegistry.get_type(type_id)
	var root := t.build(t.defaults())
	var out := []
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		if (mi as MeshInstance3D).material_override != null:
			out.append((mi as MeshInstance3D).material_override)
	root.free()
	return out


func test_inline_surfaces_follow_what_they_are() -> void:
	var p := {"color": "#3366cc"}
	assert_true(DrumCommon.shell_material("brass", p) == Pbr.surface("brass"), "brass shell is Pbr brass")
	var acrylic: StandardMaterial3D = DrumCommon.shell_material("acrylic", p)
	assert_true(acrylic.metallic == 0.0 and acrylic.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA and acrylic.roughness <= 0.1, "acrylic is clear plastic")
	assert_true(_materials_of("timpani").has(Pbr.surface("copper")), "timpani bowl is Pbr copper")
	var rug := _materials_of("drum_rug")
	assert_true(rug.size() > 0)
	for m in rug:
		assert_true(m.roughness >= 0.9 and m.normal_enabled, "rug is carpet")
	var painted := 0
	for m in _materials_of("cowbell"):
		if m.cull_mode == BaseMaterial3D.CULL_DISABLED:
			painted += 1
			assert_eq(m.metallic, 0.0, "a cowbell is painted, not bare metal")
			assert_false(m == Pbr.surface("painted", Color(0.05, 0.05, 0.05)), "changed on a copy, not the shared paint")
	assert_eq(painted, 1, "one open-mouthed body")


func test_stage_leaves_shared_materials_alone() -> void:
	var wood := Pbr.drum("wood_dark", Color(0.3, 0.2, 0.12))
	var rough := wood.roughness
	var scale := wood.uv1_scale
	var sv := StageView.new()
	sv.apply({"mode": "stage"})
	assert_eq(wood.roughness, rough, "dark wood drums keep their roughness")
	assert_eq(wood.uv1_scale, scale, "and their texture scale")
	sv.free()


## Spec §8.3 finish table: Dark has no lathe grooves and heavy hammer marks,
## heavier than Raw's, so it is not a darker Traditional.
func test_dark_cymbal_is_hammered_not_lathed() -> void:
	Pbr._cache.clear()  # materials made before an earlier test cleared the maps
	var dark := Materials.cymbal("dark")
	var raw := Materials.cymbal("raw")
	assert_true(dark.normal_texture == SurfaceMaps.get_map("hammer_normal"), "dark cymbal shows hammer marks, not lathe grooves")
	assert_true(dark.normal_scale > raw.normal_scale, "dark hammering is heavier than raw: %.2f vs %.2f" % [dark.normal_scale, raw.normal_scale])
	assert_true(absf(dark.anisotropy) <= absf(Materials.cymbal("traditional").anisotropy) * 0.5, "no lathe-groove shine on dark: %.2f" % dark.anisotropy)


## Every colour a drummer tries makes a material; the cache keeps a bounded
## number of them, and still hands back the same one for a colour in use.
func test_material_cache_stays_bounded() -> void:
	for i in Pbr.CACHE_MAX + 50:
		Pbr.drum("gloss", Color8(i % 256, i / 256, 7))
	assert_true(Pbr._cache.size() <= Pbr.CACHE_MAX, "%d cached" % Pbr._cache.size())
	var red := Color(0.8, 0.1, 0.1)
	assert_true(Pbr.drum("gloss", red) == Pbr.drum("gloss", red), "same material for the same colour")
