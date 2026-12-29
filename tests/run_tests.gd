extends SceneTree

var _passed := 0
var _failed := 0
var _current_test := ""


func _init() -> void:
	_run_all()
	print("")
	print("=== Dust & Gild Headless Test Suite ===")
	print("Passed: %d | Failed: %d" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _run_test(test_name: String, fn: Callable) -> void:
	_current_test = test_name
	var before_fail := _failed
	fn.call()
	if _failed == before_fail:
		print("  [PASS] %s" % test_name)


func assert_true(cond: bool, msg: String = "") -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		printerr("  [FAIL] %s: %s" % [_current_test, msg if msg != "" else "expected true"])


func assert_eq(actual: Variant, expected: Variant, msg: String = "") -> void:
	if actual == expected:
		_passed += 1
	else:
		_failed += 1
		printerr("  [FAIL] %s: expected %s, got %s (%s)" % [_current_test, str(expected), str(actual), msg])


func assert_approx(actual: float, expected: float, eps: float = 0.001, msg: String = "") -> void:
	if absf(actual - expected) <= eps:
		_passed += 1
	else:
		_failed += 1
		printerr("  [FAIL] %s: expected ~%f, got %f (%s)" % [_current_test, expected, actual, msg])


func _run_all() -> void:
	_run_test("harness_smoke", func() -> void:
		assert_true(true, "smoke")
		assert_eq(2 + 2, 4, "math")
	)
