extends SceneTree
## Headless test runner: godot --headless --path . -s res://tests/run_tests.gd -- [filter]
## Runs every test_* method of every res://tests/unit/test_*.gd file. Any engine or
## script error logged while a test runs fails that test.

const FIXTURES := "res://tests/fixtures/fixture_types.gd"


class ErrorCatcher:
	extends Logger
	var errors: Array[String] = []
	var mutex := Mutex.new()

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _script_backtrace: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_WARNING:
			return
		mutex.lock()
		errors.append("%s (%s:%d %s) %s" % [rationale if rationale != "" else code, file.get_file(), line, function, code if rationale != "" else ""])
		mutex.unlock()

	func _log_message(_message: String, _error: bool) -> void:
		pass

	func take() -> Array[String]:
		mutex.lock()
		var out := errors.duplicate()
		errors.clear()
		mutex.unlock()
		return out


var _ran := false


## Tests run on the first frame, once the scene root is inside the tree (nodes
## a test adds to the root, such as cameras in a viewport, then work).
func _process(_delta: float) -> bool:
	if not _ran:
		_ran = true
		_run()
	return false


func _run() -> void:
	var filter := ""
	for a in OS.get_cmdline_user_args():
		filter = a
	var catcher := ErrorCatcher.new()
	OS.add_logger(catcher)
	var total := 0
	var failed := 0
	var report: Array[String] = []
	for path in _test_files("res://tests/unit"):
		if filter != "" and not path.get_file().contains(filter):
			continue
		_reset_registry()
		catcher.take()
		var script: GDScript = load(path)
		if script == null or not script.can_instantiate():
			failed += 1
			total += 1
			var errs := catcher.take()
			report.append("%s — could not load: %s" % [path.get_file(), " | ".join(errs.slice(0, 3))])
			continue
		for m in script.get_script_method_list():
			var name: String = m["name"]
			if not name.begins_with("test_"):
				continue
			total += 1
			var inst: TestCase = script.new()
			catcher.take()
			Detail.set_level(Detail.NORMAL)
			if inst.has_method("before_each"):
				inst.call("before_each")
			inst.call(name)
			var problems: Array[String] = inst._failures.duplicate()
			problems.append_array(catcher.take())
			if problems.size() > 0:
				failed += 1
				for p in problems:
					report.append("%s::%s — %s" % [path.get_file(), name, p])
	OS.remove_logger(catcher)
	for line in report:
		print("  FAIL " + line)
	if failed == 0:
		print("ALL TESTS PASSED (%d)" % total)
	else:
		print("FAILED %d of %d" % [failed, total])
	quit(1 if failed > 0 else 0)


func _reset_registry() -> void:
	var reg = load("res://src/core/part_registry.gd") if ResourceLoader.exists("res://src/core/part_registry.gd") else null
	if reg != null:
		reg.clear()
	Catalog.register_all()
	if ResourceLoader.exists(FIXTURES):
		load(FIXTURES).register()


func _test_files(dir_path: String) -> Array[String]:
	var out: Array[String] = []
	for f in DirAccess.get_files_at(dir_path):
		if f.begins_with("test_") and f.ends_with(".gd"):
			out.append(dir_path.path_join(f))
	out.sort()
	return out
