extends SceneTree
## Verifies campaign mode is opt-in and mission progress reads live Battle state.

const CampaignRuntime = preload("res://scripts/campaign_runtime.gd")
const SAVE_PATH := "user://steppe_campaign_progress.cfg"

func _initialize() -> void:
    call_deferred("_run_tests")

func _run_tests() -> void:
    var config := ConfigFile.new()
    config.set_value("campaign", "completed_scenarios", [])
    if config.save(SAVE_PATH) != OK:
        _fail("Could not reset isolated campaign progression fixture.")
        return

    var packed: PackedScene = load("res://scenes/Battle.tscn")
    if packed == null:
        _fail("Battle scene could not be loaded.")
        return

    CampaignRuntime.campaign_requested = false
    var free_battle: Node = packed.instantiate()
    root.add_child(free_battle)
    await process_frame
    await process_frame
    if free_battle.get_node_or_null("CampaignRuntime") != null:
        _fail("Free play must not attach an active campaign runtime.")
        return
    free_battle.queue_free()
    await process_frame

    CampaignRuntime.campaign_requested = true
    var campaign_battle: Node = packed.instantiate()
    root.add_child(campaign_battle)
    await process_frame
    var runtime: Node = campaign_battle.get_node_or_null("CampaignRuntime")
    if runtime == null:
        _fail("Campaign launch did not keep its campaign runtime.")
        return
    var state: Dictionary = runtime.get("state")
    if str(state.get("scenario_id", "")) != "ail":
        _fail("A fresh campaign must start with the Bukhara siege scenario.")
        return
    if CampaignRuntime.campaign_requested:
        _fail("Campaign launch flag was not consumed by the runtime.")
        return

    var units: Array = campaign_battle.get("units")
    units.append({"id": 90001, "kind": "caravan", "enemy": false, "caravan_completed": true})
    campaign_battle.set("units", units)
    var tribes: Array = campaign_battle.get("tribes")
    if tribes.is_empty():
        _fail("Campaign fixture did not initialize independent tribes.")
        return
    var first_tribe: Dictionary = tribes[0]
    first_tribe["alliance"] = true
    tribes[0] = first_tribe
    campaign_battle.set("tribes", tribes)
    var city_state: Dictionary = campaign_battle.get("city_state")
    city_state["captured"] = true
    campaign_battle.set("city_state", city_state)
    campaign_battle.set("player_flanking_kills", 2)
    var resolved_tribe: Dictionary = tribes[1]
    resolved_tribe["vassal"] = true
    tribes[1] = resolved_tribe
    campaign_battle.set("tribes", tribes)

    var snapshot: Dictionary = runtime.call("_snapshot")
    if int(snapshot.get("completed_caravans", 0)) != 1:
        _fail("Campaign snapshot did not count a returned caravan.")
        return
    if int(snapshot.get("tribe_alliances", 0)) != 1:
        _fail("Campaign snapshot did not count a real allied tribe.")
        return
    if not bool(snapshot.get("city_captured", false)):
        _fail("Campaign snapshot did not detect the captured city state.")
        return
    if int(snapshot.get("tribes_resolved", 0)) < 2:
        _fail("Campaign snapshot did not count allied or vassalized tribes.")
        return
    if int(snapshot.get("player_flanking_kills", 0)) != 2:
        _fail("Campaign snapshot did not read batyr flanking kills.")
        return

    campaign_battle.queue_free()
    await process_frame

    config.set_value("campaign", "completed_scenarios", ["ail", "two_tribes", "gorge"])
    if config.save(SAVE_PATH) != OK:
        _fail("Could not prepare the council chapter progression fixture.")
        return
    CampaignRuntime.campaign_requested = true
    var council_battle: Node = packed.instantiate()
    root.add_child(council_battle)
    await process_frame
    var council_runtime: Node = council_battle.get_node_or_null("CampaignRuntime")
    if council_runtime == null or str((council_runtime.get("state") as Dictionary).get("scenario_id", "")) != "council":
        _fail("Completing the first three chapters must unlock the council chapter.")
        return
    if not is_equal_approx(float(council_battle.get("campaign_truce_until")), 90.0):
        _fail("Council chapter must activate the 90-second combat truce.")
        return
    council_battle.queue_free()
    await process_frame

    config.set_value("campaign", "completed_scenarios", ["ail", "two_tribes", "gorge", "council", "steppe", "bukhara_city"])
    if config.save(SAVE_PATH) != OK:
        _fail("Could not prepare the finale progression fixture.")
        return
    CampaignRuntime.campaign_requested = true
    var finale_battle: Node = packed.instantiate()
    root.add_child(finale_battle)
    await process_frame
    var finale_runtime: Node = finale_battle.get_node_or_null("CampaignRuntime")
    if finale_runtime == null or str((finale_runtime.get("state") as Dictionary).get("scenario_id", "")) != "finale":
        _fail("Completing the first six chapters must unlock the finale.")
        return
    var units_before_wave: int = (finale_battle.get("units") as Array).size()
    finale_runtime.call("_process", 45.0)
    var units_after_wave: int = (finale_battle.get("units") as Array).size()
    if int(finale_runtime.get("finale_wave_index")) != 1 or units_after_wave <= units_before_wave:
        _fail("The finale must spawn its first reinforcement wave after 45 seconds.")
        return
    finale_battle.queue_free()
    await process_frame
    CampaignRuntime.campaign_requested = false
    print("CAMPAIGN RUNTIME TESTS PASSED")
    quit(0)

func _fail(message: String) -> void:
    push_error("CAMPAIGN RUNTIME TEST FAILED: " + message)
    CampaignRuntime.campaign_requested = false
    quit(1)
