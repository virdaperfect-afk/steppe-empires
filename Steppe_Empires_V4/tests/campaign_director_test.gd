extends SceneTree
## Regression tests for campaign objectives and seasonal world events (Role E).

const Director = preload("res://scripts/campaign_director.gd")
var failed := false

func _initialize() -> void:
	_run_tests()

func _run_tests() -> void:
	_test_scenario_briefs()
	_test_objective_validation()
	_test_objective_progress()
	_test_campaign_completion()
	_test_season_events()
	_test_event_modifiers()
	if failed:
		print("CAMPAIGN DIRECTOR TESTS FAILED")
		quit(1)
		return
	print("CAMPAIGN DIRECTOR TESTS PASSED")
	quit(0)

func _expect(condition: bool, message: String) -> void:
	if not condition:
		failed = true
		push_error("CAMPAIGN DIRECTOR TEST FAILED: " + message)

func _test_scenario_briefs() -> void:
	var bukhara := Director.scenario_definition("bukhara_siege")
	_expect(str(bukhara.get("title", "")) == "Осада Бухары", "Bukhara siege brief must be available.")
	_expect((bukhara.get("objectives", []) as Array).size() == 3, "Bukhara scenario must define three objectives.")
	_expect(int(bukhara.get("rewards", {}).get("gold", 0)) == 250, "Scenario rewards must be explicit.")
	var unknown := Director.scenario_definition("missing_scenario")
	_expect(unknown.is_empty(), "Unknown scenario must return an empty definition.")
	bukhara["title"] = "Изменено"
	_expect(str(Director.scenario_definition("bukhara_siege").get("title", "")) == "Осада Бухары", "Scenario results must be deep copies.")

func _test_objective_validation() -> void:
	_expect(Director.create_objective("stockpile", 500).size() > 0, "Known objective must be created.")
	_expect(Director.create_objective("unknown", 10).is_empty(), "Unknown objective must be rejected.")
	_expect(Director.create_objective("survive", 0).is_empty(), "Non-positive target must be rejected.")

func _test_objective_progress() -> void:
	var objective := Director.create_objective("stockpile", 500, "Запасы")
	var partial := Director.objective_progress(objective, {"resources": {"food": 100, "wood": 150, "gold": 50}})
	_expect(int(partial["progress"]) == 300 and not bool(partial["completed"]), "Stockpile progress must sum all resource types.")
	var done := Director.objective_progress(objective, {"resources": {"food": 300, "wood": 150, "gold": 100}})
	_expect(int(done["progress"]) == 500 and bool(done["completed"]), "Stockpile objective must cap at target and complete.")
	var buildings := Director.objective_progress(Director.create_objective("own_buildings", 3), {"friendly_completed_buildings": 2})
	_expect(int(buildings["progress"]) == 2, "Building objective must count completed friendly buildings only.")

func _test_campaign_completion() -> void:
	var objectives: Array[Dictionary] = [
		Director.create_objective("defeat_units", 5),
		Director.create_objective("survive", 600)
	]
	var partial := Director.evaluate_campaign(objectives, {"enemy_units_defeated": 5, "elapsed_seconds": 300})
	_expect(not bool(partial["victory"]) and int(partial["completed_count"]) == 1, "Campaign must remain active until every objective completes.")
	var complete := Director.evaluate_campaign(objectives, {"enemy_units_defeated": 8, "elapsed_seconds": 900})
	_expect(bool(complete["victory"]) and int(complete["completed_count"]) == 2, "Campaign victory requires all objectives.")

func _test_season_events() -> void:
	var first := Director.world_event_for_season("Осень", 3, 1)
	var repeat := Director.world_event_for_season("Осень", 3, 1)
	_expect(not first.is_empty() and first["id"] == repeat["id"], "Same season/year/cycle must produce deterministic event.")
	_expect(Director.world_event_for_season("Не сезон", 1, 0).is_empty(), "Unknown season must return no event.")
	_expect(int(first["year"]) == 3 and str(first["season"]) == "Осень", "Event must preserve campaign date.")

func _test_event_modifiers() -> void:
	var harvest := {"food_modifier": 1.3, "cavalry_modifier": 1.0}
	_expect(Director.apply_event_to_food(100, harvest) == 130, "Harvest event must increase food yield.")
	_expect(is_equal_approx(Director.apply_event_to_cavalry_speed(10.0, {"cavalry_modifier": 0.9}), 9.0), "Event must modify cavalry speed.")
	_expect(Director.apply_event_to_food(-10, harvest) == 0, "Negative base food must not create negative yield.")
