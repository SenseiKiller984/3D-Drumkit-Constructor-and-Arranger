extends TestCase

const URI := "content://com.android.externalstorage.documents/document/primary%3ADocuments%2Fmy%20kit.drumkit.json"

func test_uri_paths_are_not_files() -> void:
	assert_true(FilePaths.is_uri(URI))
	assert_false(FilePaths.is_uri("/home/me/kit.drumkit.json"))
	assert_false(FilePaths.is_uri("user://autosave.drumkit.json"))

func test_uri_paths_read_like_their_file() -> void:
	assert_eq(FilePaths.display_name(URI), "my kit.drumkit.json")
	assert_eq(FilePaths.display_name("content://x/document/1234"), "1234")
	assert_eq(FilePaths.display_name("/a/b/kit.drumkit.json"), "kit.drumkit.json")

func test_uri_paths_get_no_extension() -> void:
	assert_eq(FilePaths.with_extension(URI, ".png"), URI)
	assert_eq(FilePaths.with_extension("/a/shot", ".png"), "/a/shot.png")
	assert_eq(FileActions.with_extension(URI), URI)
	assert_eq(FileActions.with_extension("/a/kit"), "/a/kit.drumkit.json")

func test_writes_go_straight_to_the_file() -> void:
	var p := "user://file-paths-test.bin"
	assert_eq(FilePaths.write_bytes(p, PackedByteArray([1, 2, 3])), OK)
	assert_eq(FileAccess.get_file_as_bytes(p), PackedByteArray([1, 2, 3]))
	assert_eq(FilePaths.write_text(p, "hi"), OK)
	assert_eq(FileAccess.get_file_as_string(p), "hi")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(p))

func test_kit_saves_and_loads_unchanged() -> void:
	var p := "user://file-paths-kit.drumkit.json"
	var doc := StarterKits.build("Rock 5-piece")
	assert_eq(KitFile.save(p, doc), OK)
	assert_eq(KitFile.load_path(p)["doc"]["items"].size(), doc["items"].size())
	DirAccess.remove_absolute(ProjectSettings.globalize_path(p))

## Godot's FileDialog adds the filter's extension to a saved path that lacks
## it: a picker URI ending in a document id (Downloads, Drive) would break.
## On Android, saves pass no filter, so the picker's address comes back as is.
func test_android_saves_keep_the_picker_address() -> void:
	var was: bool = FileActions.android
	FileActions.android = true
	var save := FileActions.make_dialog(FileDialog.FILE_MODE_SAVE_FILE, "Save kit as", FileActions.FILTER)
	assert_true(save.filters.is_empty(), "no filter on an Android save")
	var open := FileActions.make_dialog(FileDialog.FILE_MODE_OPEN_FILE, "Open kit", FileActions.FILTER)
	assert_eq(open.filters, PackedStringArray([FileActions.FILTER]), "Open keeps its filter")
	FileActions.android = false
	var desk := FileActions.make_dialog(FileDialog.FILE_MODE_SAVE_FILE, "Save kit as", FileActions.FILTER)
	assert_eq(desk.filters, PackedStringArray([FileActions.FILTER]), "desktop saves keep theirs")
	FileActions.android = was
	save.free(); open.free(); desk.free()
