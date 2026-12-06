extends SceneTree
## Regression tests for campaign objectives and seasonal world events (Role E).

const Director = preload("res://scripts/campaign_director.gd")
var failed := false

func _initialize() -> void:
	_run_tests()

func _run_tests() -> void:
	_test_scenario_briefs()
	_test_campaign_lifecycle_and_rewards()
	_test_campaign_progression()
	_test_pasture_and_migration()
	_test_subject_obedience()
	_test_migration_routes()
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

func _test_pasture_and_migration() -> void:
	_expect(Director.pasture_capacity("river_valley", 100.0, 1) > Director.pasture_capacity("desert", 100.0, 1), "River valleys must support more pasture than deserts.")
	_expect(Director.pasture_capacity("steppe", 100.0, 0) == 0.0, "Invalid domain size must return zero capacity.")
	_expect(Director.pasture_capacity("steppe", 100.0, 4) > Director.pasture_capacity("steppe", 100.0, 1), "Larger grazing domains must support more herd capacity.")
	var depleted := Director.update_pasture_fertility(50.0, 100, 0.2, 1.0, 10.0)
	_expect(is_equal_approx(depleted, 0.0), "Heavy grazing must deplete pasture fertility.")
	var recovering := Director.update_pasture_fertility(50.0, 0, 0.2, 2.0, 5.0)
	_expect(is_equal_approx(recovering, 60.0), "Unused pasture must recover fertility.")
	_expect(Director.should_migrate(10.0, 80, 50.0), "Low fertility must trigger migration readiness.")
	_expect(not Director.should_migrate(80.0, 80, 100.0), "Healthy pasture with enough capacity must not trigger migration.")
	_expect(Director.should_migrate(80.0, 120, 100.0), "A herd exceeding pasture capacity must trigger migration even when fertility is high.")

func _test_migration_routes() -> void:
	var easy := Director.migration_route_cost(100.0, ["grassland", "steppe"])
	var hard := Director.migration_route_cost(100.0, ["mountain", "desert"])
	_expect(hard > easy, "Mountain/desert routes must cost more than open steppe routes.")
	var candidates: Array[Dictionary] = [
		{"id": "blocked", "fertility": 100.0, "capacity": 200.0, "route_cost": 10.0, "occupied": true},
		{"id": "far", "fertility": 90.0, "capacity": 200.0, "route_cost": 900.0},
		{"id": "near", "fertility": 80.0, "capacity": 120.0, "route_cost": 100.0},
		{"id": "small", "fertility": 100.0, "capacity": 20.0, "route_cost": 10.0}
	]
	var destination := Director.choose_migration_destination(candidates, 80)
	_expect(str(destination.get("id", "")) == "near", "Migration must select the best reachable, unoccupied pasture with enough capacity.")
	_expect(Director.choose_migration_destination(candidates, 0).is_empty(), "Empty herds must not select migration destinations.")

func _test_subject_obedience() -> void:
	var loyal := Director.subject_obedience_score(80.0, 80.0, true)
	var disloyal := Director.subject_obedience_score(10.0, 5.0, false)
	_expect(Director.follows_migration(loyal), "Loyal subjects should follow migration.")
	_expect(not Director.follows_migration(disloyal), "Disloyal subjects should remain behind.")
	_expect(Director.subject_obedience_score(100.0, 100.0, true, 100.0) <= 100.0, "Obedience score must be capped.")

func _test_campaign_progression() -> void:
	var progression := Director.create_campaign_progression()
	_expect(Director.is_scenario_unlocked("bukhara_siege"), "The opening Bukhara scenario must be unlocked.")
	_expect(not Director.is_scenario_unlocked("silk_road_caravan"), "Caravan scenario must require Bukhara victory.")
	_expect(Director.create_campaign_state("silk_road_caravan", progression).is_empty(), "Locked scenarios must not start.")
	var failed_campaign := {"scenario_id": "bukhara_siege", "victory": false}
	var unchanged := Director.complete_campaign_scenario(progression, failed_campaign)
	_expect(not Director.is_scenario_unlocked("silk_road_caravan", _string_array_for_test(unchanged.get("completed_scenarios", []))), "Defeat must not unlock the next scenario.")
	var victory := {"scenario_id": "bukhara_siege", "victory": true}
	progression = Director.complete_campaign_scenario(progression, victory)
	_expect(Director.is_scenario_unlocked("silk_road_caravan", _string_array_for_test(progression.get("completed_scenarios", []))), "Bukhara victory must unlock the Silk Road caravan.")
	_expect(not Director.is_scenario_unlocked("steppe_alliance", _string_array_for_test(progression.get("completed_scenarios", []))), "Steppe alliance must remain locked until caravan victory.")
	var caravan := Director.create_campaign_state("silk_road_caravan", progression)
	_expect(not caravan.is_empty(), "Unlocked caravan scenario must start.")
	progression = Director.complete_campaign_scenario(progression, {"scenario_id": "silk_road_caravan", "victory": true})
	_expect(Director.is_scenario_unlocked("steppe_alliance", _string_array_for_test(progression.get("completed_scenarios", []))), "Caravan victory must unlock the steppe alliance.")
	var repeated := Director.complete_campaign_scenario(progression, victory)
	_expect((repeated.get("completed_scenarios", []) as Array).size() == 2, "Repeated victories must not duplicate completed scenarios.")

func _string_array_for_test(values: Array) -> Array[String]:
	var result: Array[String] = []
	for value in values:
		result.append(str(value))
	return result

func _test_campaign_lifecycle_and_rewards() -> void:
	var state := Director.create_campaign_state("steppe_alliance")
	_expect(not state.is_empty() and not bool(state.get("victory", true)), "Known scenario must create an active campaign state.")
	var partial := Director.advance_campaign_state(state, {"resources": {"food": 200, "wood": 100, "gold": 100}, "tribe_alliances": 1})
	_expect(not bool(partial.get("victory", false)), "Alliance campaign must remain active with only one allied tribe.")
	var complete := Director.advance_campaign_state(partial, {"resources": {"food": 200, "wood": 150, "gold": 100}, "tribe_alliances": 2, "elapsed_seconds": 50})
	_expect(bool(complete.get("victory", false)), "Campaign must complete when every objective is fulfilled.")
	var claim := Director.claim_campaign_rewards(complete)
	_expect(bool(claim.state.get("rewards_claimed", false)), "Victory rewards must be marked claimed.")
	_expect(int(claim.rewards.get("gold", 0)) == 120, "Claim must return the scenario's configured reward.")
	var second_claim := Director.claim_campaign_rewards(claim.state)
	_expect(second_claim.rewards.is_empty(), "Campaign rewards must not be claimable twice.")
	_expect(Director.create_campaign_state("not_a_scenario").is_empty(), "Unknown scenario must not create campaign state.")

func _test_scenario_briefs() -> void:
	var bukhara := Director.scenario_definition("bukhara_siege")
	_expect(str(bukhara.get("title", "")) == "Осада Бухары", "Bukhara siege brief must be available.")
	_expect((bukhara.get("objectives", []) as Array).size() == 4, "Bukhara scenario must include supply, army, camp and city-capture objectives.")
	var caravan := Director.scenario_definition("silk_road_caravan")
	_expect(str(caravan.get("objectives", [])[0].get("kind", "")) == "complete_caravans", "Caravan chapter must require an actually returned caravan.")
	var alliance := Director.scenario_definition("steppe_alliance")
	_expect(str(alliance.get("objectives", [])[0].get("kind", "")) == "tribe_alliances", "Alliance chapter must count real tribal alliances.")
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
	var caravan := Director.objective_progress(Director.create_objective("complete_caravans", 1), {"completed_caravans": 1})
	_expect(bool(caravan["completed"]), "Caravan objective must complete only from a returned-caravan snapshot.")
	var alliances := Director.objective_progress(Director.create_objective("tribe_alliances", 2), {"tribe_alliances": 1})
	_expect(int(alliances["progress"]) == 1 and not bool(alliances["completed"]), "Alliance objective must count actual allied tribes.")
	var city := Director.objective_progress(Director.create_objective("capture_city", 1), {"city_captured": true})
	_expect(bool(city["completed"]), "City objective must require the city-captured state.")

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
