extends SceneTree

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    var packed: PackedScene = load("res://scenes/Battle_Phase2.tscn")
    if packed == null:
        push_error("Endurance test: Phase 2 scene failed to load")
        quit(1)
        return
    var battle = packed.instantiate()
    root.add_child(battle)
    await process_frame

    var manager = battle.get_node_or_null("Phase2Manager")
    if manager == null:
        push_error("Endurance test: Phase2Manager missing")
        quit(1)
        return

    var initial_enemy_count := 0
    for unit in battle.get("units"):
        if bool(unit.enemy):
            initial_enemy_count += 1

    # Simulate three in-game minutes without player orders. The enemy garrison
    # must defend its own city rather than automatically marching to destroy
    # the player's starting base.
    for tick in range(1800):
        battle.call("_process", 0.1)
        manager.call("_process", 0.1)
        if str(battle.get("game_state")) != "playing":
            push_error("Endurance test: game ended without player action at simulated second %.1f" % (float(tick + 1) * 0.1))
            quit(1)
            return

    var player_ail_hp := -1.0
    for building in battle.get("buildings"):
        if int(building.id) == int(battle.get("player_ail_id")):
            player_ail_hp = float(building.hp)
            break
    if player_ail_hp <= 0.0:
        push_error("Endurance test: player aul was destroyed without player action")
        quit(1)
        return

    var enemy_count := 0
    for unit in battle.get("units"):
        if bool(unit.enemy) and float(unit.hp) > 0.0:
            enemy_count += 1
            if unit.pos.distance_to(Vector2(3328, 2048)) < 900.0:
                push_error("Endurance test: enemy garrison crossed the map to rush the player's base")
                quit(1)
                return

    print("PHASE2_ENDURANCE_OK: 180 seconds idle, player aul intact, enemy garrison %d -> %d" % [initial_enemy_count, enemy_count])
    quit(0)
