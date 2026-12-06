extends SceneTree
const Fertility = preload("res://scripts/fertility.gd")
const Slaves = preload("res://scripts/slaves.gd")
var failed := false
func _initialize() -> void:
	_run()
func _run() -> void:
	_expect(is_equal_approx(Fertility.food_multiplier(80.0), 0.8), "food mult")
	_expect(is_equal_approx(Fertility.on_city_plundered(90.0), 82.0), "plunder -8")
	_expect(Fertility.on_war_minute(50.0) == 50.0, "floor 50")
	var irr := Fertility.start_irrigation(400, 200)
	_expect(bool(irr["accepted"]) and float(irr["timer"]) == 40.0, "start irrigation")
	var done := Fertility.tick_irrigation(1.0, 60.0, 2.0)
	_expect(bool(done["completed"]) and float(done["fertility"]) >= 75.0, "irrigation completes")
	_expect(Fertility.apply_irrigation_floor(55.0, true) == 70.0, "wonder floor")
	_expect(Slaves.from_plunder(0) == 10, "plunder slaves")
	_expect(is_equal_approx(Slaves.mine_gold_per_second(10), 2.0), "10 slaves = 2 gold/s")
	_expect(is_equal_approx(Slaves.loyalty_penalty(3), 0.01), "loyalty drag")
	var rel := Slaves.release_all(5, 10.0)
	_expect(bool(rel["accepted"]) and int(rel["slaves"]) == 0 and float(rel["respect"]) >= 15.0, "release")
	if failed:
		print("FERTILITY_SLAVES TESTS FAILED"); quit(1)
	else:
		print("FERTILITY_SLAVES TESTS PASSED"); quit(0)
func _expect(c: bool, m: String) -> void:
	if not c:
		failed = true
		push_error("FS TEST FAILED: " + m)
