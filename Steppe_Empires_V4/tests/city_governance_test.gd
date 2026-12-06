extends SceneTree

const Governance = preload("res://scripts/city_governance.gd")
var failed := false


func _initialize() -> void:
    _run_tests()


func _run_tests() -> void:
    _test_loyalty_clamping_and_rates()
    _test_fractional_loyalty_accumulation()
    _test_production_thresholds()
    _test_production_yield_and_remainders()
    _test_production_updates_city_and_treasury()
    _test_rebellion_thresholds()
    _test_surrender_conditions()
    _test_surrender_outcomes()
    _test_unconditional_surrender_terms()
    _test_governor_assignment()
    if failed:
        quit(1)
        return
    print("CITY GOVERNANCE TESTS PASSED")
    quit(0)


func _expect(condition: bool, message: String) -> void:
    if not condition:
        failed = true
        push_error("CITY GOVERNANCE TEST FAILED: " + message)


func _test_loyalty_clamping_and_rates() -> void:
    var city := {"loyalty": 99.99, "food": 100, "garrison_strength": 200, "recommended_garrison": 150, "governor_type": "just", "mosque_intact": true}
    var advanced: Dictionary = Governance.advance_loyalty(city, 50.0, 10.0)
    _expect(int(advanced["loyalty"]) == 100, "Loyalty must clamp at 100.")
    _expect(int(city["loyalty"]) == 99, "Advancing loyalty must not mutate the source city.")
    var starving := {"loyalty": 50, "food": 0, "garrison_strength": 0, "recommended_garrison": 150}
    _expect(Governance.loyalty_delta(starving) < -0.02, "Starvation and a critically weak garrison must reduce loyalty.")


func _test_fractional_loyalty_accumulation() -> void:
    var city := {"loyalty": 50.0, "food": 100, "garrison_strength": 0, "recommended_garrison": 150, "culture_penalty": 0.0, "mosque_intact": false}
    var advanced: Dictionary = Governance.advance_loyalty(city, 0.0, 1.0)
    _expect(float(advanced["loyalty"]) > 50.0 and float(advanced["loyalty"]) < 51.0, "Sub-point per-second loyalty gains must accumulate instead of being rounded away.")
    var accumulated: Dictionary = Governance.advance_loyalty(advanced, 0.0, 10.0)
    _expect(float(accumulated["loyalty"]) > float(advanced["loyalty"]), "Fractional loyalty progress must persist between update ticks.")


func _test_production_thresholds() -> void:
    _expect(is_equal_approx(Governance.production_multiplier(90), 1.2), "Loyalty 85+ production multiplier should be 1.2.")
    _expect(is_equal_approx(Governance.production_multiplier(70), 1.1), "Loyalty 70-84 production multiplier should be 1.1.")
    _expect(is_equal_approx(Governance.production_multiplier(55), 1.0), "Loyalty 55-69 production multiplier should be 1.0.")
    _expect(is_equal_approx(Governance.production_multiplier(40), 0.85), "Loyalty 40-54 production multiplier should be 0.85.")
    _expect(is_equal_approx(Governance.production_multiplier(25), 0.7), "Loyalty 25-39 production multiplier should be 0.7.")
    _expect(is_equal_approx(Governance.production_multiplier(10), 0.5), "Loyalty 10-24 production multiplier should be 0.5.")
    _expect(is_equal_approx(Governance.production_multiplier(9), 0.0), "Loyalty below 10 must halt production.")


func _test_production_yield_and_remainders() -> void:
    var first: Dictionary = Governance.production_yield(0.25, 100.0, 2.0)
    _expect(int(first["amount"]) == 0 and is_equal_approx(float(first["remainder"]), 0.6), "Fractional city production must be retained between production ticks.")
    var second: Dictionary = Governance.production_yield(0.25, 100.0, 2.0, float(first["remainder"]))
    _expect(int(second["amount"]) == 1 and is_equal_approx(float(second["remainder"]), 0.2), "Accumulated city production must eventually grant whole resources without losing fractions.")
    var low_loyalty: Dictionary = Governance.production_yield(1.0, 9.0, 10.0)
    _expect(int(low_loyalty["amount"]) == 0, "Production must stop below 10 loyalty.")


func _test_production_updates_city_and_treasury() -> void:
    var city := {"food": 20.0}
    var treasury := {"food": 100, "wood": 40, "gold": 10}
    var food_result: Dictionary = Governance.apply_production(city, treasury, "food", 6)
    _expect(is_equal_approx(float(food_result["city"]["food"]), 26.0), "Food production must replenish the captured city's local food reserve.")
    _expect(int(food_result["treasury"]["food"]) == 100, "Local food reserves must not be double-counted as treasury food.")
    var wood_result: Dictionary = Governance.apply_production(city, treasury, "wood", 5)
    _expect(int(wood_result["treasury"]["wood"]) == 45, "Wood production must enter the player's treasury.")
    var gold_result: Dictionary = Governance.apply_production(city, treasury, "gold", 7)
    _expect(int(gold_result["treasury"]["gold"]) == 17, "Gold production must enter the player's treasury.")
    _expect(is_equal_approx(float(city["food"]), 20.0) and int(treasury["wood"]) == 40, "Applying production must not mutate source city or treasury dictionaries.")


func _test_rebellion_thresholds() -> void:
    _expect(is_equal_approx(Governance.rebellion_chance(70), 0.0), "Loyalty 70+ must prevent rebellion checks.")
    _expect(is_equal_approx(Governance.rebellion_chance(50), 0.02), "Loyalty 50-69 rebellion chance mismatch.")
    _expect(is_equal_approx(Governance.rebellion_chance(30), 0.15), "Loyalty 30-49 rebellion chance mismatch.")
    _expect(is_equal_approx(Governance.rebellion_chance(15), 0.40), "Loyalty 15-29 rebellion chance mismatch.")
    _expect(is_equal_approx(Governance.rebellion_chance(14), 0.80), "Loyalty below 15 rebellion chance mismatch.")
    _expect(not Governance.should_rebel(40, 0.16, 0.0, ""), "A roll above the 15% threshold must not rebel.")
    _expect(Governance.should_rebel(40, 0.10, 0.0, ""), "A roll below the 15% threshold must rebel.")
    _expect(not Governance.should_rebel(40, 0.11, 50.0, "just"), "Respect and a just governor must reduce rebellion risk.")


func _test_surrender_conditions() -> void:
    var city := {"morale": 100, "citadel_hp": 100, "initial_citadel_hp": 100, "food": 100, "defenders": 10, "initial_defenders": 10, "attacker_strength": 10, "garrison_strength": 10}
    _expect(not Governance.surrender_eligible(city), "A healthy city must not be eligible to surrender.")
    city["morale"] = 29
    _expect(Governance.surrender_eligible(city), "Low morale must enable surrender.")
    city["morale"] = 100
    city["citadel_hp"] = 39
    _expect(Governance.surrender_eligible(city), "Citadel below 40% HP must enable surrender.")
    city["citadel_hp"] = 100
    city["breached_segments"] = 3
    _expect(Governance.surrender_eligible(city), "Three breached wall segments must enable surrender for the legacy four-section perimeter.")
    city["breached_segments"] = 8
    city["wall_segments_total"] = 12
    _expect(not Governance.surrender_eligible(city), "Eight breaches in a twelve-section perimeter must not trigger surrender before three quarters are lost.")
    city["breached_segments"] = 9
    _expect(Governance.surrender_eligible(city), "Nine breaches in a twelve-section perimeter must trigger surrender at the three-quarter breach threshold.")
    city["breached_segments"] = 0
    city.erase("wall_segments_total")
    city["food"] = 0
    _expect(Governance.surrender_eligible(city), "No food must enable surrender.")
    city["food"] = 100
    city["defenders"] = 2
    _expect(Governance.surrender_eligible(city), "Defenders below 25% must enable surrender.")
    city["defenders"] = 10
    city["attacker_strength"] = 40
    _expect(Governance.surrender_eligible(city), "Four-to-one attacker strength must enable surrender.")


func _test_surrender_outcomes() -> void:
    var honourable: Dictionary = Governance.surrender_terms({}, true)
    _expect(int(honourable["loyalty"]) == 65 and is_equal_approx(float(honourable["neutral_escape_fraction"]), 0.5), "Honourable surrender must preserve half the garrison and start at 65 loyalty.")
    _expect(not bool(honourable["plunder_allowed"]), "Honourable surrender must prohibit plunder.")
    var plundered: Dictionary = Governance.surrender_terms({}, false, true)
    _expect(int(plundered["loyalty"]) == 10 and int(plundered["gold_delta"]) == 300 and int(plundered["authority_delta"]) == -25, "Plunder outcome values mismatch.")


func _test_unconditional_surrender_terms() -> void:
    var ordinary: Dictionary = Governance.unconditional_surrender_terms({"food_and_morale_below_threshold": false})
    _expect(int(ordinary["loyalty"]) == 20 and int(ordinary["authority_delta"]) == 0 and not bool(ordinary["plunder_allowed"]), "Unconditional surrender must transfer the city at 20 loyalty without plunder.")
    var starving: Dictionary = Governance.unconditional_surrender_terms({"food_and_morale_below_threshold": true})
    _expect(int(starving["loyalty"]) == 20 and int(starving["authority_delta"]) == -15, "A city surrendering below both food and morale thresholds must cost 15 authority.")


func _test_governor_assignment() -> void:
    var city := {"loyalty": 60, "governor_type": "local_noble"}
    var assigned: Dictionary = Governance.assign_governor(city, "relative")
    _expect(int(assigned["loyalty"]) == 40, "Replacing a local noble with a relative must cost 20 loyalty.")
    _expect(str(assigned["governor_type"]) == "relative", "Governor assignment did not update governor type.")
    _expect(int(city["loyalty"]) == 60, "Governor assignment must not mutate the source city.")
