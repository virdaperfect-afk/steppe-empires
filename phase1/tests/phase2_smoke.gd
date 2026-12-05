extends SceneTree

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    var packed: PackedScene = load("res://scenes/Battle_Phase2.tscn")
    if packed == null:
        push_error("Phase 2 smoke: scene failed to load")
        quit(1)
        return
    var battle = packed.instantiate()
    root.add_child(battle)
    await process_frame
    var manager = battle.get_node_or_null("Phase2Manager")
    if manager == null:
        push_error("Phase 2 smoke: manager node missing")
        quit(1)
        return
    var defs: Dictionary = battle.get("unit_defs")
    for kind in ["ram", "light_cannon", "heavy_cannon"]:
        if not defs.has(kind):
            push_error("Phase 2 smoke: missing siege unit " + kind)
            quit(1)
            return
    var gate_found := false
    for building in battle.get("buildings"):
        if building.kind == "gate":
            gate_found = true
    if not gate_found:
        push_error("Phase 2 smoke: city gate missing")
        quit(1)
        return
    if float(manager.get("city_loyalty")) < 0.0 or float(manager.get("city_loyalty")) > 100.0:
        push_error("Phase 2 smoke: invalid loyalty")
        quit(1)
        return
    if bool(manager.call("_surrender_available")):
        push_error("Phase 2 smoke: Bukhara should not capitulate at full strength")
        quit(1)
        return
    var fake_siege: Dictionary = {"pos": Vector2.ZERO}
    var fake_buildings: Array = [
        {"id": 1, "enemy": true, "hp": 0.0, "pos": Vector2(10, 0)},
        {"id": 2, "enemy": true, "hp": 100.0, "pos": Vector2(20, 0)}
    ]
    if int(manager.call("_nearest_live_enemy_building", fake_siege, fake_buildings)) != 1:
        push_error("Phase 2 smoke: siege did not skip destroyed building")
        quit(1)
        return
    var initial_units: int = (battle.get("units") as Array).size()
    manager.call("_recruit_siege", "ram")
    if (battle.get("units") as Array).size() != initial_units + 1:
        push_error("Phase 2 smoke: ram recruitment failed")
        quit(1)
        return
    var before_loyalty := float(manager.get("city_loyalty"))
    manager.call("_cycle_governor")
    if float(manager.get("city_loyalty")) >= before_loyalty:
        push_error("Phase 2 smoke: governor replacement must reduce loyalty")
        quit(1)
        return
    print("PHASE2_SMOKE_OK: scene, manager, siege units, gate, capitulation thresholds, ram recruitment and governor change")
    quit(0)
