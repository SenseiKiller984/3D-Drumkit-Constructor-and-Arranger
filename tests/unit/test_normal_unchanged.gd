extends TestCase
## Normal mode must keep drawing exactly what it drew before High detail
## existed: these numbers were recorded from that code.

const GOLDEN := {  # kit: [meshes, triangles, material fingerprint]
	"Jazz 4-piece": [358, 88408, 2766438926],
	"Rock 5-piece": [452, 110720, 621771019],
	"Fusion": [653, 181672, 1915192851],
	"Metal double-kick": [769, 193168, 2120481022],
	"Hybrid": [520, 102096, 2082013727],
}


func test_normal_starter_kits_match_today() -> void:
	for kit in GOLDEN:
		var roots := KitStats.build_kit(kit)
		assert_eq(KitStats.mesh_count(roots), GOLDEN[kit][0], kit + " meshes")
		assert_eq(KitStats.triangles(roots), GOLDEN[kit][1], kit + " triangles")
		assert_eq(KitStats.material_fingerprint(roots), GOLDEN[kit][2], kit + " materials")
		KitStats.free_all(roots)
