extends SceneTree
## Regression tests for the city construction / economy loop (Role B).

const Economy = preload("res://scripts/building_economy.gd")

var failed := false

func _initialize() -> void:
	_run_tests()

func _run_tests() -> void:
	_test_placement_rules()
	_test_construction_progress()
	_test_population_bonus()
	_test_damage_and_repair()
	_test_market_production()
	_test_full_loop()
	if failed:
		print("BUILDING ECONOMY TESTS FAILED")
		quit(1)
		return
	print("BUILDING ECONOMY TESTS PASSED")
	quit(0)

func _expect(condition: bool, message: String) -> void:
	if not condition:
		failed = true
		push_error("BUILDING ECONOMY TEST FAILED: " + message)

func _sample_defs() -> Dictionary:
	return {
		"house": {"name": "Дом", "hp": 350, "cost": [0, 80, 0], "build_time": 18},
		"barracks": {"name": "Казарма", "hp": 550, "cost": [0, 150, 0], "build_time": 24},
		"market": {"name": "Торговый двор", "hp": 500, "cost": [100, 160, 80], "build_time": 30},
		"palace": {"name": "Дворец", "hp": 1400, "cost": [0, 0, 0], "build_time": 0}
	}

func _test_placement_rules() -> void:
	var aul := Vector2(560, 2920)
	var buildings: Array = [{"pos": Vector2(700, 2920)}]
	var ok := Economy.can_place("house", Vector2(900, 2920), buildings, aul)
	_expect(bool(ok["ok"]), "Free tile near aul must be placeable.")
	var occupied := Economy.can_place("house", Vector2(700, 2920), buildings, aul)
	_expect(not bool(occupied["ok"]), "Occupied tile must be rejected.")
	var far := Economy.can_place("house", Vector2(3000, 1000), buildings, aul)
	_expect(not bool(far["ok"]), "Far outside territory must be rejected.")
	_expect(not Economy.is_constructible("palace", _sample_defs()), "Palace must not be player-constructible.")

func _test_construction_progress() -> void:
	var defs := _sample_defs()
	var building := Economy.start_construction("house", Vector2(800, 2920), false, defs, 7)
	_expect(not bool(building["completed"]) and float(building["progress"]) == 0.0, "New foundation starts incomplete.")
	var after := Economy.advance_construction(building, 9.0, true)
	_expect(float(after["progress"]) > 0.4 and float(after["progress"]) < 0.6, "Half build_time with worker must reach ~50%.")
	var idle := Economy.advance_construction(building, 9.0, false)
	_expect(is_equal_approx(float(idle["progress"]), 0.0), "No progress without a worker present.")
	var done := Economy.advance_construction(building, 20.0, true)
	_expect(bool(done["completed"]) and is_equal_approx(float(done["hp"]), 350.0), "Full build_time must complete the house at full HP.")

func _test_population_bonus() -> void:
	_expect(Economy.population_limit_bonus("house", true, false) == 10, "Completed player house must add +10 population limit.")
	_expect(Economy.population_limit_bonus("house", false, false) == 0, "Incomplete house must not raise limit.")
	_expect(Economy.population_limit_bonus("barracks", true, false) == 0, "Barracks must not raise population limit.")

func _test_damage_and_repair() -> void:
	var defs := _sample_defs()
	var building := Economy.start_construction("barracks", Vector2(900, 2920), false, defs, 3)
	building = Economy.advance_construction(building, 30.0, true)
	_expect(bool(building["completed"]), "Barracks must complete for repair test.")
	building = Economy.apply_damage(building, 200.0)
	_expect(Economy.can_repair(building), "Damaged completed building must be repairable.")
	var cost := Economy.repair_wood_cost(building, defs)
	_expect(cost >= 1, "Repair must cost at least 1 wood.")
	var repaired := Economy.apply_repair(building, 10.0, true)
	_expect(float(repaired["hp"]) > float(building["hp"]), "Repair with worker must restore HP over time.")
	var full := Economy.apply_repair(building, 100.0, true)
	_expect(is_equal_approx(float(full["hp"]), float(building["max_hp"])), "Enough repair time must restore full HP.")
	var no_worker := Economy.apply_repair(building, 10.0, false)
	_expect(is_equal_approx(float(no_worker["hp"]), float(building["hp"])), "Repair must not happen without a worker.")

func _test_market_production() -> void:
	var buildings: Array = [
		{"kind": "market", "completed": true, "enemy": false, "hp": 500.0},
		{"kind": "house", "completed": true, "enemy": false, "hp": 350.0}
	]
	var result: Dictionary = Economy.production_tick(buildings, 20.0, {})
	_expect(int(result["produced"]["gold"]) >= 1, "Completed market must produce gold over 20 seconds.")
	_expect(int(result["produced"]["food"]) == 0, "Market production must not invent food.")

func _test_full_loop() -> void:
	## place foundation → construct → operational → damage → repair
	var defs := _sample_defs()
	var aul := Vector2(560, 2920)
	var buildings: Array = []
	var place := Economy.can_place("market", Vector2(800, 3000), buildings, aul)
	_expect(bool(place["ok"]), "Full-loop: placement must succeed.")
	var foundation := Economy.start_construction("market", Vector2(800, 3000), false, defs, 11)
	buildings.append(foundation)
	var constructed := Economy.advance_construction(foundation, 35.0, true)
	_expect(bool(constructed["completed"]), "Full-loop: construction must finish.")
	buildings[0] = constructed
	var prod: Dictionary = Economy.production_tick(buildings, 15.0, {})
	_expect(int(prod["produced"]["gold"]) >= 1, "Full-loop: operational market must yield gold.")
	var damaged := Economy.apply_damage(constructed, 180.0)
	_expect(Economy.can_repair(damaged), "Full-loop: damaged market must be repairable.")
	var restored := Economy.apply_repair(damaged, 20.0, true)
	_expect(float(restored["hp"]) > float(damaged["hp"]), "Full-loop: repair must restore HP.")
