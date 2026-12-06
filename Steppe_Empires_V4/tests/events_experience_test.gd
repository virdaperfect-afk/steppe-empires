extends SceneTree
const XP = preload("res://scripts/experience.gd")
const Events = preload("res://scripts/internal_events.gd")
var failed := false
func _initialize() -> void:
	_run()
func _run() -> void:
	_expect(XP.level_from_kills(0) == 0, "lvl0")
	_expect(XP.level_from_kills(4) == 1, "lvl1")
	_expect(XP.level_from_kills(8) == 2, "lvl2")
	_expect(XP.level_from_kills(12) == 3, "lvl3")
	_expect(XP.level_from_kills(100) == 3, "cap")
	_expect(is_equal_approx(XP.damage_multiplier(3), 1.15), "dmg3")
	_expect(is_equal_approx(XP.hp_multiplier(3), 1.10), "hp3")
	_expect(is_equal_approx(XP.morale_loss_multiplier(3), 0.75), "morale3")
	var k: Dictionary = XP.register_kill(3)
	_expect(int(k["kills"]) == 4 and int(k["level"]) == 1, "register")
	_expect(Events.should_roll(90.0, true), "interval")
	_expect(not Events.should_roll(10.0, true), "too soon")
	var e: Dictionary = Events.pick(0)
	_expect(e.has("id") and e.has("choices"), "pick")
	var drought: Dictionary = Events.resolve("drought", "spend_food", {"food": 200})
	_expect(bool(drought["accepted"]) and int(drought["food"]) == 50, "drought pay")
	var trib: Dictionary = Events.resolve("tribute_demand", "war", {"gold": 0})
	_expect(bool(trib["war"]), "tribute war")
	var locust: Dictionary = Events.resolve("locust", "lose_half_food", {"food": 100})
	_expect(int(locust["food"]) == 50, "locust half")
	if failed:
		print("EVENTS_EXPERIENCE TESTS FAILED"); quit(1)
	else:
		print("EVENTS_EXPERIENCE TESTS PASSED"); quit(0)
func _expect(c: bool, m: String) -> void:
	if not c:
		failed = true
		push_error("EE TEST FAILED: " + m)
