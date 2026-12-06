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

    var benchmark_units: Array = battle.get("units")
    var friendly_movers := 0
    var enemy_movers := 0
    for unit_index in range(benchmark_units.size()):
        var benchmark_unit: Dictionary = benchmark_units[unit_index]
        benchmark_unit["order"] = "idle"
        benchmark_unit["retreated"] = true
        benchmark_unit["target"] = benchmark_unit["pos"]
        benchmark_unit["target_scan_ready"] = true
        benchmark_unit["combat_target_index"] = -1
        if not bool(benchmark_unit["enemy"]) and str(benchmark_unit["kind"]) != "peasant" and friendly_movers < 100:
            benchmark_unit["order"] = "attack_move"
            benchmark_unit["retreated"] = false
            benchmark_unit["target"] = Vector2(3500.0, 900.0)
            benchmark_unit["target_scan_ready"] = false
            friendly_movers += 1
        elif bool(benchmark_unit["enemy"]) and str(benchmark_unit["kind"]) != "peasant" and enemy_movers < 100:
            benchmark_unit["order"] = "attack_move"
            benchmark_unit["retreated"] = false
            benchmark_unit["target"] = Vector2(650.0, 3000.0)
            benchmark_unit["target_scan_ready"] = false
            enemy_movers += 1
        benchmark_units[unit_index] = benchmark_unit
    battle.set("units", benchmark_units)

    if benchmark_units.size() != 300:
        _fail("Performance fixture did not create exactly 300 units.")
        return

    var started := Time.get_ticks_msec()
    for frame_index in range(2):
        battle.set("ai_timer", 0.0)
        battle.call("_process", 1.0 / 30.0)
    var elapsed := Time.get_ticks_msec() - started
    print("BENCHMARK: 300 units (200 moving), 2 simulation frames: %d ms" % elapsed)
    if elapsed > 30000:
        _fail("300-unit simulation exceeded the 30-second headless safety limit.")
        return

    print("PASS: 300-unit simulation benchmark.")
    quit(0)


func _fail(message: String) -> void:
    push_error("PERFORMANCE TEST FAILED: " + message)
    quit(1)
