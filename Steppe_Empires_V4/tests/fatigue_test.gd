extends SceneTree
const F = preload("res://scripts/fatigue.gd")
var failed := false
func _initialize() -> void:
	_run()
func _run() -> void:
	_expect(is_equal_approx(F.on_march(0.0, 10.0), 1.0), "march 10s")
	_expect(is_equal_approx(F.on_combat(0.0), 5.0), "combat")
	_expect(F.is_high(61.0), "high")
	_expect(not F.is_high(60.0), "edge")
	_expect(is_equal_approx(F.damage_multiplier(70.0), 0.85), "dmg")
	_expect(is_equal_approx(F.morale_penalty(70.0), 10.0), "morale")
	_expect(is_equal_approx(F.rest_in_city(20.0, 2.0), 10.0), "rest")
	_expect(is_equal_approx(F.on_winter_combat_no_food(0.0, true, false), 10.0), "winter")
	if failed:
		print("FATIGUE TESTS FAILED"); quit(1)
	else:
		print("FATIGUE TESTS PASSED"); quit(0)
func _expect(c: bool, m: String) -> void:
	if not c:
		failed = true
		push_error("FATIGUE TEST FAILED: " + m)
