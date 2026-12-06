extends SceneTree
const Ambush = preload("res://scripts/ambush.gd")
var failed := false
func _initialize() -> void:
	_run()
func _run() -> void:
	_expect(not Ambush.feature_enabled({}), "off by default")
	_expect(Ambush.is_ambush_terrain("forest") and Ambush.is_ambush_terrain("mountain"), "terrain tags")
	var t := Ambush.update_hidden_timer(0.0, false, true, 3.0)
	_expect(t == 3.0, "accumulate while still")
	_expect(not Ambush.is_ready(t), "not ready before 5s")
	t = Ambush.update_hidden_timer(t, false, true, 2.5)
	_expect(Ambush.is_ready(t), "ready after 5s")
	_expect(Ambush.update_hidden_timer(5.0, true, true, 1.0) == 0.0, "movement breaks hide")
	_expect(is_equal_approx(Ambush.strike_multiplier("spear", false, true), 1.5), "base ambush mult")
	_expect(is_equal_approx(Ambush.strike_multiplier("jigit", true, true), 1.7), "kyrgyz mountain ambush")
	_expect(is_equal_approx(Ambush.target_morale_penalty(true), 15.0), "morale shock")
	if failed:
		print("AMBUSH TESTS FAILED"); quit(1)
	else:
		print("AMBUSH TESTS PASSED"); quit(0)
func _expect(c: bool, m: String) -> void:
	if not c:
		failed = true
		push_error("AMBUSH TEST FAILED: " + m)
