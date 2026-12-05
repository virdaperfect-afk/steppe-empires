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
    print("PHASE3_FOUNDATION_OK: scene load, 3D world, seven factions, seasons, diplomacy, trade, dynasty, religion, espionage and coalitions")
    quit(0)
