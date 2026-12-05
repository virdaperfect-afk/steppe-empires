extends SceneTree

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    var simulation_script = load("res://scripts/phase3_simulation.gd")
    var simulation = simulation_script.new()
    root.add_child(simulation)
    await process_frame
    if simulation.factions.size() != 7:
        push_error("Phase 3: expected seven factions")
        quit(1)
        return
    if not simulation.set_relation("steppe_union", "bukhara", 35):
        push_error("Phase 3: diplomacy relation update failed")
        quit(1)
        return
    if int(simulation.factions["bukhara"]["relations"]["steppe_union"]) != 35:
        push_error("Phase 3: diplomacy relation was not symmetric")
        quit(1)
        return
    var before_food: int = int(simulation.factions["steppe_union"]["food"])
    if not simulation.trade("steppe_union", "bukhara", "food", 25):
        push_error("Phase 3: trade transaction failed")
        quit(1)
        return
    if int(simulation.factions["steppe_union"]["food"]) != before_food - 25:
        push_error("Phase 3: trade did not debit seller")
        quit(1)
        return
    if not simulation.establish_spy_network("steppe_union", "persia", 40):
        push_error("Phase 3: spy network setup failed")
        quit(1)
        return
    var coalition_members: Array[String] = ["steppe_union", "nomad_horde"]
    if not simulation.create_coalition("Northern Pact", coalition_members):
        push_error("Phase 3: coalition creation failed")
        quit(1)
        return
    var old_ruler: String = str(simulation.factions["steppe_union"]["ruler"])
    if not simulation.succession("steppe_union") or str(simulation.factions["steppe_union"]["ruler"]) == old_ruler:
        push_error("Phase 3: dynastic succession failed")
        quit(1)
        return
    for i in range(30):
        simulation.advance_day()
    if simulation.current_season() != "Лето":
        push_error("Phase 3: season progression failed")
        quit(1)
        return
    if not simulation.change_religious_influence("steppe_union", 15):
        push_error("Phase 3: religious influence update failed")
        quit(1)
        return
    if int(simulation.factions["steppe_union"]["religious_influence"]) != 65:
        push_error("Phase 3: religious influence value was not applied")
        quit(1)
        return

    var saved_food: int = int(simulation.factions["steppe_union"]["food"])
    var save_path := "user://phase3_campaign_test.json"
    if not simulation.save_campaign(save_path):
        push_error("Phase 3: campaign save failed")
        quit(1)
        return
    simulation.factions["steppe_union"]["food"] = 1
    simulation.year = 99
    if not simulation.load_campaign(save_path):
        push_error("Phase 3: campaign load failed")
        quit(1)
        return
    if int(simulation.factions["steppe_union"]["food"]) != saved_food or simulation.year != 1 or simulation.current_season() != "Лето":
        push_error("Phase 3: campaign state was not restored accurately")
        quit(1)
        return
    DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))

    var duplicate_members: Array[String] = ["steppe_union", "steppe_union"]
    if simulation.create_coalition("Invalid pact", duplicate_members):
        push_error("Phase 3: coalition accepted duplicate members")
        quit(1)
        return
    if simulation.create_coalition("Northern Pact", coalition_members):
        push_error("Phase 3: duplicate coalition name overwrote an existing pact")
        quit(1)
        return

    var food_before_failed_trade: int = int(simulation.factions["steppe_union"]["food"])
    var receiver_before_failed_trade: int = int(simulation.factions["bukhara"]["food"])
    if simulation.trade("steppe_union", "bukhara", "food", food_before_failed_trade + 1):
        push_error("Phase 3: trade succeeded without sufficient stock")
        quit(1)
        return
    if int(simulation.factions["steppe_union"]["food"]) != food_before_failed_trade or int(simulation.factions["bukhara"]["food"]) != receiver_before_failed_trade:
        push_error("Phase 3: failed trade changed faction resources")
        quit(1)
        return

    # Winter upkeep must be able to reduce food instead of every season producing a surplus.
    simulation.season_index = 3
    simulation.factions["steppe_union"]["population"] = 1000
    simulation.factions["steppe_union"]["food"] = 1000
    simulation.call("_apply_season_economy")
    if int(simulation.factions["steppe_union"]["food"]) != 984:
        push_error("Phase 3: winter food upkeep was not applied correctly")
        quit(1)
        return

    var packed_world: PackedScene = load("res://scenes/Campaign3D.tscn")
    if packed_world == null:
        push_error("Phase 3: 3D campaign scene failed to load")
        quit(1)
        return
    var world = packed_world.instantiate()
    root.add_child(world)
    await process_frame
    if world.get_node_or_null("CampaignSimulation") == null:
        push_error("Phase 3: 3D campaign scene did not initialize simulation")
        quit(1)
        return
    var campaign_camera := world.find_child("Camera3D", true, false) as Camera3D
    var campaign_environment := world.find_child("WorldEnvironment", true, false) as WorldEnvironment
    if campaign_camera == null or campaign_environment == null:
        push_error("Phase 3: 3D campaign camera or environment is missing. Children: " + str(world.get_children().map(func(node): return node.name)))
        quit(1)
        return
    var world_environment: WorldEnvironment = campaign_environment
    if world_environment.environment.background_mode != Environment.BG_COLOR:
        push_error("Phase 3: campaign background is not configured")
        quit(1)
        return
    var target_picker: OptionButton = world.get("target_picker")
    target_picker.select(1)
    world.call("_on_target_selected", 1)
    if str(world.call("_selected_target_id")) != "khwarezm":
        push_error("Phase 3: diplomatic target selection did not update")
        quit(1)
        return
    world.call("_create_coalition")
    var world_simulation = world.get("simulation")
    if not world_simulation.coalitions.has("Союз степных племён"):
        push_error("Phase 3: campaign coalition button failed to create a coalition")
        quit(1)
        return
    print("PHASE3_FOUNDATION_OK: scene, camera, environment, seven factions, seasons, diplomacy, trade, dynasty, religion, espionage and coalitions")
    quit(0)
