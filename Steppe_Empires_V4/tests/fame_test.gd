extends SceneTree
const Fame = preload("res://scripts/fame.gd")
var failed := false
func _initialize() -> void:
	_run()
func _run() -> void:
	_expect(Fame.add_field_victory(0.0) == 5.0, "field +5")
	_expect(Fame.add_city_capture(0.0) == 10.0, "city +10")
	_expect(Fame.add_hunt(1.0) == 9.0, "hunt +8")
	_expect(Fame.pick_epithet(60.0, 0.0, 0, 0) == "bloody", "bloody from fear")
	_expect(Fame.pick_epithet(0.0, 60.0, 0, 0) == "just", "just from respect")
	_expect(Fame.pick_epithet(0.0, 0.0, 25, 0) == "scourge", "scourge from cav wins")
	_expect(Fame.pick_epithet(0.0, 0.0, 0, 3) == "patron", "patron from quarters")
	_expect(is_equal_approx(Fame.damage_opening_bonus("bloody", 2.0), 1.10), "bloody opening")
	_expect(is_equal_approx(Fame.damage_opening_bonus("bloody", 9.0), 1.0), "bloody after 5s")
	_expect(is_equal_approx(Fame.loyalty_growth_multiplier("just"), 1.15), "just loyalty")
	_expect(is_equal_approx(Fame.cavalry_speed_bonus("scourge"), 1.08), "scourge speed")
	_expect(is_equal_approx(Fame.market_gold_bonus("patron"), 1.15), "patron market")
	_expect(Fame.respect_cap("bloody") == 20.0 and Fame.fear_cap("just") == 20.0, "caps")
	if failed:
		print("FAME TESTS FAILED"); quit(1)
	else:
		print("FAME TESTS PASSED"); quit(0)
func _expect(c: bool, m: String) -> void:
	if not c:
		failed = true
		push_error("FAME TEST FAILED: " + m)
