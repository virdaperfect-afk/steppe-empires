extends SceneTree


func _initialize() -> void:
    call_deferred("_run_benchmark")


func _run_benchmark() -> void:
    var packed: PackedScene = load("res://scenes/Battle.tscn")
    if packed == null:
        _fail("Battle scene could not be loaded for the 300-unit benchmark.")
        return
    var battle: Node = packed.instantiate()
    root.add_child(battle)
    await process_frame

    for i in range(139):
        var row := floori(float(i) / 14.0)
        var column := i % 14
        battle.call("_spawn", "spear", Vector2(150.0 + float(column) * 70.0, 1800.0 + float(row) * 70.0), false)
        battle.call("_spawn", "spear", Vector2(2450.0 + float(column) * 70.0, 300.0 + float(row) * 70.0), true)

    if (battle.get("units") as Array).size() != 300:
        _fail("Performance fixture did not create exactly 300 units.")
        return

    var started := Time.get_ticks_msec()
    for frame_index in range(120):
        battle.call("_process", 1.0 / 30.0)
    var elapsed := Time.get_ticks_msec() - started
    print("BENCHMARK: 300 units, 120 simulation frames: %d ms" % elapsed)
    if elapsed > 30000:
        _fail("300-unit simulation exceeded the 30-second headless safety limit.")
        return

    print("PASS: 300-unit simulation benchmark.")
    quit(0)


func _fail(message: String) -> void:
    push_error("PERFORMANCE TEST FAILED: " + message)
    quit(1)
