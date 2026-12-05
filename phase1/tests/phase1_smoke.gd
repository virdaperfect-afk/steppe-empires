extends SceneTree

func _initialize() -> void:
    call_deferred("_run_smoke")

func _run_smoke() -> void:
    if int(ProjectSettings.get_setting("display/window/handheld/orientation", 0)) != 0:
        push_error("Smoke test: Android game orientation must be landscape")
        quit(1)
        return
    var packed: PackedScene = load("res://scenes/Battle.tscn")
    if packed == null:
        push_error("Smoke test: Battle scene failed to load")
        quit(1)
        return
    var battle = packed.instantiate()
    root.add_child(battle)
    await process_frame

    var units: Array = battle.get("units")
    var buildings: Array = battle.get("buildings")
    if units.size() != 20:
        push_error("Smoke test: expected 20 starting units, got %d" % units.size())
        quit(1)
        return
    if buildings.size() < 15:
        push_error("Smoke test: Bukhara and player starting buildings are missing")
        quit(1)
        return

    # AI must preserve route progress when its strategic destination is unchanged.
    var original_player_position: Vector2 = units[0].pos
    var saved_enemy_states: Dictionary = {}
    for enemy_unit in units:
        if bool(enemy_unit.enemy):
            saved_enemy_states[int(enemy_unit.id)] = enemy_unit.duplicate(true)
    units[0].pos = Vector2(640, 2048)
    battle.call("_ai_tick")
    if units[8].path.size() < 2:
        push_error("Smoke test: enemy AI failed to create an approach path")
        quit(1)
        return
    units[8].path_index = 1
    battle.call("_ai_tick")
    if int(units[8].path_index) != 1:
        push_error("Smoke test: enemy AI reset path progress without a target change")
        quit(1)
        return
    units[0].pos = original_player_position
    for enemy_index in range(units.size()):
        if bool(units[enemy_index].enemy):
            var saved_state: Dictionary = saved_enemy_states[int(units[enemy_index].id)]
            units[enemy_index].order = saved_state.order
            units[enemy_index].target = saved_state.target
            units[enemy_index].path = saved_state.path
            units[enemy_index].path_index = saved_state.path_index

    battle.call("_select_army")
    var selected: Array = battle.get("selected")
    if selected.size() != 2:
        push_error("Smoke test: starting cavalry selection failed")
        quit(1)
        return

    selected.clear()
    selected.append(2)
    battle.call("_assign_gather_order", 0)
    if units[2].order != "gather":
        push_error("Smoke test: peasant resource order failed")
        quit(1)
        return

    battle.set("build_mode", "house")
    var before_count := buildings.size()
    battle.call("_place_building", Vector2(3200, 2200))
    buildings = battle.get("buildings")
    if buildings.size() != before_count + 1:
        push_error("Smoke test: house placement failed")
        quit(1)
        return
    if int(buildings[buildings.size()-1].builder_id) != int(units[2].id):
        push_error("Smoke test: peasant was not assigned to construction")
        quit(1)
        return

    # Construction must reject blocked terrain and resource deposits without spending resources.
    var building_count_before_invalid: int = buildings.size()
    var resources_before_invalid: Dictionary = (battle.get("player_resources") as Dictionary).duplicate(true)
    battle.set("build_mode", "house")
    battle.call("_place_building", Vector2(3648, 2048))
    battle.call("_place_building", Vector2(3500, 1850))
    if buildings.size() != building_count_before_invalid or battle.get("player_resources") != resources_before_invalid:
        push_error("Smoke test: construction was allowed on blocked terrain/resource deposit or spent resources")
        quit(1)
        return

    # If the assigned builder stops working, an idle nearby peasant must take over.
    var unfinished_building: Dictionary = buildings[buildings.size() - 1]
    units[2].order = "idle"
    units[2].pos = Vector2(3900, 2500)
    units[3].order = "idle"
    units[3].pos = unfinished_building.pos
    unfinished_building.builder_id = units[2].id
    battle.call("_update_buildings", 0.1)
    if int(unfinished_building.builder_id) != int(units[3].id):
        push_error("Smoke test: stalled construction did not receive a replacement builder")
        quit(1)
        return
    unfinished_building.hp = 0.0
    battle.call("_remove_destroyed_buildings")
    if str(units[3].order) == "build":
        push_error("Smoke test: builder remained stuck after construction was destroyed")
        quit(1)
        return

    # Neutral civilians must never be selected as replacement builders.
    var neutral_builder_position: Vector2 = units[3].pos
    var neutral_builder_id := int(units[3].id)
    var neutral_building_id: int = battle.call("_add_building", "house", Vector2(1000, 3000), false, 300.0, 0.2)
    units[3].neutral = true
    units[3].order = "idle"
    units[3].pos = Vector2(1000, 3000)
    battle.call("_update_buildings", 0.1)
    var neutral_building_builder := -1
    for test_building in buildings:
        if int(test_building.id) == neutral_building_id:
            neutral_building_builder = int(test_building.builder_id)
            test_building.hp = 0.0
            break
    if neutral_building_builder != -1:
        push_error("Smoke test: neutral civilian was assigned as a replacement builder")
        quit(1)
        return
    battle.call("_remove_destroyed_buildings")
    units[3].neutral = false
    units[3].order = "idle"
    units[3].pos = neutral_builder_position
    if int(units[3].id) != neutral_builder_id:
        push_error("Smoke test: neutral builder regression changed unit identity")
        quit(1)
        return

    battle.call("_set_unit_path", units[0], Vector2(640, 2048))
    if units[0].path.is_empty():
        push_error("Smoke test: path to Bukhara through the ford was not found")
        quit(1)
        return

    # Exhausted resource nodes must not destroy resources already carried by a worker.
    var resource_nodes: Array = battle.get("resources_nodes")
    resource_nodes[2].amount = 0
    units = battle.get("units")
    units[3].gather_kind = "wood"
    units[3].carry_kind = "wood"
    units[3].carry = 10.0
    units[3].order = "to_resource"
    battle.call("_economy_tick")
    if str(units[3].order) != "return_resource":
        push_error("Smoke test: worker lost carried resources when a node was exhausted")
        quit(1)
        return

    # Reassigning a loaded worker must return the old cargo under its original resource type.
    var selected_workers: Array = battle.get("selected")
    selected_workers.clear()
    selected_workers.append(3)
    var resources_before_cargo_return: Dictionary = (battle.get("player_resources") as Dictionary).duplicate(true)
    units[3].pos = Vector2(3328, 2048)
    battle.call("_assign_gather_order", 0)
    if str(units[3].order) != "return_resource" or str(units[3].carry_kind) != "wood":
        push_error("Smoke test: reassignment discarded or retyped carried resources")
        quit(1)
        return
    battle.call("_economy_tick")
    var resources_after_cargo_return: Dictionary = battle.get("player_resources")
    if int(resources_after_cargo_return.wood) != int(resources_before_cargo_return.wood) + 10 or int(resources_after_cargo_return.food) != int(resources_before_cargo_return.food):
        push_error("Smoke test: carried resources were deposited into the wrong resource account")
        quit(1)
        return

    # A* must not silently send units through an impassable wall.
    var grid: AStarGrid2D = battle.get("astar")
    for y in range(64):
        grid.set_point_solid(Vector2i(20, y), true)
    var blocked_unit: Dictionary = {"pos": Vector2(640, 640), "target": Vector2(1920, 640), "order": "move", "path": PackedVector2Array(), "path_index": 0}
    battle.call("_set_unit_path", blocked_unit, Vector2(1920, 640))
    if not blocked_unit.path.is_empty() or str(blocked_unit.order) != "idle":
        push_error("Smoke test: unreachable A* destination bypassed blocked terrain")
        quit(1)
        return

    # Flanking bonus must be based on the attacker's allies, not the target's allies.
    var flank_units: Array[Dictionary] = [
        {"id": 900, "enemy": false, "hp": 100.0, "pos": Vector2(100, 100)},
        {"id": 901, "enemy": true, "hp": 100.0, "pos": Vector2(150, 100)},
        {"id": 902, "enemy": false, "hp": 100.0, "pos": Vector2(200, 100)}
    ]
    battle.set("units", flank_units)
    if not bool(battle.call("_has_flank", 0, 1)):
        push_error("Smoke test: allied flanking unit was not recognized")
        quit(1)
        return
    var neutral_flank_units: Array[Dictionary] = [
        {"id": 903, "enemy": false, "neutral": false, "hp": 100.0, "pos": Vector2(100, 100)},
        {"id": 904, "enemy": true, "neutral": false, "hp": 100.0, "pos": Vector2(150, 100)},
        {"id": 905, "enemy": false, "neutral": true, "hp": 100.0, "pos": Vector2(200, 100)}
    ]
    battle.set("units", neutral_flank_units)
    if bool(battle.call("_has_flank", 0, 1)):
        push_error("Smoke test: neutral surrendered troops incorrectly granted a flanking bonus")
        quit(1)
        return

    # A unit killed before its turn in the combat update must not retaliate.
    var combat_units: Array[Dictionary] = [
        {"id": 910, "kind": "batyr", "pos": Vector2(100, 100), "hp": 100.0, "max_hp": 100.0, "attack": 100.0, "speed": 120.0, "armor": 0.0, "range": 36.0, "enemy": false, "cooldown": 0.0, "order": "idle", "target": Vector2(100, 100), "path": PackedVector2Array(), "path_index": 0, "morale": 100.0, "retreat": 0.0},
        {"id": 911, "kind": "spearman", "pos": Vector2(130, 100), "hp": 20.0, "max_hp": 90.0, "attack": 10.0, "speed": 80.0, "armor": 0.0, "range": 36.0, "enemy": true, "cooldown": 0.0, "order": "idle", "target": Vector2(130, 100), "path": PackedVector2Array(), "path_index": 0, "morale": 100.0, "retreat": 0.0}
    ]
    battle.set("units", combat_units)
    battle.call("_update_units", 0.1)
    var combat_result: Array = battle.get("units")
    if combat_result.size() != 1 or int(combat_result[0].id) != 910 or float(combat_result[0].hp) < 100.0:
        push_error("Smoke test: a defeated unit retaliated during the same combat tick")
        quit(1)
        return

    # Surrendered neutral troops must not consume the player's population cap.
    var neutral_test_units: Array[Dictionary] = [
        {"id": 920, "enemy": false, "neutral": false, "hp": 100.0, "pos": Vector2.ZERO, "morale": 100.0},
        {"id": 921, "enemy": false, "neutral": true, "hp": 100.0, "pos": Vector2(10, 0), "morale": 100.0}
    ]
    battle.set("units", neutral_test_units)
    battle.call("_remove_dead_units")
    if int(battle.get("population")) != 1:
        push_error("Smoke test: neutral surrendered troops counted against player population")
        quit(1)
        return
    var groups: Dictionary = battle.get("control_groups")
    groups[1] = [920, 921]
    battle.call("_select_group", 1)
    if (battle.get("selected") as Array).size() != 1:
        push_error("Smoke test: control group selected a neutral surrendered unit")
        quit(1)
        return

    # Research cannot be started in an unfinished forge.
    var resources_before: Dictionary = (battle.get("player_resources") as Dictionary).duplicate(true)
    battle.call("_add_building", "forge", Vector2(3600, 2400), false, 550.0, 0.2)
    battle.call("_research_steel_arrows")
    if bool(battle.get("steel_arrowheads")) or battle.get("player_resources") != resources_before:
        push_error("Smoke test: research was allowed before the forge was complete")
        quit(1)
        return

    # Exhausted reinforcement reserves must stop enemy respawns.
    var empty_units: Array[Dictionary] = []
    battle.set("units", empty_units)
    battle.set("enemy_reinforcements_remaining", 0)
    battle.call("_ai_tick")
    if (battle.get("units") as Array).size() != 0:
        push_error("Smoke test: enemy AI spawned unlimited reinforcements")
        quit(1)
        return

    print("PHASE1_SMOKE_OK: scene, army, selection, economy, construction, pathfinding, combat and finite AI reinforcements")
    quit(0)
