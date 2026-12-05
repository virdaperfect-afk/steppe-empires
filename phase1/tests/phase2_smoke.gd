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
    if float(manager.get("city_loyalty")) < 0.0:
        push_error("Phase 2 smoke: invalid loyalty")
        quit(1)
        return
    print("PHASE2_SMOKE_OK: scene, manager, siege units, city gate and loyalty state")
    quit(0)
