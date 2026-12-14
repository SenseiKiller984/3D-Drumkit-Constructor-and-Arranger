class_name TestCase
extends RefCounted
## Base class for unit tests. Test methods are named test_* and use the asserts below.

var _failures: Array[String] = []


func fail(msg: String) -> void:
	_failures.append(msg)


func assert_eq(actual: Variant, expected: Variant, msg: String = "") -> void:
	if typeof(actual) != typeof(expected) and not (_is_num(actual) and _is_num(expected)):
		fail("expected %s, got %s (%s vs %s) %s" % [var_to_str(expected), var_to_str(actual), type_string(typeof(expected)), type_string(typeof(actual)), msg])
	elif not (actual == expected):
		fail("expected %s, got %s %s" % [var_to_str(expected), var_to_str(actual), msg])


func assert_true(cond: bool, msg: String = "") -> void:
	if not cond:
		fail("expected true %s" % msg)


func assert_false(cond: bool, msg: String = "") -> void:
	if cond:
		fail("expected false %s" % msg)


func assert_near(actual: float, expected: float, eps: float = 1e-4, msg: String = "") -> void:
	if absf(actual - expected) > eps:
		fail("expected %s ± %s, got %s %s" % [expected, eps, actual, msg])


func assert_vec_near(actual: Vector3, expected: Vector3, eps: float = 1e-4, msg: String = "") -> void:
	if actual.distance_to(expected) > eps:
		fail("expected %s ± %s, got %s %s" % [expected, eps, actual, msg])


func assert_has(container: Variant, value: Variant, msg: String = "") -> void:
	for v in container:
		if typeof(v) == typeof(value) and v == value:
			return
	fail("expected %s to contain %s %s" % [var_to_str(container), var_to_str(value), msg])


func _is_num(v: Variant) -> bool:
	return typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT
