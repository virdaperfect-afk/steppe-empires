extends SceneTree


func _initialize() -> void:
    call_deferred("_run_tests")


func _run_tests() -> void:
    var economy_script: Script = load("res://scripts/economy/worker_economy.gd")
    if economy_script == null:
        _fail("Worker economy script could not be loaded.")
        return

    var economy: Node = economy_script.new()
    root.add_child(economy)
    if not economy.call("register_resource_node", "wood_1", "wood", 60.0, Vector2(6.0, 0.0)):
        _fail("Valid wood resource node was rejected.")
        return
    if economy.call("register_resource_node", "bad_resource", "crystal", 20.0, Vector2(2.0, 0.0)):
        _fail("Unknown resource type was accepted.")
        return
    if not economy.call("add_worker", "worker_1", Vector2.ZERO, 10.0, 2.0, 4.0):
        _fail("Valid worker could not be created.")
        return
    if economy.call("add_worker", "worker_1", Vector2.ZERO):
        _fail("Duplicate worker ID was accepted.")
        return
    if not economy.call("assign_worker", "worker_1", "wood_1"):
        _fail("Worker could not be assigned to a valid resource node.")
        return
    if economy.call("assign_worker", "worker_missing", "wood_1"):
        _fail("Missing worker assignment was accepted.")
        return

    var initial_wood := float(economy.get("stockpile")["wood"])
    economy.call("advance_simulation", 0.0)
    if float(economy.get("stockpile")["wood"]) != initial_wood:
        _fail("Zero-delta simulation unexpectedly changed the stockpile.")
        return

    for step in range(300):
        economy.call("advance_simulation", 0.1)

    var stockpile: Dictionary = economy.get("stockpile")
    var nodes: Dictionary = economy.get("resource_nodes")
    var workers: Dictionary = economy.get("workers")
    var worker: Dictionary = workers["worker_1"]
    if float(stockpile["wood"]) <= initial_wood:
        _fail("Worker did not deliver gathered wood to the stockpile.")
        return
    if float(nodes["wood_1"]["amount"]) >= 60.0:
        _fail("Worker did not consume resources from the node.")
        return
    if float(worker["cargo"]) < 0.0 or float(worker["cargo"]) > float(worker["capacity"]) + 0.0001:
        _fail("Worker cargo exceeded its capacity bounds.")
        return

    economy.queue_free()
    print("PASS: worker assignment, resource validation, gathering, capacity limits, delivery, and stockpile accounting.")
    quit(0)


func _fail(message: String) -> void:
    push_error("WORKER ECONOMY TEST FAILED: " + message)
    quit(1)
