extends SceneTree

const SAVE_PATH := "user://steppe_battle_save.dat"
const CampaignRuntimeScript = preload("res://scripts/campaign_runtime.gd")


func _initialize() -> void:
    call_deferred("_run_tests")


func _run_tests() -> void:
    var packed: PackedScene = load("res://scenes/Battle.tscn")
    if packed == null:
        _fail("Battle scene could not be loaded for save/load testing.")
        return
    CampaignRuntimeScript.campaign_requested = true
    var battle: Node = packed.instantiate()
    root.add_child(battle)
    await process_frame
    var campaign_runtime: Node = battle.get_node_or_null("CampaignRuntime")
    if campaign_runtime == null or (campaign_runtime.get("state") as Dictionary).is_empty():
        _fail("Campaign runtime state was not initialized before saving.")
        return
    campaign_runtime.set("completed_caravans", {4242: true})
    campaign_runtime.set("max_stockpile", 1450)
    campaign_runtime.set("finale_wave_timer", 17.5)
    campaign_runtime.set("finale_wave_index", 2)
    battle.set("player_flanking_kills", 5)
    battle.set("campaign_truce_until", 90.0)
    var campaign_state: Dictionary = campaign_runtime.get("state").duplicate(true)
    campaign_state["save_test_marker"] = 77
    campaign_runtime.set("state", campaign_state)

    var original_position := Vector2(1234.0, 2345.0)
    var original_food := 777
    var original_gold := 333
    battle.get("resources")["food"] = original_food
    battle.get("resources")["gold"] = original_gold
    battle.get("units")[0]["pos"] = original_position
    battle.get("city_state")["loyalty"] = 73
    battle.call("_save_game")

    if not FileAccess.file_exists(SAVE_PATH):
        _fail("Save button did not create a local save file.")
        return

    battle.get("resources")["food"] = 1
    battle.get("resources")["gold"] = 2
    battle.get("units")[0]["pos"] = Vector2.ZERO
    battle.get("city_state")["loyalty"] = 1
    campaign_runtime.set("completed_caravans", {})
    campaign_runtime.set("max_stockpile", 0)
    campaign_runtime.set("finale_wave_timer", 0.0)
    campaign_runtime.set("finale_wave_index", 0)
    battle.set("player_flanking_kills", 0)
    battle.set("campaign_truce_until", 0.0)
    campaign_state = campaign_runtime.get("state").duplicate(true)
    campaign_state.erase("save_test_marker")
    campaign_runtime.set("state", campaign_state)
    battle.call("_load_game")

    if int(battle.get("resources").get("food", 0)) != original_food:
        _fail("Food stockpile was not restored from the save.")
        return
    if int(battle.get("resources").get("gold", 0)) != original_gold:
        _fail("Gold stockpile was not restored from the save.")
        return
    if Vector2(battle.get("units")[0]["pos"]) != original_position:
        _fail("Unit position was not restored from the save.")
        return
    if int(battle.get("city_state").get("loyalty", 0)) != 73:
        _fail("City governance state was not restored from the save.")
        return

    var runtime: Node = battle.get_node_or_null("CampaignRuntime")
    if runtime == null or (runtime.get("state") as Dictionary).get("save_test_marker", 0) != 77:
        _fail("Campaign objective state was not restored from the save.")
        return
    var restored_caravans: Dictionary = runtime.get("completed_caravans")
    if not restored_caravans.has(4242):
        _fail("Completed caravan objective progress was not restored from the save.")
        return
    if int(runtime.get("max_stockpile")) != 1450:
        _fail("Peak campaign stockpile was not restored from the save.")
        return
    if not is_equal_approx(float(runtime.get("finale_wave_timer")), 17.5) or int(runtime.get("finale_wave_index")) != 2:
        _fail("Finale reinforcement wave progress was not restored from the save.")
        return
    if int(battle.get("player_flanking_kills")) != 5:
        _fail("Batyr flanking kill progress was not restored from the save.")
        return
    if not is_equal_approx(float(battle.get("campaign_truce_until")), 90.0):
        _fail("The active campaign truce deadline was not restored from the save.")
        return

    var absolute_path := ProjectSettings.globalize_path(SAVE_PATH)
    if FileAccess.file_exists(SAVE_PATH):
        DirAccess.remove_absolute(absolute_path)
    print("SAVE/LOAD TESTS PASSED")
    quit(0)


func _fail(message: String) -> void:
    push_error("SAVE/LOAD TEST FAILED: " + message)
    var absolute_path := ProjectSettings.globalize_path(SAVE_PATH)
    if FileAccess.file_exists(SAVE_PATH):
        DirAccess.remove_absolute(absolute_path)
    quit(1)
