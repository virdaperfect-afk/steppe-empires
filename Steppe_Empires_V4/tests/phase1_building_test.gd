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

    var starting_food := int(battle.get("resources")["food"])
    var starting_wood := int(battle.get("resources")["wood"])
    var starting_limit := int(battle.get("population_limit"))
    var builder_selection: Array[int] = [2]
    battle.set("selected", builder_selection)
    battle.call("_begin_build", "house")
    battle.call("_issue_order_at", Vector2(760, 2920))

    var buildings: Array = battle.get("buildings")
    var house_index := -1
    for i in range(buildings.size()):
        if str(buildings[i]["kind"]) == "house" and not bool(buildings[i]["enemy"]):
            house_index = i
    if house_index < 0:
        _fail("House placement did not create a construction site.")
        return
    if int(battle.get("resources")["wood"]) != starting_wood - 80:
        _fail("House construction did not deduct its wood cost.")
        return

    var units: Array = battle.get("units")
    units[2]["pos"] = Vector2(760, 2920)
    battle.set("units", units)
    battle.call("_update_construction", 18.0)
    buildings = battle.get("buildings")
    if not bool(buildings[house_index]["completed"]):
        _fail("House did not complete after its construction time.")
        return
    if int(battle.get("population_limit")) != starting_limit + 10:
        _fail("Completed house did not increase population capacity by ten.")
        return

    builder_selection = [2]
    battle.set("selected", builder_selection)
    battle.call("_begin_build", "barracks")
    battle.call("_issue_order_at", Vector2(980, 2920))
    buildings = battle.get("buildings")
    var barracks_index := -1
    for i in range(buildings.size()):
        if str(buildings[i]["kind"]) == "barracks" and not bool(buildings[i]["enemy"]):
            barracks_index = i
    if barracks_index < 0:
        _fail("Barracks placement did not create a construction site.")
        return

    units = battle.get("units")
    units[2]["pos"] = Vector2(980, 2920)
    battle.set("units", units)
    battle.call("_update_construction", 24.0)
    buildings = battle.get("buildings")
    if not bool(buildings[barracks_index]["completed"]):
        _fail("Barracks did not complete after construction.")
        return

    var smithy_id := int(battle.call("_add_building", "smithy", Vector2(1240, 2920), false, false))
    if smithy_id < 0:
        _fail("Smithy construction site could not be created.")
        return
    units = battle.get("units")
    units[2]["pos"] = Vector2(1240, 2920)
    units[2]["build_id"] = smithy_id
    units[2]["order"] = "build"
    battle.set("units", units)
    battle.call("_update_construction", 22.0)
    if not bool(battle.get("player_upgrades")["steel_tips"]):
        _fail("Completed smithy did not unlock the steel arrowhead upgrade.")
        return

    var population_before := int(battle.get("population"))
    battle.call("_hire", "spear")
    if int(battle.get("population")) != population_before:
        _fail("Completed barracks spawned a spearman before training finished.")
        return
    if (battle.get("recruitment_queue") as Array).size() != 1:
        _fail("Completed barracks did not unlock the spearman training queue.")
        return
    if int(battle.get("resources")["food"]) != starting_food - 60:
        _fail("Spearman recruitment did not deduct its food cost.")
        return
    battle.call("_process_recruitment", 12.0)
    if int(battle.get("population")) != population_before + 1:
        _fail("Trained spearman did not join the army after twelve seconds.")
        return

    print("PASS: Phase 1 house, barracks and smithy construction, steel arrowhead upgrade, resource costs, population capacity, and timed recruitment.")
    quit(0)


func _fail(message: String) -> void:
    push_error("PHASE 1 BUILDING TEST FAILED: " + message)
    quit(1)
