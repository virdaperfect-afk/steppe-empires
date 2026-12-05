extends SceneTree

func _initialize() -> void:
    call_deferred("_run_tests")


func _run_tests() -> void:
    var packed: PackedScene = load("res://scenes/Battle.tscn")
    if packed == null:
        _fail("Battle scene could not be loaded.")
        return

    var battle: Node = packed.instantiate()
    root.add_child(battle)
    await process_frame

    if battle.get("units").size() != 17:
        _fail("Expected 17 starting units.")
        return
    if int(battle.get("population")) != 7:
        _fail("Starting player population should be 7.")
        return

    var food_before: int = int(battle.get("resources")["food"])
    var wood_before: int = int(battle.get("resources")["wood"])
    battle.call("_hire", "spear")
    if int(battle.get("population")) != 8:
        _fail("Hiring a spear unit did not increase population.")
        return
    if int(battle.get("resources")["food"]) != food_before - 60:
        _fail("Hiring did not deduct the correct food cost.")
        return
    if int(battle.get("resources")["wood"]) != wood_before - 20:
        _fail("Hiring did not deduct the correct wood cost.")
        return

    battle.call("_handle_tap", Vector2(620, 760))
    var initial_selection: Array = battle.get("selected")
    if initial_selection.size() != 1:
        _fail("Tap selection did not select the starting jigit.")
        return

    # An active move order must treat a friendly unit's position as a destination,
    # not silently replace the current selection.
    battle.call("_action", "move")
    battle.call("_handle_tap", Vector2(680, 820))
    var move_units: Array = battle.get("units")
    if str(move_units[0]["order"]) != "move":
        _fail("Move order on a friendly unit position was interpreted as selection.")
        return
    if battle.get("selected").size() != 1:
        _fail("Move order on a friendly unit position changed the selection.")
        return

    battle.call("_action", "attack_move")
    battle.call("_issue_order_at", Vector2(900, 900))
    var units: Array = battle.get("units")
    if str(units[0]["order"]) != "attack_move":
        _fail("Attack-move order was not applied to selected unit.")
        return

    units[1]["hp"] = 0.0
    battle.set("units", units)
    battle.call("_remove_dead_units")
    if int(battle.get("population")) != 7:
        _fail("Population was not reduced after a friendly casualty.")
        return
    var selection: Array = battle.get("selected")
    if selection.size() != 1 or int(selection[0]) != 0:
        _fail("Selected unit reference was not preserved after casualty cleanup.")
        return

    units = battle.get("units")
    var removed_enemies := 0
    for i in range(units.size()):
        if bool(units[i]["enemy"]) and removed_enemies < 3:
            units[i]["hp"] = 0.0
            removed_enemies += 1
    battle.set("units", units)
    battle.call("_remove_dead_units")

    var player_food_before_ai: int = int(battle.get("resources")["food"])
    battle.call("_ai_tick")
    if int(battle.get("resources")["food"]) != player_food_before_ai:
        _fail("Enemy AI incorrectly spent player resources.")
        return

    units = battle.get("units")
    var enemy_count := 0
    for unit in units:
        if bool(unit["enemy"]):
            enemy_count += 1
    if enemy_count != 8:
        _fail("Enemy AI did not recruit from its own treasury.")
        return

    battle.call("_handle_tap", Vector2(450, 900))
    selection = battle.get("selected")
    if selection.size() != 1:
        _fail("Could not select a starting peasant for gathering test.")
        return
    var peasant_index: int = int(selection[0])
    units = battle.get("units")
    units[peasant_index]["pos"] = Vector2(620, 1080)
    battle.set("units", units)
    var food_before_gather: int = int(battle.get("resources")["food"])
    battle.call("_action", "gather")
    battle.call("_issue_order_at", Vector2(620, 1080))
    battle.call("_process", 1.6)
    if int(battle.get("resources")["food"]) != food_before_gather + 10:
        _fail("Peasant did not gather food from the resource node.")
        return
    var nodes: Array = battle.get("resource_nodes")
    if int(nodes[0]["amount"]) != 890:
        _fail("Food resource node amount was not reduced after gathering.")
        return

    print("PASS: battle scene, recruitment, costs, attack-move, population cleanup, selection remap, independent enemy economy, and worker gathering.")
    quit(0)


func _fail(message: String) -> void:
    push_error("REGRESSION TEST FAILED: " + message)
    quit(1)
