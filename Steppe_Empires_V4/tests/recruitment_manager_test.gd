extends SceneTree


func _initialize() -> void:
    call_deferred("_run_tests")


func _run_tests() -> void:
    var economy_script: Script = load("res://scripts/economy/worker_economy.gd")
    var buildings_script: Script = load("res://scripts/buildings/building_manager.gd")
    var recruitment_script: Script = load("res://scripts/army/recruitment_manager.gd")
    if economy_script == null or buildings_script == null or recruitment_script == null:
        _fail("A required economy, building, or recruitment script could not be loaded.")
        return

    var economy: Node = economy_script.new()
    var buildings: Node = buildings_script.new()
    var recruitment: Node = recruitment_script.new()
    root.add_child(economy)
    root.add_child(buildings)
    root.add_child(recruitment)
    if not buildings.call("configure", economy) or not recruitment.call("configure", economy, buildings):
        _fail("Managers could not be configured.")
        return

    if recruitment.call("enqueue_recruit", "spear"):
        _fail("Recruitment was allowed without completed barracks.")
        return

    if not buildings.call("start_construction", "barracks_test", "barracks", Vector2.ZERO):
        _fail("Affordable barracks construction was rejected.")
        return
    buildings.call("advance_simulation", 24.0)
    if not recruitment.call("has_operational_barracks"):
        _fail("Completed barracks were not recognized.")
        return

    var initial_food := float(economy.get("stockpile")["food"])
    if not recruitment.call("enqueue_recruit", "spear"):
        _fail("Affordable spear recruitment was rejected.")
        return
    if not is_equal_approx(float(economy.get("stockpile")["food"]), initial_food - 20.0):
        _fail("Recruitment did not deduct food cost.")
        return
    if recruitment.call("enqueue_recruit", "invalid_unit"):
        _fail("Unknown unit type was accepted.")
        return

    recruitment.call("advance_simulation", 4.0)
    if recruitment.call("get_queue_size") != 1:
        _fail("Unit completed before its training duration.")
        return
    recruitment.call("advance_simulation", 4.0)
    if recruitment.call("get_queue_size") != 0:
        _fail("Training queue did not clear after completion.")
        return

    recruitment.queue_free()
    buildings.queue_free()
    economy.queue_free()
    print("PASS: barracks requirement, unit recipes, resource costs, training duration, and queue completion.")
    quit(0)


func _fail(message: String) -> void:
    push_error("RECRUITMENT TEST FAILED: " + message)
    quit(1)
