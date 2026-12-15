extends TestCase
## Tiny parts fade only beyond the whole-kit views (spec §8.7): no camera
## preset loses them for any starter kit, in the smallest window, a usual one
## and a tall one. A mesh built while the camera is already there hides at
## its range end minus its margin, so that is the distance that counts.

## 3D view sizes: the app's minimum window (1280×720), 1600×900, 1280×1024.
const VIEW_SIZES := [Vector2i(720, 648), Vector2i(1040, 828), Vector2i(720, 952)]


func before_each() -> void:
	Detail.set_level("high")


func _tiny_meshes(n: Node, out: Array[MeshInstance3D]) -> void:
	if n is MeshInstance3D and n.get_meta("detail_tiny", false):
		out.append(n)
	for c in n.get_children():
		_tiny_meshes(c, out)


func test_camera_presets_never_lose_tiny_parts() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var worst := -INF
	var worst_at := ""
	var counted := 0
	for kit in StarterKits.names():
		var store := KitStore.new(StarterKits.build(kit))
		var body := BodyDims.for_kit(store.doc, KitWorld.compute(store.doc))
		var eye: Vector3 = body["eye"] if not body.is_empty() else Vector3(0, 1.25, 0.35)
		for size in VIEW_SIZES:
			var vp := SubViewport.new()
			vp.size = size
			tree.root.add_child(vp)
			var view := KitView.new()
			vp.add_child(view)
			view.bind(store)
			var rig := CameraRig.new()
			vp.add_child(rig)
			var tiny: Array[MeshInstance3D] = []
			_tiny_meshes(view, tiny)
			for preset in CameraRig.PRESETS:
				var box := view.items_box()
				if preset == "top":
					box = box.grow(DimensionLines.MARGIN)
				rig.apply_preset(preset, box, eye, true)
				var cam := rig.camera().global_position
				for mi in tiny:
					var hide_at := mi.visibility_range_end - mi.visibility_range_end_margin
					var d := cam.distance_to(mi.global_transform * mi.mesh.get_aabb().get_center())
					counted += 1
					if d - hide_at > worst:
						worst = d - hide_at
						worst_at = "%s, %s view, %dx%d: %.2f m (hides at %.2f m)" % [kit, preset, size.x, size.y, d, hide_at]
			vp.free()
	assert_true(counted > 500, "tiny meshes measured: %d" % counted)
	assert_true(worst <= -1.0, "tiny parts lost or within 1 m of fading at " + worst_at)
