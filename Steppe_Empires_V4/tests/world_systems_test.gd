extends SceneTree

const WorldRules = preload("res://scripts/world_systems.gd")
var failed := false

func _initialize() -> void:
    _run_tests()

func _run_tests() -> void:
    _test_tribe_gifts_and_thresholds()
    _test_tribe_quest_and_annex()
    _test_tribe_destruction_penalty()
    _test_seasons_and_movement()
    _test_court_feast()
    _test_court_penalties()
    _test_religion_and_blessing()
    if failed:
        quit(1)
        return
    print("WORLD SYSTEMS TESTS PASSED")
    quit(0)

func _expect(condition: bool, message: String) -> void:
    if not condition:
        failed = true
        push_error("WORLD SYSTEM TEST FAILED: " + message)

func _test_tribe_gifts_and_thresholds() -> void:
    var tribe := {"relation": 30, "joined": false, "quest_completed": false}
    var gift: Dictionary = WorldRules.gift(tribe, 100)
    _expect(bool(gift["accepted"]) and int(gift["gold"]) == 0 and int(gift["tribe"]["relation"]) == 45, "A 100-gold gift must raise relation by 15.")
    _expect(WorldRules.can_alliance(gift["tribe"]), "A tribe at 40+ relation must be eligible for alliance.")
    _expect(not WorldRules.can_vassalize(gift["tribe"]), "Vassalage must require a completed quest and 60 relation.")

func _test_tribe_quest_and_annex() -> void:
    var tribe := {"id":"karluk","relation":65,"quest":"deliver_food","quest_completed":false,"leader_alive":true,"joined":false}
    var quest: Dictionary = WorldRules.complete_food_quest(tribe, 200)
    _expect(bool(quest["completed"]) and int(quest["food"]) == 0 and int(quest["tribe"]["relation"]) == 85, "Delivering 200 food must complete the quest and add 20 relation.")
    _expect(WorldRules.can_vassalize(quest["tribe"]), "A qualified tribe with a completed quest must be eligible for vassalage.")
    _expect(WorldRules.can_annex(quest["tribe"], 30.0, 180.0), "Annexation must require relation, leader, quest, authority and three peaceful minutes.")
    var annex: Dictionary = WorldRules.annex(quest["tribe"], 30.0, 180.0)
    _expect(bool(annex["accepted"]) and bool(annex["tribe"]["joined"]) and float(annex["authority"]) == 45.0, "Annexation must add 15 authority and mark the tribe joined.")

func _test_tribe_destruction_penalty() -> void:
    var tribes: Array[Dictionary] = [
        {"relation":10,"leader_alive":true},
        {"relation":30,"leader_alive":true},
        {"relation":-10,"leader_alive":true}
    ]
    var result: Dictionary = WorldRules.destroy_tribe(tribes, 1, 0.0)
    _expect(float(result["authority"]) == -20.0, "Destroying a tribe must cost 20 authority.")
    _expect(int(result["tribes"][0]["relation"]) == 0 and int(result["tribes"][2]["relation"]) == -20, "Other tribes must lose 10 relation.")

func _test_seasons_and_movement() -> void:
    var winter: Dictionary = WorldRules.advance_season({"index":0,"year":1,"elapsed":239.0}, 2.0)
    _expect(str(winter["name"]) == "Весна" and int(winter["year"]) == 1, "The season must advance after four minutes.")
    var new_year: Dictionary = WorldRules.advance_season({"index":3,"year":1,"elapsed":239.0}, 2.0)
    _expect(str(new_year["name"]) == "Зима" and int(new_year["year"]) == 2, "The year must advance after the fourth season.")
    _expect(is_equal_approx(WorldRules.unit_speed_multiplier("Зима","spear"),0.85), "Winter must slow infantry by 15%.")
    _expect(is_equal_approx(WorldRules.unit_speed_multiplier("Зима","jigit","kyrgyz"),1.1), "Winter must speed Kyrgyz cavalry by 10%.")
    _expect(is_equal_approx(WorldRules.unit_speed_multiplier("Весна","spear"),0.9), "Spring must slow movement off-road by 10%.")
    _expect(is_equal_approx(WorldRules.food_gather_multiplier("Осень"),1.3), "Autumn must increase food gathering by 30%.")

func _test_court_feast() -> void:
    var court := {"military":50,"merchants":50,"clergy":50,"nomad_nobility":50,"bureaucrats":50}
    var resources := {"food":200,"gold":100}
    var feast: Dictionary = WorldRules.court_feast(court, resources, 0.0)
    _expect(bool(feast["accepted"]) and int(feast["resources"]["food"]) == 0 and int(feast["resources"]["gold"]) == 0, "Court feast must cost 200 food and 100 gold.")
    _expect(int(feast["court"]["military"]) == 58 and float(feast["respect"]) == 3.0, "Court feast must raise all court groups by 8 and respect by 3.")

func _test_religion_and_blessing() -> void:
    var tick: Dictionary = WorldRules.religion_tick({"islam":60.0,"sufism":60.0,"steppe":60.0,"respect_bonus":0.0},0.0,2.0)
    _expect(float(tick["religion"]["settled_loyalty_bonus"]) == 0.01 and is_equal_approx(float(tick["respect"]),0.1), "Religion thresholds must provide city loyalty and passive respect bonuses.")
    _expect(is_equal_approx(float(tick["religion"]["cavalry_speed_bonus"]),0.05) and is_equal_approx(float(tick["religion"]["settled_loyalty_penalty"]),0.005), "Steppe belief threshold must trade settled loyalty for cavalry speed.")
    var capped: Dictionary = WorldRules.religion_tick({"sufism":60.0,"respect_bonus":9.99},0.0,10.0)
    _expect(is_equal_approx(float(capped["religion"]["respect_bonus"]),10.0) and is_equal_approx(float(capped["respect"]),0.01), "Sufi passive respect must stop at a total +10 bonus.")
    var blessing: Dictionary = WorldRules.blessing({"gold":50},95.0)
    _expect(bool(blessing["accepted"]) and int(blessing["resources"]["gold"]) == 0 and is_equal_approx(float(blessing["morale"]),100.0), "A blessing must cost 50 gold and add 10 morale up to 100.")


func _test_court_penalties() -> void:
    var weak_court := {"military":14,"merchants":14,"nomad_nobility":14,"bureaucrats":14}
    _expect(is_equal_approx(WorldRules.court_recruitment_multiplier(weak_court),0.9), "Military influence below 15 must slow recruitment by 10%.")
    _expect(is_equal_approx(WorldRules.court_gold_multiplier(weak_court),0.9), "Merchant influence below 15 must reduce gold income by 10%.")
    _expect(is_equal_approx(WorldRules.court_cavalry_multiplier(weak_court),0.95), "Nomad nobility below 15 must slow cavalry by 5%.")
    _expect(is_equal_approx(WorldRules.court_building_cost_multiplier(weak_court),1.1), "Bureaucrat influence below 15 must raise building costs by 10%.")
