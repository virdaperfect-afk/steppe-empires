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

    # Phase 2 must not award victory just because surviving defenders moved away from the palace.
    var buildings_for_victory: Array = battle.get("buildings")
    var palace_building: Dictionary = {}
    for building in buildings_for_victory:
        if bool(building.enemy) and str(building.kind) == "palace":
            palace_building = building
            break
    var original_palace_hp: float = float(palace_building.hp)
    palace_building.hp = 0.0
    var units_for_victory: Array = battle.get("units")
    var saved_enemy_positions: Dictionary = {}
    for unit in units_for_victory:
        if bool(unit.enemy):
            saved_enemy_positions[int(unit.id)] = unit.pos
            unit.pos = Vector2(3500, 3500)
    battle.call("_check_victory")
    if str(battle.get("game_state")) == "victory":
        push_error("Phase 2 smoke: victory triggered while enemy defenders were still alive")
        quit(1)
        return
    palace_building.hp = original_palace_hp
    for unit in units_for_victory:
        if bool(unit.enemy):
            unit.pos = saved_enemy_positions[int(unit.id)]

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
    # Siege recruitment must respect the same population cap as ordinary units.
    var population_before_cap_test: int = int(battle.get("population"))
    battle.set("population", int(battle.get("population_limit")))
    var units_before_cap_test: int = (battle.get("units") as Array).size()
    var resources_before_cap_test: Dictionary = (battle.get("player_resources") as Dictionary).duplicate(true)
    manager.call("_recruit_siege", "ram")
    if (battle.get("units") as Array).size() != units_before_cap_test or battle.get("player_resources") != resources_before_cap_test:
        push_error("Phase 2 smoke: siege recruitment bypassed the population cap")
        quit(1)
        return
    battle.set("population", population_before_cap_test)

    var original_governor: int = int(manager.get("governor_index"))
    var original_tax: int = int(manager.get("tax_level"))
    var loyalty_before_occupation: float = float(manager.get("city_loyalty"))
    manager.call("_cycle_governor")
    manager.call("_cycle_tax")
    if int(manager.get("governor_index")) != original_governor or int(manager.get("tax_level")) != original_tax or float(manager.get("city_loyalty")) != loyalty_before_occupation:
        push_error("Phase 2 smoke: city governance was available before capture")
        quit(1)
        return

    # Trigger an actual honorable surrender and verify that city civilians are neutralized too.
    battle.call("_spawn_unit", "peasant", Vector2(640, 2048), true)
    var surrender_peasant_id := -1
    for unit in battle.get("units"):
        if bool(unit.enemy) and str(unit.kind) == "peasant":
            surrender_peasant_id = int(unit.id)
    manager.set("city_food", 0.0)
    manager.call("_accept_honorable")
    if not bool(manager.get("city_captured")) or int(manager.call("_enemy_garrison_count")) != 0:
        push_error("Phase 2 smoke: honorable surrender did not capture the city and disarm the garrison")
        quit(1)
        return
    var neutral_peasant_found := false
    for unit in battle.get("units"):
        if int(unit.id) == surrender_peasant_id:
            neutral_peasant_found = not bool(unit.enemy) and bool(unit.get("neutral", false))
    if not neutral_peasant_found:
        push_error("Phase 2 smoke: surrendered city peasants remained hostile")
        quit(1)
        return

    var before_loyalty := float(manager.get("city_loyalty"))
    manager.call("_cycle_governor")
    if float(manager.get("city_loyalty")) >= before_loyalty:
        push_error("Phase 2 smoke: governor replacement must reduce loyalty after capture")
        quit(1)
        return

    # Surrender actions must not be repeatable after the city is captured.
    var units_before_actions: int = (battle.get("units") as Array).size()
    manager.call("_accept_unconditional")
    if (battle.get("units") as Array).size() != units_before_actions:
        push_error("Phase 2 smoke: surrender was applied a second time after capture")
        quit(1)
        return

    # Plunder is a one-time action and must not duplicate the gold reward.
    var resources: Dictionary = battle.get("player_resources")
    var gold_before: int = int(resources.get("gold", 0))
    manager.call("_plunder_city")
    manager.call("_plunder_city")
    resources = battle.get("player_resources")
    if int(resources.get("gold", 0)) != gold_before + 300 or not bool(manager.get("city_plundered")):
        push_error("Phase 2 smoke: city plunder reward was repeatable or missing")
        quit(1)
        return

    # Captured cities must stop spawning enemy reinforcements.
    var no_units: Array[Dictionary] = []
    battle.set("units", no_units)
    battle.set("enemy_reinforcements_remaining", 8)
    battle.set("enemy_reinforcement_clock", 18.0)
    battle.call("_ai_tick")
    if (battle.get("units") as Array).size() != 0:
        push_error("Phase 2 smoke: enemy reinforcements continued after city capture")
        quit(1)
        return

    # Destroyed walls must reduce the integrity ratio even after their nodes are removed.
    var live_buildings: Array = battle.get("buildings")
    for building in live_buildings:
        if bool(building.enemy) and str(building.kind) == "wall":
            building.hp = 0.0
    battle.call("_remove_destroyed_buildings")
    if float(manager.call("_wall_integrity_ratio")) >= 0.4:
        push_error("Phase 2 smoke: destroyed walls were not reflected in integrity ratio")
        quit(1)
        return

    # The post-capture hold objective must eventually end the scenario in victory.
    manager.set("city_loyalty", 60.0)
    manager.set("rebellion_active", false)
    manager.set("consolidation_time", 59.0)
    manager.call("_update_city")
    if str(battle.get("game_state")) != "victory":
        push_error("Phase 2 smoke: successful city consolidation did not trigger victory")
        quit(1)
        return

    # Destroying the palace by siege must also neutralize and evacuate remaining civilians.
    var siege_battle = packed.instantiate()
    root.add_child(siege_battle)
    await process_frame
    var siege_manager = siege_battle.get_node_or_null("Phase2Manager")
    if siege_manager == null:
        push_error("Phase 2 smoke: second siege manager missing")
        quit(1)
        return
    siege_battle.call("_spawn_unit", "peasant", Vector2(640, 2048), true)
    var siege_units: Array = siege_battle.get("units")
    var civilian_id := -1
    for unit in siege_units:
        if bool(unit.enemy) and str(unit.kind) == "peasant":
            civilian_id = int(unit.id)
        elif bool(unit.enemy):
            unit.hp = 0.0
    siege_battle.call("_remove_dead_units")
    var siege_buildings: Array = siege_battle.get("buildings")
    for building in siege_buildings:
        if bool(building.enemy) and str(building.kind) == "palace":
            building.hp = 0.0
    siege_manager.call("_update_city")
    if not bool(siege_manager.get("city_captured")):
        push_error("Phase 2 smoke: destroyed palace with no garrison did not capture city")
        quit(1)
        return
    var civilians_neutralized := false
    for unit in siege_battle.get("units"):
        if int(unit.id) == civilian_id:
            civilians_neutralized = not bool(unit.enemy) and bool(unit.get("neutral", false))
    if not civilians_neutralized:
        push_error("Phase 2 smoke: siege capture left hostile civilians in the city")
        quit(1)
        return

    print("PHASE2_SMOKE_OK: siege, surrender, capture, civilian evacuation, one-time plunder, finite reinforcements and consolidation victory")
    quit(0)
