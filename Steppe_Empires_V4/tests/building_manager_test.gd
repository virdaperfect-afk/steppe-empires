extends SceneTree


func _initialize() -> void:
    call_deferred("_run_tests")


func _run_tests() -> void:
    var economy_script: Script = load("res://scripts/economy/worker_economy.gd")
    var manager_script: Script = load("res://scripts/buildings/building_manager.gd")
    if economy_script == null or manager_script == null:
        _fail("Economy or building manager script could not be loaded.")
        return

    var economy: Node = economy_script.new()
    var manager: Node = manager_script.new()
    root.add_child(economy)
    root.add_child(manager)
    if not manager.call("configure", economy):
        _fail("Building manager rejected a valid economy.")
        return

    var initial_wood := float(economy.get("stockpile")["wood"])
    var initial_stockpile: Dictionary = economy.get("stockpile")
    initial_stockpile["wood"] = 0.0
    economy.set("stockpile", initial_stockpile)
    if manager.call("start_construction", "house_unaffordable", "house", Vector2(8.0, 4.0)):
        _fail("Construction without enough wood was accepted.")
        return
    if float(economy.get("stockpile")["wood"]) != 0.0:
        _fail("Failed construction changed the stockpile.")
        return
    initial_stockpile["wood"] = initial_wood
    economy.set("stockpile", initial_stockpile)

    if not manager.call("start_construction", "house_1", "house", Vector2(-18.0, 5.0)):
        _fail("Affordable house construction was rejected.")
        return
    if manager.call("start_construction", "house_1", "house", Vector2.ZERO):
        _fail("Duplicate building ID was accepted.")
        return
    var stockpile: Dictionary = economy.get("stockpile")
    if not is_equal_approx(float(stockpile["wood"]), initial_wood - 40.0):
        _fail("House construction did not deduct wood cost.")
        return
    if not is_equal_approx(float(stockpile["stone"]), 80.0):
        _fail("House construction did not deduct stone cost.")
        return

    manager.call("advance_simulation", 6.0)
    if float(manager.call("get_building_progress", "house_1")) < 0.49:
        _fail("Construction progress did not advance.")
        return
    manager.call("advance_simulation", 6.0)
    var buildings: Dictionary = manager.get("buildings")
    if String(buildings["house_1"]["status"]) != "complete":
        _fail("House did not complete at its required build time.")
        return
    if manager.call("start_construction", "bad_1", "castle", Vector2.ZERO):
        _fail("Unknown building type was accepted.")
        return

    economy.queue_free()
    manager.queue_free()
    print("PASS: building recipes, affordability, atomic costs, duplicate protection, progress, and completion.")
    quit(0)


func _fail(message: String) -> void:
    push_error("BUILDING MANAGER TEST FAILED: " + message)
    quit(1)
