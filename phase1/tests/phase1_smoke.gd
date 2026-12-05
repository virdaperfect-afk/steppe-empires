extends SceneTree

func _initialize() -> void:
    call_deferred("_run_smoke")

func _run_smoke() -> void:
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

    battle.call("_set_unit_path", units[0], Vector2(640, 2048))
    if units[0].path.is_empty():
        push_error("Smoke test: path to Bukhara through the ford was not found")
        quit(1)
        return

    print("PHASE1_SMOKE_OK: scene, starting armies, selection, gathering, construction, A* ford route")
    quit(0)
