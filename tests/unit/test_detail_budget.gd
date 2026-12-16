extends TestCase
## "Smooth on a laptop", measured: draw calls, triangles and rebuild times in High detail.

const NORMAL_MESHES := {"Jazz 4-piece": 358, "Rock 5-piece": 452, "Fusion": 653, "Metal double-kick": 769, "Hybrid": 520}
const MAX_TRIANGLES := 1000000


func before_each() -> void:
	Detail.set_level("high")


func test_high_kits_within_draw_call_budget() -> void:
	for kit in NORMAL_MESHES:
		var roots := KitStats.build_kit(kit)
		var n := KitStats.surface_count(roots)
		assert_true(n <= NORMAL_MESHES[kit], "%s draws %d surfaces (budget %d)" % [kit, n, NORMAL_MESHES[kit]])
		KitStats.free_all(roots)


func test_high_kits_within_triangle_budget() -> void:
	for kit in NORMAL_MESHES:
		var roots := KitStats.build_kit(kit)
		var n := KitStats.triangles(roots)
		assert_true(n <= MAX_TRIANGLES, "%s has %d triangles (budget %d)" % [kit, n, MAX_TRIANGLES])
		KitStats.free_all(roots)


## Build and merge: what KitView does at once for one edited High piece (its
## picking shapes follow a moment later, from the Normal model). Every part
## at its defaults, smallest and largest sizes: the most detailed piece too.
func test_high_piece_rebuild_is_fast() -> void:
	for t in PartRegistry.all():
		for set in KitStats.param_sets(t):
			var best := INF
			for run in 3:
				var t0 := Time.get_ticks_usec()
				var n := KitStats.build_piece(t, set[1])
				best = minf(best, (Time.get_ticks_usec() - t0) / 1000.0)
				n.free()
			assert_true(best <= 50.0, "%s (%s) rebuild %.1f ms (budget 50)" % [t.id, set[0], best])


func test_high_switch_is_fast() -> void:
	var s := KitStore.new(StarterKits.build("Metal double-kick"))
	Detail.set_level("normal")
	var v := KitView.new()
	v.bind(s)
	var best := INF
	for run in 3:
		Detail.set_level("normal")
		v.rebuild_all()
		var t0 := Time.get_ticks_usec()
		Detail.set_level("high")
		v.rebuild_all()
		best = minf(best, (Time.get_ticks_usec() - t0) / 1000.0)
	assert_true(best <= 3000.0, "switching the Metal kit took %.0f ms (budget 3000)" % best)
	v.free()


## The very first switch: texture maps, materials and shared parts are all
## made from nothing, as on a fresh launch.
func test_first_switch_with_textures_is_fast() -> void:
	var s := KitStore.new(StarterKits.build("Metal double-kick"))
	Detail.set_level("normal")
	var v := KitView.new()
	v.bind(s)
	var best := INF
	for run in 3:
		Detail.set_level("normal")
		v.rebuild_all()
		SurfaceMaps.clear_cache()
		Pbr._cache.clear()
		MeshKit._shared_meshes.clear()
		var t0 := Time.get_ticks_usec()
		SurfaceMaps.generate_all()
		Detail.set_level("high")
		v.rebuild_all()
		best = minf(best, (Time.get_ticks_usec() - t0) / 1000.0)
	assert_true(best <= 3000.0, "first switch of the Metal kit took %.0f ms (budget 3000)" % best)
	v.free()
