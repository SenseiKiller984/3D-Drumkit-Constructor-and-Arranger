extends TestCase

func test_autosave_on_pause() -> void:
	var a := Autosave.new()
	a.path = "user://pause-test.drumkit.json"
	Engine.get_main_loop().root.add_child(a)
	a.attach(KitStore.new(StarterKits.build("Rock 5-piece")))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(a.path))
	a.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	assert_true(FileAccess.file_exists(a.path), "saved when the app goes to the background")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(a.path))
	a.queue_free()
