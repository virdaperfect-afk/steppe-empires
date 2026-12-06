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

    var enemy_fame_multiplier := float(battle.call("_opening_fame_damage_multiplier", {"enemy": true}, 0.0))
    if not is_equal_approx(enemy_fame_multiplier, 1.0):
        _fail("Enemy units must not receive the player's Fame opening damage bonus.")
        return

    if battle.get("units").size() != 22:
        _fail("Expected 22 starting units: 7 player units, 12 Bukhara defenders, and 3 Bukhara workers.")
        return
    if int(battle.get("population")) != 7:
        _fail("Starting player population should be 7.")
        return
    var starting_units: Array = battle.get("units")
    var starting_enemy_spears := 0
    var starting_enemy_archers := 0
    for starting_unit in starting_units:
        if not bool(starting_unit["enemy"]):
            continue
        if str(starting_unit["kind"]) == "spear":
            starting_enemy_spears += 1
        elif str(starting_unit["kind"]) == "archer":
            starting_enemy_archers += 1
    if starting_enemy_spears != 8 or starting_enemy_archers != 4:
        _fail("Bukhara must start with 8 spearmen and 4 archers.")
        return

    var wall_test_archer: Dictionary = {}
    var protected_starting_archers := 0
    for starting_unit in starting_units:
        if not bool(starting_unit["enemy"]) or str(starting_unit["kind"]) != "archer":
            continue
        if is_equal_approx(float(battle.call("_wall_incoming_damage_multiplier", starting_unit)), 0.75):
            protected_starting_archers += 1
        if wall_test_archer.is_empty():
            wall_test_archer = starting_unit.duplicate(true)
    if protected_starting_archers != 4:
        _fail("All four starting Bukhara archers must be stationed behind intact wall sections.")
        return
    if wall_test_archer.is_empty():
        _fail("Could not find a Bukhara archer for wall-defense test.")
        return
    var enemy_walls: Array = battle.get("buildings")
    var wall_position := Vector2.ZERO
    var wall_index := -1
    for wall_i in range(enemy_walls.size()):
        if bool(enemy_walls[wall_i]["enemy"]) and str(enemy_walls[wall_i]["kind"]) == "wall" and float(enemy_walls[wall_i]["hp"]) > 0.0:
            wall_position = Vector2(enemy_walls[wall_i]["pos"])
            wall_index = wall_i
            break
    if wall_index < 0:
        _fail("Bukhara's starting defensive wall was not created.")
        return
    wall_test_archer["pos"] = wall_position
    if not is_equal_approx(float(battle.call("_wall_incoming_damage_multiplier", wall_test_archer)), 0.75):
        _fail("An archer behind an intact friendly wall must take 25% less incoming projectile damage.")
        return
    enemy_walls[wall_index]["hp"] = 0.0
    battle.set("buildings", enemy_walls)
    if not is_equal_approx(float(battle.call("_wall_incoming_damage_multiplier", wall_test_archer)), 1.0):
        _fail("A breached wall must no longer reduce incoming damage to its archer.")
        return
    # Restore the fixture so the remaining regression suite sees the original fort.
    enemy_walls[wall_index]["hp"] = enemy_walls[wall_index]["max_hp"]
    battle.set("buildings", enemy_walls)

    var perimeter_wall_count := 0
    var vertical_wall_count := 0
    for perimeter_building in enemy_walls:
        if bool(perimeter_building["enemy"]) and str(perimeter_building["kind"]) == "wall":
            perimeter_wall_count += 1
            if is_equal_approx(absf(float(perimeter_building.get("rotation", 0.0))), PI * 0.5):
                vertical_wall_count += 1
    if perimeter_wall_count != 12 or vertical_wall_count != 6:
        _fail("Bukhara must have a twelve-section rectangular wall ring with correctly rotated flank walls.")
        return
    var perimeter_navigation: AStarGrid2D = battle.get("navigation_grid")
    var gate_cell: Vector2i = battle.call("_world_to_grid", Vector2(3500.0, 1150.0))
    var south_wall_cell: Vector2i = battle.call("_world_to_grid", Vector2(3300.0, 1150.0))
    if perimeter_navigation.is_point_solid(gate_cell):
        _fail("The central southern gate passage must remain open to unit navigation.")
        return
    if not perimeter_navigation.is_point_solid(south_wall_cell):
        _fail("The southern wall sections must block movement beside the gate.")
        return
    var gate_path: Array = battle.call("_find_path", Vector2(3500.0, 1300.0), Vector2(3500.0, 900.0))
    var gate_path_uses_passage := false
    for path_point in gate_path:
        if absf(Vector2(path_point).x - 3500.0) <= 128.0 and absf(Vector2(path_point).y - 1150.0) <= 128.0:
            gate_path_uses_passage = true
            break
    if not gate_path_uses_passage:
        _fail("Pathfinding must route an approaching army through Bukhara's open southern gate.")
        return
    var fortress_snapshot: Dictionary = battle.call("_city_siege_snapshot")
    if int(fortress_snapshot.get("wall_segments_total", 0)) != 12:
        _fail("The city siege snapshot must count all twelve wall sections.")
        return

    var enemy_worker_indices: Array[int] = []
    for i in range(starting_units.size()):
        if bool(starting_units[i]["enemy"]) and str(starting_units[i]["kind"]) == "peasant":
            enemy_worker_indices.append(i)
    if enemy_worker_indices.size() != 3:
        _fail("Bukhara must start with three economic workers.")
        return
    var enemy_food_worker := -1
    for worker_index in enemy_worker_indices:
        if int(starting_units[worker_index].get("gather_node", -1)) == 3:
            enemy_food_worker = worker_index
            break
    if enemy_food_worker < 0:
        _fail("Bukhara food worker was not assigned to its food field.")
        return
    var enemy_nodes: Array = battle.get("resource_nodes")
    var enemy_food_before := int(battle.get("enemy_resources")["food"])
    var enemy_food_node_before := float(enemy_nodes[3]["amount"])
    starting_units[enemy_food_worker]["pos"] = enemy_nodes[3]["pos"]
    starting_units[enemy_food_worker]["gather_timer"] = 0.0
    battle.set("units", starting_units)
    # Isolate the worker-harvest check from the separate 0.4s strategic AI tick.
    battle.set("ai_timer", -1.6)
    battle.call("_process", 1.6)
    battle.set("ai_timer", 0.0)
    if int(battle.get("enemy_resources")["food"]) != enemy_food_before + 10:
        _fail("Bukhara worker did not deposit gathered food into the enemy treasury.")
        return
    enemy_nodes = battle.get("resource_nodes")
    if not is_equal_approx(float(enemy_nodes[3]["amount"]), enemy_food_node_before - 10.0):
        _fail("Bukhara worker did not deplete the food field while gathering.")
        return
    enemy_nodes[3]["amount"] = 0.0
    battle.set("resource_nodes", enemy_nodes)
    battle.call("_assign_enemy_workers")
    var reassigned_workers: Array = battle.get("units")
    var reassigned_node := int(reassigned_workers[enemy_food_worker].get("gather_node", -1))
    if str(reassigned_workers[enemy_food_worker]["order"]) != "gather" or reassigned_node < 3 or reassigned_node >= enemy_nodes.size() or float(enemy_nodes[reassigned_node]["amount"]) <= 0.0 or str(enemy_nodes[reassigned_node]["type"]) == "food":
        _fail("Bukhara worker did not switch to a remaining resource after its food field was exhausted.")
        return
    # Restore the fixture so later tests begin with the documented three-worker economy.
    enemy_nodes[3]["amount"] = enemy_food_node_before - 10.0
    reassigned_workers[enemy_food_worker]["order"] = "gather"
    reassigned_workers[enemy_food_worker]["gather_node"] = 3
    reassigned_workers[enemy_food_worker]["gather_timer"] = 0.0
    reassigned_workers[enemy_food_worker]["target"] = enemy_nodes[3]["pos"]
    battle.set("resource_nodes", enemy_nodes)
    battle.set("units", reassigned_workers)


    battle.call("_select_rectangle", Vector2(400, 2900), Vector2(800, 3220))
    var initial_group_selection: Array = battle.get("selected")
    if initial_group_selection.is_empty():
        _fail("Control group test could not select the starting player units.")
        return
    var grouped_units: Array = battle.get("units")
    var grouped_ids: Array[int] = []
    for selected_index in initial_group_selection:
        grouped_ids.append(int(grouped_units[selected_index]["id"]))
    battle.call("_handle_control_group_key", KEY_1, true)
    var saved_groups: Dictionary = battle.get("control_groups")
    if not saved_groups.has(1) or (saved_groups[1] as Array).size() != grouped_ids.size():
        _fail("Control group 1 did not save selected unit identities: " + str(saved_groups))
        return
    var first_group_position: Vector2 = grouped_units[initial_group_selection[0]]["pos"]
    battle.call("_select_rectangle", first_group_position - Vector2(10, 10), first_group_position + Vector2(10, 10))
    battle.call("_handle_control_group_key", KEY_1, false)
    var restored_group: Array = battle.get("selected")
    if restored_group.size() != grouped_ids.size():
        _fail("Control group 1 did not restore all saved units. Expected " + str(grouped_ids.size()) + " saved units; saved IDs: " + str(saved_groups[1]) + "; restored: " + str(restored_group))
        return
    for i in range(restored_group.size()):
        if int(battle.get("units")[restored_group[i]]["id"]) != grouped_ids[i]:
            _fail("Control group selection did not preserve stable unit identities.")
            return

    battle.call("_select_rectangle", Vector2(640, 2990), Vector2(660, 3010))
    battle.call("_select_rectangle", Vector2(700, 3050), Vector2(720, 3070), true)
    var additive_selection: Array = battle.get("selected")
    if additive_selection.size() != 2:
        _fail("Shift-style additive selection did not preserve the first selected unit.")
        return
    battle.call("_action", "select_all")
    if (battle.get("selected") as Array).size() != 2:
        _fail("Select army button did not select all friendly combat units.")
        return

    var worker_units: Array = battle.get("units")
    worker_units[2]["pos"] = Vector2(1000, 1000)
    worker_units[7]["pos"] = Vector2(1200, 1000)
    worker_units[2]["order"] = "idle"
    worker_units[7]["order"] = "idle"
    battle.set("units", worker_units)
    battle.call("_process", 0.1)
    worker_units = battle.get("units")
    if worker_units[2]["pos"] != Vector2(1000, 1000):
        _fail("Idle peasant incorrectly charged an enemy instead of staying at its post.")
        return

    worker_units[7]["pos"] = Vector2(1500, 1000)
    battle.set("units", worker_units)
    battle.call("_spawn", "archer", Vector2(1400, 1000), false)
    var archer_units: Array = battle.get("units")
    var archer_index := archer_units.size() - 1
    archer_units[archer_index]["cooldown"] = 0.0
    var target_hp_before: float = float(archer_units[7]["hp"])
    battle.set("units", archer_units)
    battle.call("_process", 0.01)
    if battle.get("projectiles").size() != 1:
        _fail("Archer did not launch a projectile when an enemy was in range.")
        return
    var launched_projectile: Dictionary = battle.get("projectiles")[0]
    if not is_equal_approx(float(launched_projectile["speed"]), 280.0):
        _fail("Archer projectile speed does not match the Phase 1 specification.")
        return
    archer_units = battle.get("units")
    if not is_equal_approx(float(archer_units[archer_index]["cooldown"]), 1.4):
        _fail("Archer reload interval does not match the Phase 1 specification.")
        return
    if float(archer_units[7]["hp"]) != target_hp_before:
        _fail("Archer projectile dealt damage before reaching its target.")
        return
    battle.call("_process", 0.5)
    archer_units = battle.get("units")
    if float(archer_units[7]["hp"]) >= target_hp_before:
        _fail("Archer projectile failed to damage its target on impact.")
        return
    archer_units[7]["pos"] = Vector2(1440, 1000)
    archer_units[archer_index]["pos"] = Vector2(1400, 1000)
    archer_units[archer_index]["order"] = "attack_move"
    battle.set("units", archer_units)
    var archer_position_before := Vector2(archer_units[archer_index]["pos"])
    var threat_position_before := Vector2(archer_units[7]["pos"])
    var retreat_direction := (archer_position_before - threat_position_before).normalized()
    battle.call("_process", 0.1)
    archer_units = battle.get("units")
    var archer_displacement := Vector2(archer_units[archer_index]["pos"]) - archer_position_before
    if archer_displacement.dot(retreat_direction) <= 0.0:
        _fail("Archer did not move away from a nearby enemy threat.")
        return
    archer_units[archer_index]["hp"] = 0.0
    battle.set("units", archer_units)
    battle.call("_remove_dead_units")

    var tactical_units: Array = battle.get("units")
    var saved_kind: String = str(tactical_units[0]["kind"])
    var saved_worker_kind: String = str(tactical_units[2]["kind"])
    tactical_units[0]["kind"] = "spear"
    tactical_units[0]["pos"] = Vector2(1000, 1000)
    tactical_units[2]["kind"] = "archer"
    tactical_units[2]["pos"] = Vector2(1300, 1000)
    tactical_units[7]["pos"] = Vector2(1010, 1000)
    tactical_units[8]["pos"] = Vector2(1150, 1000)
    battle.set("units", tactical_units)
    var protected_target: int = int(battle.call("_nearest_enemy", 0, 500.0))
    if protected_target != 8:
        _fail("Spearman did not prioritize an enemy threatening its allied archer.")
        return
    tactical_units = battle.get("units")
    tactical_units[0]["kind"] = saved_kind
    tactical_units[2]["kind"] = saved_worker_kind
    tactical_units[0]["pos"] = Vector2(620, 760)
    tactical_units[2]["pos"] = Vector2(500, 900)
    tactical_units[7]["pos"] = Vector2(1760, 700)
    tactical_units[8]["pos"] = Vector2(1782, 735)
    battle.set("units", tactical_units)

    var cavalry_units: Array = battle.get("units")
    var cavalry_saved_kind: String = str(cavalry_units[0]["kind"])
    cavalry_units[0]["kind"] = "jigit"
    cavalry_units[0]["pos"] = Vector2(1000, 1000)
    cavalry_units[7]["kind"] = "spear"
    cavalry_units[7]["pos"] = Vector2(1030, 1000)
    cavalry_units[8]["kind"] = "archer"
    cavalry_units[8]["pos"] = Vector2(1100, 1000)
    battle.set("units", cavalry_units)
    var cavalry_target: int = int(battle.call("_nearest_enemy", 0, 500.0))
    if cavalry_target != 8:
        _fail("Cavalry did not prioritize the enemy archer as a high-value ranged target.")
        return
    cavalry_units = battle.get("units")
    cavalry_units[0]["kind"] = cavalry_saved_kind
    cavalry_units[0]["pos"] = Vector2(620, 760)
    cavalry_units[7]["kind"] = "spear"
    cavalry_units[7]["pos"] = Vector2(1760, 700)
    cavalry_units[8]["kind"] = "archer"
    cavalry_units[8]["pos"] = Vector2(1782, 735)
    battle.set("units", cavalry_units)

    var counter_units: Array = battle.get("units")
    counter_units[0]["kind"] = "spear"
    counter_units[0]["pos"] = Vector2(1000, 1000)
    counter_units[7]["kind"] = "jigit"
    counter_units[7]["pos"] = Vector2(1100, 1000)
    counter_units[8]["kind"] = "archer"
    counter_units[8]["pos"] = Vector2(1010, 1000)
    battle.set("units", counter_units)
    var counter_target: int = int(battle.call("_nearest_enemy", 0, 500.0))
    if counter_target != 7:
        _fail("Spearman did not prioritize nearby enemy cavalry according to unit counter rules.")
        return
    counter_units = battle.get("units")
    counter_units[0]["kind"] = "jigit"
    counter_units[7]["kind"] = "spear"
    counter_units[8]["kind"] = "archer"
    counter_units[0]["pos"] = Vector2(620, 760)
    counter_units[7]["pos"] = Vector2(1760, 700)
    counter_units[8]["pos"] = Vector2(1782, 735)
    battle.set("units", counter_units)

    var retreating_unit := {"hp": 20.0, "max_hp": 100.0, "retreated": false}
    if not bool(battle.call("_should_retreat", retreating_unit)):
        _fail("Critically wounded unit did not trigger tactical withdrawal.")
        return
    retreating_unit["hp"] = 80.0
    if bool(battle.call("_should_retreat", retreating_unit)):
        _fail("Healthy unit incorrectly triggered tactical withdrawal.")
        return
    retreating_unit["hp"] = 10.0
    retreating_unit["retreated"] = true
    if bool(battle.call("_should_retreat", retreating_unit)):
        _fail("A unit that already withdrew repeatedly triggered retreat.")
        return
    var enemy_rally: Vector2 = battle.call("_retreat_position", true)
    var player_rally: Vector2 = battle.call("_retreat_position", false)
    if enemy_rally.distance_to(Vector2(3500, 1000)) > 1.0 or player_rally.distance_to(Vector2(600, 3000)) > 1.0:
        _fail("Tactical withdrawal rally points were assigned to the wrong side.")
        return

    var recovering_unit := {
        "hp": 30.0, "max_hp": 100.0, "retreated": true,
        "enemy": true, "kind": "spear", "order": "idle", "target": Vector2(3500, 1000)
    }
    var rejoined_early: bool = bool(battle.call("_recover_retreating_unit", recovering_unit, 5.0, 3))
    if rejoined_early or not is_equal_approx(float(recovering_unit["hp"]), 45.0):
        _fail("Withdrawn unit did not recover health gradually before rejoining.")
        return
    var rejoined: bool = bool(battle.call("_recover_retreating_unit", recovering_unit, 5.0, 3))
    if not rejoined or bool(recovering_unit["retreated"]) or recovering_unit["order"] != "attack_move":
        _fail("Recovered unit did not rejoin the battle at the configured health threshold.")
        return
    if Vector2(recovering_unit["target"]).distance_to(battle.call("_enemy_formation_target", "spear", 3)) > 1.0:
        _fail("Recovered enemy unit did not return through its assigned formation lane.")
        return

    var reserve_original_units: Array = (battle.get("units") as Array).duplicate(true)
    var reserve_fixture: Array = reserve_original_units.duplicate(true)
    var enemy_spear_indices: Array[int] = []
    for i in range(reserve_fixture.size()):
        if bool(reserve_fixture[i]["enemy"]) and enemy_spear_indices.size() < 2:
            reserve_fixture[i]["kind"] = "spear"
            enemy_spear_indices.append(i)
    if enemy_spear_indices.size() < 2:
        _fail("Could not prepare two enemy frontline units for reserve test.")
        return
    for i in range(reserve_fixture.size()):
        if bool(reserve_fixture[i]["enemy"]) and str(reserve_fixture[i]["kind"]) == "spear" and not enemy_spear_indices.has(i):
            reserve_fixture[i]["kind"] = "archer"
    battle.set("units", reserve_fixture)
    battle.call("_spawn", "archer", Vector2(1770, 760), true)
    reserve_fixture = (battle.get("units") as Array).duplicate(true)
    var reserve_index := reserve_fixture.size() - 1
    reserve_fixture[reserve_index]["reserve"] = true
    battle.set("units", reserve_fixture)
    if int(battle.call("_enemy_frontline_count")) < 2:
        _fail("Enemy frontline count did not include its active spearmen.")
        return
    battle.call("_ai_tick")
    reserve_fixture = battle.get("units")
    if not bool(reserve_fixture[reserve_index].get("reserve", false)):
        _fail("Enemy reserve deployed before the frontline was weakened.")
        return
    reserve_fixture[enemy_spear_indices[0]]["hp"] = 0.0
    battle.set("units", reserve_fixture)
    battle.call("_ai_tick")
    reserve_fixture = battle.get("units")
    if bool(reserve_fixture[reserve_index].get("reserve", false)) or str(reserve_fixture[reserve_index]["order"]) != "attack_move":
        _fail("Enemy reserve did not deploy after the frontline fell below two spearmen.")
        return
    battle.set("units", reserve_original_units)

    var guard_fixture: Array = reserve_original_units.duplicate(true)
    guard_fixture[7]["kind"] = "spear"
    guard_fixture[7]["pos"] = Vector2(1500, 700)
    guard_fixture[8]["kind"] = "archer"
    guard_fixture[8]["pos"] = Vector2(1600, 760)
    battle.set("units", guard_fixture)
    var expected_guard_position: Vector2 = battle.call("_enemy_archer_guard_position", 7)
    if expected_guard_position.x >= 1600.0 or expected_guard_position.distance_to(Vector2(1600, 760)) < 80.0:
        _fail("Spearman guard position was not placed between the enemy approach and its archer.")
        return
    battle.call("_ai_tick")
    guard_fixture = battle.get("units")
    if Vector2(guard_fixture[7]["target"]).distance_to(expected_guard_position) > 1.0:
        _fail("Enemy spearman did not receive an archer-screen protection order.")
        return
    battle.set("units", reserve_original_units)

    var flank_fixture: Array = reserve_original_units.duplicate(true)
    flank_fixture[0]["kind"] = "jigit"
    flank_fixture[0]["pos"] = Vector2(1510, 1010)
    flank_fixture[7]["kind"] = "jigit"
    flank_fixture[7]["pos"] = Vector2(1660, 1000)
    battle.set("units", flank_fixture)
    var detected_flanker: int = int(battle.call("_enemy_flank_threat_index", 7, 420.0))
    if detected_flanker != 0:
        _fail("Enemy cavalry failed to detect a player unit breaking through the flank.")
        return
    battle.call("_ai_tick")
    flank_fixture = battle.get("units")
    if Vector2(flank_fixture[7]["target"]).distance_to(Vector2(1510, 1010)) > 1.0 or str(flank_fixture[7]["order"]) != "attack_move":
        _fail("Enemy cavalry did not receive an interception order against the flank breach.")
        return
    var reinforced_flank_fixture: Array = reserve_original_units.duplicate(true)
    reinforced_flank_fixture[0]["kind"] = "jigit"
    reinforced_flank_fixture[0]["pos"] = Vector2(1510, 1010)
    reinforced_flank_fixture[7]["kind"] = "jigit"
    reinforced_flank_fixture[7]["pos"] = Vector2(1660, 1000)
    reinforced_flank_fixture[9]["kind"] = "spear"
    reinforced_flank_fixture[9]["pos"] = Vector2(1660, 1040)
    reinforced_flank_fixture[14]["kind"] = "archer"
    reinforced_flank_fixture[14]["pos"] = Vector2(1770, 850)
    reinforced_flank_fixture[14]["reserve"] = true
    battle.set("units", reinforced_flank_fixture)
    var reinforced_detected_flanker: int = int(battle.call("_enemy_flank_threat_index", 7, 420.0))
    if reinforced_detected_flanker != 0:
        _fail("Enemy cavalry failed to detect a player unit breaking through the flank.")
        return
    var expected_guard: Vector2 = battle.call("_enemy_flank_guard_position", 9, 0)
    if expected_guard.distance_to(Vector2(1510, 1010)) >= Vector2(1660, 1040).distance_to(Vector2(1510, 1010)):
        _fail("Spearman did not choose a defensive position between the enemy line and the flank threat.")
        return
    battle.call("_ai_tick")
    reinforced_flank_fixture = battle.get("units")
    if Vector2(reinforced_flank_fixture[7]["target"]).distance_to(Vector2(1510, 1010)) > 1.0 or str(reinforced_flank_fixture[7]["order"]) != "attack_move":
        _fail("Enemy cavalry did not receive an interception order against the flank breach.")
        return
    if Vector2(reinforced_flank_fixture[9]["target"]).distance_to(expected_guard) > 1.0:
        _fail("Enemy spearmen did not reposition to block the threatened flank.")
        return
    if bool(reinforced_flank_fixture[14].get("reserve", false)) or Vector2(reinforced_flank_fixture[14]["target"]).distance_to(Vector2(1510, 1010)) > 1.0:
        _fail("Enemy reserve did not deploy to reinforce an active flank breach.")
        return
    battle.set("units", reserve_original_units)

    var healthy_target := {"hp": 100.0, "max_hp": 100.0}
    var wounded_target := {"hp": 20.0, "max_hp": 100.0}
    var healthy_focus: float = float(battle.call("_focus_fire_bonus", healthy_target))
    var wounded_focus: float = float(battle.call("_focus_fire_bonus", wounded_target))
    if wounded_focus <= healthy_focus or not is_equal_approx(wounded_focus, 72.0):
        _fail("Tactical target selection did not prioritize a wounded enemy for coordinated focus fire.")
        return

    var charging_jigit := {
        "kind": "jigit", "attack": 12.0, "armor": 1.0,
        "charge_meter": 100.0, "charge_cooldown": 0.0
    }
    var armored_target := {"armor": 2.0}
    var charge_damage: float = float(battle.call("_cavalry_attack_damage", charging_jigit, armored_target))
    if not is_equal_approx(charge_damage, 19.0):
        _fail("Cavalry charge did not apply its expected armor-aware damage bonus.")
        return
    if float(charging_jigit["charge_meter"]) != 0.0 or float(charging_jigit["charge_cooldown"]) != 4.0:
        _fail("Cavalry charge did not consume momentum or start its recovery cooldown.")
        return
    var followup_damage: float = float(battle.call("_cavalry_attack_damage", charging_jigit, armored_target))
    if not is_equal_approx(followup_damage, 10.0):
        _fail("Cavalry received repeated charge damage without rebuilding momentum.")
        return

    var flank_units: Array = battle.get("units")
    flank_units[1]["pos"] = Vector2(1000, 1000)
    flank_units[7]["pos"] = Vector2(1050, 1000)
    flank_units[0]["pos"] = Vector2(1100, 1000)
    battle.set("units", flank_units)
    if not bool(battle.call("_is_flanking_position", 1, 7)):
        _fail("Batyr flanking detection did not recognize an ally on the far side of the target.")
        return
    var batyr_attack := {"kind": "batyr", "attack": 22.0, "armor": 3.0, "enemy": false, "pos": Vector2(1000, 1000), "charge_meter": 0.0, "charge_cooldown": 0.0}
    var flank_target := {"kind": "spear", "armor": 2.0, "enemy": true, "pos": Vector2(1050, 1000)}
    var normal_batyr_damage := float(battle.call("_cavalry_attack_damage", batyr_attack, flank_target, false))
    var flanked_batyr_damage := float(battle.call("_cavalry_attack_damage", batyr_attack, flank_target, true))
    if not is_equal_approx(normal_batyr_damage, 20.0) or not is_equal_approx(flanked_batyr_damage, 26.0):
        _fail("Batyr did not receive the specified thirty-percent flanking damage bonus.")
        return
    if not is_equal_approx(float(battle.call("_terrain_speed_multiplier", "jigit", Vector2(650, 3000), false)), 1.2075):
        _fail("Kyrgyz cavalry did not receive its fifteen-percent steppe bonus on top of the home-steppe terrain modifier.")
        return
    if not is_equal_approx(float(battle.call("_terrain_speed_multiplier", "jigit", Vector2(3500, 1000), false)), 1.0):
        _fail("Kyrgyz cavalry incorrectly received steppe speed bonus in the desert.")
        return
    var mountain_rider := {"kind": "batyr", "armor": 3.0, "enemy": false, "pos": Vector2(2500, 1200)}
    if not is_equal_approx(float(battle.call("_effective_armor", mountain_rider)), 3.3):
        _fail("Kyrgyz cavalry did not receive ten-percent armor protection in mountains.")
        return

    var touch_fixture: Array = battle.get("units")
    touch_fixture[0]["pos"] = Vector2(650, 3000)
    touch_fixture[1]["pos"] = Vector2(710, 3060)
    for worker_index in range(2, 7):
        touch_fixture[worker_index]["pos"] = Vector2(470 + (worker_index - 2) * 28, 3160)
    battle.set("units", touch_fixture)

    var viewport_size: Vector2 = battle.get_viewport_rect().size
    var camera_position: Vector2 = battle.get("camera_pos")
    var zoom: float = float(battle.get("camera_zoom"))
    var touch_start := viewport_size * 0.5 + (Vector2(650, 3000) - camera_position) * zoom
    var touch_finish := viewport_size * 0.5 + (Vector2(400, 3240) - camera_position) * zoom
    var touch_down := InputEventScreenTouch.new()
    touch_down.pressed = true
    touch_down.position = touch_start
    battle.call("_unhandled_input", touch_down)
    var touch_drag := InputEventScreenDrag.new()
    touch_drag.position = touch_finish
    touch_drag.relative = touch_finish - touch_start
    battle.call("_unhandled_input", touch_drag)
    var touch_up := InputEventScreenTouch.new()
    touch_up.pressed = false
    touch_up.position = touch_finish
    battle.call("_unhandled_input", touch_up)
    var group_selection: Array = battle.get("selected")
    if group_selection.size() < 3:
        _fail("Android touch-drag did not select a group of nearby friendly units.")
        return

    var zoom_before_pinch := float(battle.get("camera_zoom"))
    var first_pinch_down := InputEventScreenTouch.new()
    first_pinch_down.index = 0
    first_pinch_down.pressed = true
    first_pinch_down.position = Vector2(300, 300)
    battle.call("_unhandled_input", first_pinch_down)
    var second_pinch_down := InputEventScreenTouch.new()
    second_pinch_down.index = 1
    second_pinch_down.pressed = true
    second_pinch_down.position = Vector2(500, 300)
    battle.call("_unhandled_input", second_pinch_down)
    var pinch_drag := InputEventScreenDrag.new()
    pinch_drag.index = 1
    pinch_drag.position = Vector2(600, 300)
    pinch_drag.relative = Vector2(100, 0)
    battle.call("_unhandled_input", pinch_drag)
    if float(battle.get("camera_zoom")) <= zoom_before_pinch:
        _fail("Android two-finger pinch did not zoom the camera in.")
        return
    var first_pinch_up := InputEventScreenTouch.new()
    first_pinch_up.index = 0
    first_pinch_up.pressed = false
    first_pinch_up.position = Vector2(300, 300)
    battle.call("_unhandled_input", first_pinch_up)
    var second_pinch_up := InputEventScreenTouch.new()
    second_pinch_up.index = 1
    second_pinch_up.pressed = false
    second_pinch_up.position = Vector2(600, 300)
    battle.call("_unhandled_input", second_pinch_up)

    var formation_units: Array = battle.get("units")
    var formation_offsets: Array[Vector2] = []
    for slot in range(5):
        formation_offsets.append(battle.call("_formation_offset", slot, 5))
    for first in range(5):
        for second in range(first + 1, 5):
            var separation: float = formation_offsets[first].distance_to(formation_offsets[second])
            if separation < 41.9:
                _fail("Movement formation assigned overlapping destinations.")
                return
    battle.call("_set_formation", "line")
    var line_offsets: Array[Vector2] = []
    for slot in range(5):
        line_offsets.append(battle.call("_formation_offset", slot, 5))
        if not is_zero_approx(line_offsets[slot].x):
            _fail("Line formation did not keep units on a single front.")
            return
    battle.call("_set_formation", "wedge")
    var wedge_offsets: Array[Vector2] = []
    for slot in range(6):
        wedge_offsets.append(battle.call("_formation_offset", slot, 6))
    if wedge_offsets[0].x <= wedge_offsets[1].x or wedge_offsets[1].x != wedge_offsets[2].x:
        _fail("Wedge formation did not create a leading point and paired rear ranks.")
        return
    for first in range(wedge_offsets.size()):
        for second in range(first + 1, wedge_offsets.size()):
            if wedge_offsets[first].distance_to(wedge_offsets[second]) < 41.9:
                _fail("Wedge formation assigned overlapping destinations.")
                return
    battle.call("_set_formation", "square")
    var square_offsets: Array[Vector2] = []
    for slot in range(5):
        square_offsets.append(battle.call("_formation_offset", slot, 5))
    for first in range(square_offsets.size()):
        for second in range(first + 1, square_offsets.size()):
            if square_offsets[first].distance_to(square_offsets[second]) < 41.9:
                _fail("Square formation assigned overlapping destinations.")
                return
    battle.call("_set_formation", "line")
    var ford_waypoint: Vector2 = battle.call("_terrain_waypoint", Vector2(1200, 1800), Vector2(3000, 1800))
    if ford_waypoint.distance_to(Vector2(1930, 2065)) > 1.0:
        _fail("Cross-river movement did not route units through the ford.")
        return
    var same_bank_waypoint: Vector2 = battle.call("_terrain_waypoint", Vector2(1200, 1800), Vector2(1500, 1800))
    if same_bank_waypoint.distance_to(Vector2(1500, 1800)) > 1.0:
        _fail("Same-bank movement was incorrectly diverted to the ford.")
        return

    var navigation_grid: AStarGrid2D = battle.get("navigation_grid")
    var river_path: Array = battle.call("_find_path", Vector2(1200, 1800), Vector2(3000, 1800))
    if river_path.is_empty():
        _fail("A* navigation did not find a route across the river.")
        return
    var river_uses_ford := false
    for waypoint in river_path:
        var river_cell := Vector2i(floori(waypoint.x / 64.0), floori(waypoint.y / 64.0))
        if navigation_grid.is_point_solid(river_cell):
            _fail("A* river route included a blocked cell.")
            return
        if waypoint.x >= 1750.0 and waypoint.x <= 2110.0:
            if waypoint.y < 1940.0 or waypoint.y > 2190.0:
                _fail("A* river route attempted to cross outside the ford.")
                return
            river_uses_ford = true
    if not river_uses_ford:
        _fail("A* route did not use the only river ford.")
        return

    var mountain_path: Array = battle.call("_find_path", Vector2(2200, 1250), Vector2(3200, 1250))
    if mountain_path.is_empty():
        _fail("A* navigation did not route around the mountain ridge.")
        return
    for waypoint in mountain_path:
        var mountain_cell := Vector2i(floori(waypoint.x / 64.0), floori(waypoint.y / 64.0))
        if navigation_grid.is_point_solid(mountain_cell):
            _fail("A* mountain route included a blocked cell.")
            return
    var morale_unit: Dictionary = battle.get("units")[0]
    morale_unit["morale"] = 100.0
    var high_morale_damage: float = battle.call("_morale_damage_factor", morale_unit)
    morale_unit["morale"] = 0.0
    var low_morale_damage: float = battle.call("_morale_damage_factor", morale_unit)
    if high_morale_damage <= low_morale_damage:
        _fail("High morale should improve combat damage.")
        return
    if low_morale_damage < 0.65 or low_morale_damage > 0.66:
        _fail("Low morale damage factor is outside the configured minimum.")
        return
    battle.set("selected", [0, 1, 2, 3, 4])
    battle.call("_issue_order_at", Vector2(1100, 1100))
    formation_units = battle.get("units")

    formation_units = battle.get("units")
    formation_units[0]["pos"] = Vector2(1300, 1200)
    formation_units[1]["pos"] = Vector2(1300, 1200)
    battle.set("units", formation_units)
    battle.call("_resolve_unit_collisions")
    formation_units = battle.get("units")
    var collision_gap: float = formation_units[0]["pos"].distance_to(formation_units[1]["pos"])
    if collision_gap < 25.9:
        _fail("Unit collision resolution left two units overlapping.")
        return
    # Dense formations need repeated relaxation: one sweep can create a new
    # overlap with a neighboring pair while resolving the previous collision.
    for cluster_index in range(5):
        formation_units[cluster_index]["pos"] = Vector2(1320, 1220)
    battle.set("units", formation_units)
    battle.call("_resolve_unit_collisions")
    formation_units = battle.get("units")
    for first in range(5):
        for second in range(first + 1, 5):
            if Vector2(formation_units[first]["pos"]).distance_to(Vector2(formation_units[second]["pos"])) < 25.9:
                _fail("Repeated collision resolution left a dense friendly group overlapping.")
                return
    formation_units[0]["pos"] = Vector2(650, 3000)
    formation_units[1]["pos"] = Vector2(710, 3060)
    battle.set("units", formation_units)

    battle.call("_add_building", "barracks", Vector2(820, 2920), false, true)
    var food_before: int = int(battle.get("resources")["food"])
    var wood_before: int = int(battle.get("resources")["wood"])
    battle.call("_hire", "spear")
    if int(battle.get("population")) != 7:
        _fail("Queued spear recruitment increased population before training completed.")
        return
    var player_queue: Array = battle.get("recruitment_queue")
    if player_queue.size() != 1 or not is_equal_approx(float(player_queue[0]["remaining"]), 12.0):
        _fail("Spearman did not enter the twelve-second training queue.")
        return
    if int(battle.get("resources")["food"]) != food_before - 60:
        _fail("Hiring did not deduct the correct food cost.")
        return
    if int(battle.get("resources")["wood"]) != wood_before - 20:
        _fail("Hiring did not deduct the correct wood cost.")
        return
    battle.call("_process_recruitment", 12.0)
    if int(battle.get("population")) != 8 or not (battle.get("recruitment_queue") as Array).is_empty():
        _fail("Spearman did not join the army after its training time.")
        return

    battle.call("_handle_tap", Vector2(650, 3000))
    var initial_selection: Array = battle.get("selected")
    if initial_selection.size() != 1:
        _fail("Tap selection did not select the starting jigit.")
        return
    battle.call("_action", "attack_move")
    battle.call("_issue_order_at", Vector2(900, 900))
    var hud_layer: Node = battle.get_node_or_null("HUD")
    if hud_layer == null or hud_layer.get_node_or_null("Minimap") == null:
        _fail("2D RTS HUD did not create its tactical minimap.")
        return
    if battle.get("event_log_label") == null or battle.get("selected_label") == null:
        _fail("2D RTS HUD is missing the event log or selected-unit details.")
        return
    var minimap_control: Control = hud_layer.get_node("Minimap")
    minimap_control.call("_center_camera_at", minimap_control.size * 0.5)
    if Vector2(battle.get("camera_pos")).distance_to(Vector2(2048.0, 2048.0)) > 2.0:
        _fail("Minimap click did not center the camera on the selected map location.")
        return
    var hud_events: Array = battle.get("event_log")
    hud_events.clear()
    for event_index in range(10):
        battle.call("_set_status", "HUD event " + str(event_index))
    hud_events = battle.get("event_log")
    if hud_events.size() != 8 or str(hud_events[0]) != "HUD event 2" or str(hud_events[7]) != "HUD event 9":
        _fail("Event log did not retain exactly the latest eight events.")
        return

    var units: Array = battle.get("units")
    if str(units[0]["order"]) != "attack_move":
        _fail("Attack-move order was not applied to selected unit.")
        return

    units[1]["hp"] = 0.0
    battle.set("units", units)
    battle.call("_remove_dead_units")
    if int(battle.get("population")) != 7:
        _fail("Population was not reduced after a friendly casualty.")
        return
    var selection: Array = battle.get("selected")
    if selection.size() != 1 or int(selection[0]) != 0:
        _fail("Selected unit reference was not preserved after casualty cleanup.")
        return

    units = battle.get("units")
    var removed_enemies := 0
    for i in range(units.size()):
        if bool(units[i]["enemy"]) and removed_enemies < 3:
            units[i]["hp"] = 0.0
            removed_enemies += 1
    battle.set("units", units)
    battle.call("_remove_dead_units")

    var units_before_recruitment: Array = (battle.get("units") as Array).duplicate(true)
    var recruitment_fixture: Array = units_before_recruitment.duplicate(true)
    var enemy_spear_slots := 0
    var enemy_archer_slots := 0
    for i in range(recruitment_fixture.size()):
        if not bool(recruitment_fixture[i]["enemy"]) or bool(recruitment_fixture[i].get("tribe_raider", false)) or str(recruitment_fixture[i]["kind"]) == "peasant":
            continue
        if enemy_spear_slots < 8:
            recruitment_fixture[i]["kind"] = "spear"
            enemy_spear_slots += 1
        else:
            recruitment_fixture[i]["kind"] = "archer"
            enemy_archer_slots += 1
    battle.set("units", recruitment_fixture)
    var quota_archer: String = str(battle.call("_choose_enemy_recruit"))
    if enemy_spear_slots != 8 or enemy_archer_slots != 1 or quota_archer != "archer":
        _fail("Bukhara did not fill its eight-spearman quota before training its four archers.")
        return

    recruitment_fixture = units_before_recruitment.duplicate(true)
    var current_enemy_spears := 0
    for i in range(recruitment_fixture.size()):
        if not bool(recruitment_fixture[i]["enemy"]) or bool(recruitment_fixture[i].get("tribe_raider", false)) or str(recruitment_fixture[i]["kind"]) == "peasant":
            continue
        if current_enemy_spears < 4:
            recruitment_fixture[i]["kind"] = "spear"
            current_enemy_spears += 1
        else:
            recruitment_fixture[i]["kind"] = "archer"
    battle.set("units", recruitment_fixture)
    if current_enemy_spears != 4 or str(battle.call("_choose_enemy_recruit")) != "spear":
        _fail("Bukhara did not prioritize rebuilding its eight-spearman frontline.")
        return

    var cavalry_flank_a: Vector2 = battle.call("_enemy_formation_target", "jigit", 2)
    var cavalry_flank_b: Vector2 = battle.call("_enemy_formation_target", "batyr", 3)
    if cavalry_flank_a.y >= 3000.0 or cavalry_flank_b.y <= 3000.0:
        _fail("Enemy cavalry did not receive opposing flank approach lanes.")
        return
    var archer_position: Vector2 = battle.call("_enemy_formation_target", "archer", 2)
    var spear_position: Vector2 = battle.call("_enemy_formation_target", "spear", 2)
    if archer_position.x <= spear_position.x:
        _fail("Enemy archers were not positioned behind the spear screen.")
        return

    battle.set("units", units_before_recruitment)

    var queued_enemy_fixture: Array = battle.get("enemy_recruitment_queue")
    queued_enemy_fixture.clear()
    var reset_enemy_treasury: Dictionary = battle.get("enemy_resources")
    reset_enemy_treasury["food"] = 360
    reset_enemy_treasury["wood"] = 120
    reset_enemy_treasury["gold"] = 120
    battle.set("enemy_resources", reset_enemy_treasury)
    battle.set("enemy_recruitment_queue", queued_enemy_fixture)
    var player_food_before_ai: int = int(battle.get("resources")["food"])
    var enemy_count_before_ai := 0
    for unit in units_before_recruitment:
        if bool(unit["enemy"]) and not bool(unit.get("tribe_raider", false)) and float(unit["hp"]) > 0.0 and str(unit["kind"]) != "peasant":
            enemy_count_before_ai += 1
    var enemy_resources_before_ai: Dictionary = (battle.get("enemy_resources") as Dictionary).duplicate(true)
    if enemy_count_before_ai >= 12:
        _fail("Enemy combat recruitment fixture unexpectedly reached the army cap.")
        return
    battle.call("_ai_tick")
    if int(battle.get("resources")["food"]) != player_food_before_ai:
        _fail("Enemy AI incorrectly spent player resources.")
        return

    units = battle.get("units")
    var enemy_count := 0
    for unit in units:
        if bool(unit["enemy"]) and not bool(unit.get("tribe_raider", false)) and float(unit["hp"]) > 0.0 and str(unit["kind"]) != "peasant":
            enemy_count += 1
    if enemy_count != enemy_count_before_ai:
        _fail("Enemy AI spawned a combat unit before its training timer finished.")
        return
    var enemy_queue: Array = battle.get("enemy_recruitment_queue")
    if enemy_queue.size() != 1:
        _fail("Enemy AI did not queue one unit for training.")
        return
    var enemy_train_kind := str(enemy_queue[0]["kind"])
    var enemy_train_time := float(battle.get("defs")[enemy_train_kind]["train_time"])
    battle.call("_process_enemy_recruitment", enemy_train_time)
    units = battle.get("units")
    enemy_count = 0
    for unit in units:
        if bool(unit["enemy"]) and not bool(unit.get("tribe_raider", false)) and float(unit["hp"]) > 0.0 and str(unit["kind"]) != "peasant":
            enemy_count += 1
    if enemy_count != enemy_count_before_ai + 1:
        _fail("Enemy AI did not finish one combat unit from its own treasury. Before: " + str(enemy_count_before_ai) + "; after: " + str(enemy_count))
        return
    var enemy_resources_after_ai: Dictionary = battle.get("enemy_resources")
    var enemy_spent_resources := (
        int(enemy_resources_after_ai["food"]) < int(enemy_resources_before_ai["food"])
        or int(enemy_resources_after_ai["wood"]) < int(enemy_resources_before_ai["wood"])
        or int(enemy_resources_after_ai["gold"]) < int(enemy_resources_before_ai["gold"])
    )
    if not enemy_spent_resources:
        _fail("Enemy recruitment did not deduct resources from the enemy treasury.")
        return

    # Bukhara expands to cavalry only after completing its original 12-unit field army.
    var saved_ai_units: Array = (battle.get("units") as Array).duplicate(true)
    var saved_ai_buildings: Array = (battle.get("buildings") as Array).duplicate(true)
    var saved_ai_treasury: Dictionary = (battle.get("enemy_resources") as Dictionary).duplicate(true)
    var saved_ai_queue: Array = (battle.get("enemy_recruitment_queue") as Array).duplicate(true)
    var stable_fixture_units: Array = saved_ai_units.duplicate(true)
    var fixture_enemy_combat := 0
    for fixture_unit in stable_fixture_units:
        if bool(fixture_unit["enemy"]) and not bool(fixture_unit.get("tribe_raider", false)) and float(fixture_unit["hp"]) > 0.0 and str(fixture_unit["kind"]) != "peasant":
            fixture_enemy_combat += 1
    while fixture_enemy_combat < 12:
        battle.call("_spawn", "spear", Vector2(3420.0, 980.0 + fixture_enemy_combat * 8.0), true)
        fixture_enemy_combat += 1
    stable_fixture_units = (battle.get("units") as Array).duplicate(true)
    var stable_fixture_buildings: Array = []
    for fixture_building in saved_ai_buildings:
        if str(fixture_building["kind"]) != "stable":
            stable_fixture_buildings.append(fixture_building)
    var enemy_worker_slot := 0
    var fixture_resource_nodes: Array = battle.get("resource_nodes")
    for fixture_unit_index in range(stable_fixture_units.size()):
        if bool(stable_fixture_units[fixture_unit_index]["enemy"]) and str(stable_fixture_units[fixture_unit_index]["kind"]) == "peasant":
            var assigned_node := 3 + enemy_worker_slot % 3
            stable_fixture_units[fixture_unit_index].erase("build_id")
            stable_fixture_units[fixture_unit_index]["order"] = "gather"
            stable_fixture_units[fixture_unit_index]["gather_node"] = assigned_node
            stable_fixture_units[fixture_unit_index]["target"] = fixture_resource_nodes[assigned_node]["pos"]
            enemy_worker_slot += 1
    var stable_fixture_treasury: Dictionary = {"food": 500, "wood": 400, "gold": 300}
    battle.set("units", stable_fixture_units)
    battle.set("buildings", stable_fixture_buildings)
    # Remove any pre-existing stable from the live Array as well, so the test
    # exercises a fresh construction decision rather than a stale fixture.
    var live_fixture_buildings: Array = battle.get("buildings")
    for building_index in range(live_fixture_buildings.size() - 1, -1, -1):
        if str(live_fixture_buildings[building_index]["kind"]) == "stable":
            live_fixture_buildings.remove_at(building_index)
    battle.set("buildings", live_fixture_buildings)
    battle.set("enemy_resources", stable_fixture_treasury)
    battle.set("enemy_recruitment_queue", [
        {"kind": "spear", "remaining": 100.0},
        {"kind": "spear", "remaining": 100.0},
        {"kind": "spear", "remaining": 100.0},
        {"kind": "spear", "remaining": 100.0}
    ])
    print("STABLE_FIXTURE_PRE army=", fixture_enemy_combat, " has_stable=", battle.call("_has_enemy_building", "stable"), " barracks=", battle.call("_has_completed_enemy_building", "barracks"), " occupied=", battle.call("_building_at", Vector2(3220, 1260), 115.0), " treasury=", battle.get("enemy_resources"), " workers=", stable_fixture_units.filter(func(u): return bool(u["enemy"]) and str(u["kind"]) == "peasant"))
    # Exercise the stable-building decision directly; other AI tests cover the full tick.
    battle.call("_try_enemy_build_stable", fixture_enemy_combat)
    print("STABLE_FIXTURE_POST buildings=", battle.get("buildings"), " workers=", battle.get("units").filter(func(u): return bool(u["enemy"]) and str(u["kind"]) == "peasant"))
    var stable_building_found := false
    var stable_builder_found := false
    for fixture_building in battle.get("buildings"):
        if bool(fixture_building["enemy"]) and str(fixture_building["kind"]) == "stable":
            stable_building_found = true
            if bool(fixture_building["completed"]):
                _fail("Enemy stable must enter construction before becoming operational.")
                return
    for fixture_unit in battle.get("units"):
        if bool(fixture_unit["enemy"]) and str(fixture_unit["kind"]) == "peasant" and str(fixture_unit["order"]) == "build" and fixture_unit.has("build_id"):
            stable_builder_found = true
    if not stable_building_found or not stable_builder_found:
        _fail("Bukhara did not assign a worker to build a stable after reaching its 12-unit army.")
        return
    if int(battle.get("enemy_resources")["wood"]) != 280 or int(battle.get("enemy_resources")["gold"]) != 220:
        _fail("Bukhara stable construction did not deduct its wood and gold costs: " + str(battle.get("enemy_resources")))
        return

    var stable_buildings: Array = battle.get("buildings")
    for fixture_building_index in range(stable_buildings.size()):
        if bool(stable_buildings[fixture_building_index]["enemy"]) and str(stable_buildings[fixture_building_index]["kind"]) == "stable":
            stable_buildings[fixture_building_index]["completed"] = true
    battle.set("buildings", stable_buildings)
    var adaptive_units: Array = battle.get("units")
    var player_archer_slots := 0
    for fixture_unit_index in range(adaptive_units.size()):
        if not bool(adaptive_units[fixture_unit_index]["enemy"]) and str(adaptive_units[fixture_unit_index]["kind"]) != "peasant" and player_archer_slots < 4:
            adaptive_units[fixture_unit_index]["kind"] = "archer"
            player_archer_slots += 1
    # The initial player army has only two combat units; convert two workers
    # in this isolated fixture to model the ranged-heavy counter scenario.
    for fixture_unit_index in range(adaptive_units.size()):
        if not bool(adaptive_units[fixture_unit_index]["enemy"]) and str(adaptive_units[fixture_unit_index]["kind"]) == "peasant" and player_archer_slots < 4:
            adaptive_units[fixture_unit_index]["kind"] = "archer"
            player_archer_slots += 1
    battle.set("units", adaptive_units)
    var adaptive_recruit := str(battle.call("_choose_enemy_recruit"))
    if player_archer_slots < 4 or adaptive_recruit != "jigit":
        _fail("Bukhara did not adapt its recruitment with cavalry against a ranged-heavy player army.")
        return
    battle.set("units", saved_ai_units)
    battle.set("buildings", saved_ai_buildings)
    battle.set("enemy_resources", saved_ai_treasury)
    battle.set("enemy_recruitment_queue", saved_ai_queue)

    # The dense-collision fixture intentionally moved the first five units
    # into one cluster. Restore a known peasant position before testing tap
    # selection so the old jigit selection cannot silently remain active.
    units = battle.get("units")
    var gather_peasant_index := -1
    for i in range(units.size()):
        if not bool(units[i]["enemy"]) and str(units[i]["kind"]) == "peasant":
            gather_peasant_index = i
            units[i]["pos"] = Vector2(450, 900)
            break
    if gather_peasant_index < 0:
        _fail("Could not find a friendly peasant for gathering test.")
        return
    battle.set("units", units)
    battle.set("selected", [])
    battle.call("_handle_tap", Vector2(450, 900))
    selection = battle.get("selected")
    if selection.size() != 1 or str((battle.get("units") as Array)[int(selection[0])]["kind"]) != "peasant":
        _fail("Could not select a starting peasant for gathering test.")
        return
    var peasant_index: int = int(selection[0])
    units = battle.get("units")
    units[peasant_index]["pos"] = Vector2(900, 3450)
    battle.set("units", units)
    # Isolate the legacy 10-food gathering assertion from the new regional fertility multiplier.
    battle.set("region_fertility", 100.0)
    var food_before_gather: int = int(battle.get("resources")["food"])
    battle.call("_action", "gather")
    battle.call("_issue_order_at", Vector2(900, 3450))
    units = battle.get("units")
    battle.call("_process", 1.6)
    units = battle.get("units")
    if int(battle.get("resources")["food"]) != food_before_gather + 10:
        _fail("Peasant did not gather food from the resource node.")
        return
    var nodes: Array = battle.get("resource_nodes")
    if int(nodes[0]["amount"]) != 1790:
        _fail("Food resource node amount was not reduced after gathering.")
        return

    # Projectile targets must survive unit-array compaction after a casualty.
    battle.call("_spawn", "archer", Vector2(300, 300), false)
    battle.call("_spawn", "spear", Vector2(400, 300), true)
    units = battle.get("units")
    var projectile_target_id := int(units[units.size() - 1]["id"])
    var projectile_target_hp := float(units[units.size() - 1]["hp"])
    units[0]["hp"] = 0.0
    battle.set("units", units)
    battle.call("_remove_dead_units")
    var projectile_target_index: int = int(battle.call("_unit_index_by_id", projectile_target_id))
    if projectile_target_index < 0:
        _fail("Stable unit ID lookup lost a surviving projectile target after array compaction.")
        return
    var stable_projectiles: Array = battle.get("projectiles")
    stable_projectiles.append({
        "pos": Vector2(350, 300),
        "target_id": projectile_target_id,
        "damage": 20.0,
        "speed": 280.0
    })
    if stable_projectiles.size() != 1:
        _fail("Could not prepare the stable projectile target regression fixture.")
        return
    battle.call("_update_projectiles", 0.2)
    units = battle.get("units")
    projectile_target_index = int(battle.call("_unit_index_by_id", projectile_target_id))
    if projectile_target_index < 0 or float(units[projectile_target_index]["hp"]) >= projectile_target_hp:
        _fail("Projectile hit the wrong unit or failed after a preceding casualty shifted unit indices.")
        return

    var victory_battle: Node = packed.instantiate()
    root.add_child(victory_battle)
    await process_frame
    var victory_buildings: Array = victory_battle.get("buildings")
    for building_index in range(victory_buildings.size()):
        if str(victory_buildings[building_index]["kind"]) == "palace":
            victory_buildings[building_index]["hp"] = 0.0
    victory_battle.set("buildings", victory_buildings)
    var victory_units: Array = victory_battle.get("units")
    var city_worker_index := -1
    var city_guard_index := -1
    for unit_index in range(victory_units.size()):
        if bool(victory_units[unit_index]["enemy"]):
            if str(victory_units[unit_index]["kind"]) == "peasant":
                city_worker_index = unit_index
            else:
                if city_guard_index < 0:
                    city_guard_index = unit_index
                victory_units[unit_index]["pos"] = Vector2(3000.0, 1600.0)
    if city_guard_index < 0 or city_worker_index < 0:
        _fail("Victory-condition fixture could not find Bukhara guards and workers.")
        return
    victory_units[city_worker_index]["pos"] = Vector2(3500.0, 950.0)
    victory_battle.set("units", victory_units)
    victory_battle.call("_check_end")
    if bool(victory_battle.get("game_over")) or not bool(victory_battle.get("city_state").get("captured", false)):
        _fail("Destroyed palace with no remaining city defenders must transfer the city into governance instead of ending the campaign.")
        return
    var conquest_gold := int(victory_battle.get("resources")["gold"])
    victory_battle.call("_plunder_city")
    var plundered_city: Dictionary = victory_battle.get("city_state")
    if int(victory_battle.get("resources")["gold"]) != conquest_gold + 300 or int(plundered_city.get("loyalty", 0)) != 10 or int(victory_battle.get("player_authority")) != -25 or int(victory_battle.get("player_fear")) != 10:
        _fail("Plundering a conquered city must grant 300 gold, reduce loyalty to 10, cost 25 authority and add 10 fear.")
        return
    var reset_city_state: Dictionary = victory_battle.get("city_state")
    reset_city_state["captured"] = false
    reset_city_state["owner_enemy"] = true
    victory_battle.set("city_state", reset_city_state)
    victory_units[city_guard_index]["pos"] = Vector2(3500.0, 950.0)
    victory_battle.set("units", victory_units)
    victory_battle.call("_check_end")
    if bool(victory_battle.get("city_state").get("captured", false)):
        _fail("A surviving enemy combat unit inside the city must block city capture.")
        return
    victory_battle.queue_free()

    var governance_battle: Node = packed.instantiate()
    root.add_child(governance_battle)
    await process_frame
    var governance_units: Array = governance_battle.get("units")
    var kept_defenders := 0
    for i in range(governance_units.size()):
        if bool(governance_units[i].get("enemy", false)) and str(governance_units[i].get("kind", "")) != "peasant":
            if kept_defenders < 2:
                governance_units[i]["pos"] = Vector2(3500.0 + kept_defenders * 12.0, 900.0)
                kept_defenders += 1
            else:
                governance_units[i]["pos"] = Vector2(3000.0, 1600.0)
    governance_units[0]["pos"] = Vector2(3450.0, 900.0)
    governance_units[1]["pos"] = Vector2(3550.0, 900.0)
    governance_battle.set("units", governance_units)
    if not bool(governance_battle.call("_city_surrender_eligible")):
        _fail("A garrison reduced below one quarter must unlock the surrender action.")
        return
    governance_battle.call("_accept_honourable_surrender")
    var captured_city: Dictionary = governance_battle.get("city_state")
    if not bool(captured_city.get("captured", false)) or bool(captured_city.get("owner_enemy", true)) or int(captured_city.get("loyalty", 0)) != 65 or bool(captured_city.get("plunder_allowed", true)):
        _fail("Honourable surrender must transfer Bukhara with 65 loyalty and prohibit plunder.")
        return
    var neutral_escorts := 0
    for unit in governance_battle.get("units"):
        if bool(unit.get("neutral", false)):
            neutral_escorts += 1
    if neutral_escorts != 1:
        _fail("Honourable surrender must send half of the two remaining defenders away as neutral escorts.")
        return
    var governor_picker: OptionButton = governance_battle.get("governor_option")
    governor_picker.select(1)
    governance_battle.call("_assign_selected_governor")
    if str(governance_battle.get("city_state").get("governor_type", "")) != "local_noble":
        _fail("The city governor control did not assign the selected local noble.")
        return
    governance_battle.call("_update_city_governance", 40.0)
    if int(governance_battle.get("city_state").get("loyalty", 0)) <= 55:
        _fail("Captured city loyalty did not advance through the live battle update.")
        return
    governance_battle.set("city_rebellion_timer", 0.0)
    var rebellion_state: Dictionary = governance_battle.get("city_state")
    rebellion_state["loyalty"] = 0
    governance_battle.set("city_state", rebellion_state)
    governance_battle.call("_start_city_rebellion")
    var rebellion_units: Array = governance_battle.get("units")
    var rebel_count := 0
    for i in range(rebellion_units.size()):
        if bool(rebellion_units[i].get("rebel", false)):
            rebellion_units[i]["hp"] = 0.0
            rebel_count += 1
    if rebel_count <= 0:
        _fail("Low loyalty did not create an actual rebel force.")
        return
    governance_battle.set("units", rebellion_units)
    governance_battle.call("_remove_dead_units")
    governance_battle.call("_update_city_governance", 15.0)
    if bool(governance_battle.get("city_state").get("rebellion_active", true)):
        _fail("A cleared rebellion was not suppressed after the required holding period.")
        return
    governance_battle.queue_free()

    var morale_battle: Node = packed.instantiate()
    root.add_child(morale_battle)
    await process_frame
    var morale_units: Array = morale_battle.get("units")
    morale_units[0]["pos"] = Vector2(1000.0, 1000.0)
    morale_units[1]["pos"] = Vector2(1050.0, 1000.0)
    morale_units[1]["hp"] = 0.0
    morale_units[2]["pos"] = Vector2(1080.0, 1000.0)
    morale_battle.set("units", morale_units)
    morale_battle.call("_remove_dead_units")
    morale_units = morale_battle.get("units")
    var commander_index := -1
    for i in range(morale_units.size()):
        if bool(morale_units[i].get("commander", false)):
            commander_index = i
            break
    if commander_index < 0:
        _fail("Player commander was not marked for morale leadership effects.")
        return
    morale_battle.call("_update_morale", commander_index, 0.0)
    morale_units = morale_battle.get("units")
    if not is_equal_approx(float(morale_units[commander_index]["morale"]), 92.0):
        _fail("Nearby allied casualty did not reduce morale by eight points exactly once.")
        return

    var recent_morale_events: Array = morale_battle.get("recent_casualties")
    recent_morale_events.clear()
    morale_units[commander_index]["hp"] = 0.0
    morale_battle.set("units", morale_units)
    morale_battle.call("_remove_dead_units")
    morale_units = morale_battle.get("units")
    var morale_peasant_index := -1
    for i in range(morale_units.size()):
        if not bool(morale_units[i]["enemy"]) and str(morale_units[i]["kind"]) == "peasant":
            morale_peasant_index = i
            morale_units[i]["morale"] = 100.0
            morale_units[i]["pos"] = Vector2(1080.0, 1000.0)
            break
    if morale_peasant_index < 0:
        _fail("Could not find a nearby allied unit for commander-death morale test.")
        return
    morale_battle.set("units", morale_units)
    morale_battle.call("_update_morale", morale_peasant_index, 0.0)
    morale_units = morale_battle.get("units")
    if not is_equal_approx(float(morale_units[morale_peasant_index]["morale"]), 75.0):
        _fail("Commander death did not reduce nearby allied morale by twenty-five points.")
        return

    morale_units[morale_peasant_index]["morale"] = 20.0
    morale_units[morale_peasant_index]["morale_fleeing"] = false
    morale_units[morale_peasant_index]["morale_flee_timer"] = 0.0
    morale_battle.set("units", morale_units)
    morale_battle.call("_update_morale", morale_peasant_index, 0.0)
    morale_units = morale_battle.get("units")
    if not bool(morale_units[morale_peasant_index]["morale_fleeing"]) or str(morale_units[morale_peasant_index]["order"]) != "retreat":
        _fail("Unit below 25 morale did not begin its six-second rout.")
        return
    morale_battle.set("selected", [morale_peasant_index])
    morale_battle.call("_action", "stop")
    morale_units = morale_battle.get("units")
    if str(morale_units[morale_peasant_index]["order"]) != "retreat":
        _fail("Player stop command incorrectly interrupted a morale rout.")
        return
    morale_battle.call("_process", 6.1)
    morale_units = morale_battle.get("units")
    if bool(morale_units[morale_peasant_index]["morale_fleeing"]):
        _fail("Morale rout did not end after six seconds.")
        return
    morale_battle.queue_free()

    var ai_battle: Node = packed.instantiate()
    root.add_child(ai_battle)
    await process_frame
    ai_battle.call("_ai_tick")
    var ai_units: Array = ai_battle.get("units")
    var wall_garrison_archers := 0
    for ai_unit in ai_units:
        if bool(ai_unit["enemy"]) and str(ai_unit["kind"]) == "archer":
            if str(ai_unit["order"]) != "idle" or float(ai_battle.call("_wall_incoming_damage_multiplier", ai_unit)) != 0.75:
                _fail("Bukhara archers must hold their protected wall positions until the city is threatened.")
                return
            wall_garrison_archers += 1
    if wall_garrison_archers != 4:
        _fail("Bukhara must maintain four archers in its wall garrison.")
        return

    # Enemy cavalry should intercept a hostile cavalry raid instead of chasing
    # a closer low-priority infantry unit.
    ai_battle.call("_spawn", "jigit", Vector2(2600.0, 1700.0), true)
    var counter_cavalry_index := int(ai_battle.get("units").size()) - 1
    ai_battle.call("_spawn", "spear", Vector2(2660.0, 1700.0), false)
    ai_battle.call("_spawn", "jigit", Vector2(2700.0, 1700.0), false)
    var counter_target_index := int(ai_battle.call("_enemy_cavalry_counterattack_target", counter_cavalry_index, 520.0))
    var cavalry_counter_fixture_units: Array = ai_battle.get("units")
    if counter_target_index < 0 or str(cavalry_counter_fixture_units[counter_target_index]["kind"]) != "jigit" or bool(cavalry_counter_fixture_units[counter_target_index]["enemy"]):
        _fail("Bukhara cavalry did not prioritize an approaching enemy cavalry raid over nearby infantry.")
        return
    ai_battle.call("_ai_tick")
    cavalry_counter_fixture_units = ai_battle.get("units")
    if str(cavalry_counter_fixture_units[counter_cavalry_index]["order"]) != "attack_move" or Vector2(cavalry_counter_fixture_units[counter_cavalry_index]["target"]).distance_to(Vector2(cavalry_counter_fixture_units[counter_target_index]["pos"])) > 1.0:
        _fail("Bukhara cavalry AI did not issue a counterattack order against the selected cavalry raider.")
        return

    var palace_threat_position := Vector2(3470.0, 930.0)
    ai_battle.call("_spawn", "jigit", palace_threat_position, false)
    ai_battle.call("_ai_tick")
    ai_units = ai_battle.get("units")
    var palace_defense_assigned := false
    for ai_unit in ai_units:
        if bool(ai_unit["enemy"]) and str(ai_unit["kind"]) != "peasant":
            if Vector2(ai_unit["target"]).distance_to(palace_threat_position) < 1.0:
                palace_defense_assigned = true
                break
    if not palace_defense_assigned:
        _fail("Bukhara did not redirect its combat units to defend the palace under attack.")
        return

    var ai_buildings: Array = ai_battle.get("buildings")
    var destroyed_barracks_id := -1
    for building_index in range(ai_buildings.size()):
        if bool(ai_buildings[building_index]["enemy"]) and str(ai_buildings[building_index]["kind"]) == "barracks":
            destroyed_barracks_id = int(ai_buildings[building_index]["id"])
            ai_buildings[building_index]["hp"] = 0.0
            break
    if destroyed_barracks_id < 0:
        _fail("Could not find Bukhara's starting barracks for rebuild test.")
        return
    ai_battle.set("buildings", ai_buildings)
    var enemy_treasury: Dictionary = ai_battle.get("enemy_resources")
    enemy_treasury["wood"] = 200
    ai_battle.set("enemy_resources", enemy_treasury)
    ai_battle.call("_ai_tick")
    ai_buildings = ai_battle.get("buildings")
    var rebuilt_barracks_index := -1
    var rebuilt_barracks_id := -1
    for building_index in range(ai_buildings.size()):
        var candidate: Dictionary = ai_buildings[building_index]
        if bool(candidate["enemy"]) and str(candidate["kind"]) == "barracks" and int(candidate["id"]) != destroyed_barracks_id and float(candidate["hp"]) > 0.0:
            rebuilt_barracks_index = building_index
            rebuilt_barracks_id = int(candidate["id"])
            break
    if rebuilt_barracks_index < 0:
        _fail("Bukhara did not start rebuilding its barracks after it was destroyed.")
        return
    var rebuilding_worker_index := -1
    ai_units = ai_battle.get("units")
    for worker_index in range(ai_units.size()):
        if bool(ai_units[worker_index]["enemy"]) and str(ai_units[worker_index]["kind"]) == "peasant" and int(ai_units[worker_index].get("build_id", -1)) == rebuilt_barracks_id:
            rebuilding_worker_index = worker_index
            break
    if rebuilding_worker_index < 0:
        _fail("Bukhara did not assign a worker to the replacement barracks.")
        return
    if int(ai_battle.get("enemy_resources")["wood"]) != 50:
        _fail("Bukhara did not pay the wood cost for rebuilding its barracks.")
        return
    ai_units[rebuilding_worker_index]["pos"] = ai_buildings[rebuilt_barracks_index]["pos"]
    ai_battle.set("units", ai_units)
    ai_battle.call("_update_construction", 24.0)
    ai_buildings = ai_battle.get("buildings")
    if not bool(ai_buildings[rebuilt_barracks_index]["completed"]):
        _fail("Bukhara's replacement barracks did not complete after its configured build time.")
        return
    ai_battle.queue_free()

    var siege_battle: Node = packed.instantiate()
    root.add_child(siege_battle)
    await process_frame
    siege_battle.call("_add_building", "barracks", Vector2(820.0, 2920.0), false, true)
    siege_battle.call("_hire", "ram")
    var siege_resources: Dictionary = siege_battle.get("resources")
    if siege_battle.get("recruitment_queue").is_empty() or str(siege_battle.get("recruitment_queue")[0]["kind"]) != "ram":
        _fail("The barracks did not accept recruitment of a battering ram.")
        return
    if int(siege_resources["food"]) != 280 or int(siege_resources["wood"]) != 120 or int(siege_resources["gold"]) != 160:
        _fail("Battering ram recruitment did not deduct its configured food, wood and gold costs.")
        return
    siege_battle.call("_process_recruitment", 30.0)
    var siege_units: Array = siege_battle.get("units")
    var ram_index := -1
    for siege_unit_index in range(siege_units.size()):
        if not bool(siege_units[siege_unit_index]["enemy"]) and str(siege_units[siege_unit_index]["kind"]) == "ram":
            ram_index = siege_unit_index
            break
    if ram_index < 0:
        _fail("Completed battering ram training did not spawn a controllable siege unit.")
        return
    var siege_buildings: Array = siege_battle.get("buildings")
    var target_wall_index := -1
    for siege_building_index in range(siege_buildings.size()):
        if bool(siege_buildings[siege_building_index]["enemy"]) and str(siege_buildings[siege_building_index]["kind"]) == "wall" and float(siege_buildings[siege_building_index]["hp"]) > 0.0:
            target_wall_index = siege_building_index
            break
    if target_wall_index < 0:
        _fail("Siege test could not find a standing Bukhara wall segment.")
        return
    var target_wall: Dictionary = siege_buildings[target_wall_index]
    var wall_hp_before := float(target_wall["hp"])
    siege_units[ram_index]["pos"] = Vector2(target_wall["pos"]) + Vector2(0.0, 40.0)
    siege_units[ram_index]["order"] = "attack_building"
    siege_units[ram_index]["target_building_id"] = int(target_wall["id"])
    siege_units[ram_index]["cooldown"] = 0.0
    siege_battle.set("units", siege_units)
    siege_battle.call("_process", 1.1)
    siege_buildings = siege_battle.get("buildings")
    if float(siege_buildings[target_wall_index]["hp"]) > wall_hp_before - 100.0:
        _fail("Battering ram failed to deal its heavy bonus damage to the wall.")
        return

    var watchtower_id: int = int(siege_battle.call("_add_building", "watchtower", Vector2(820.0, 2800.0), false, true))
    if watchtower_id < 0:
        _fail("Could not construct a completed archer watchtower.")
        return
    siege_battle.call("_spawn", "spear", Vector2(930.0, 2800.0), true)
    var tower_target_id := int(siege_battle.get("units")[-1]["id"])
    var tower_projectiles_before: int = siege_battle.get("projectiles").size()
    siege_battle.call("_update_defensive_towers", 0.1)
    var tower_projectiles: Array = siege_battle.get("projectiles")
    if tower_projectiles.size() != tower_projectiles_before + 1 or int(tower_projectiles[-1]["target_id"]) != tower_target_id:
        _fail("Archer watchtower did not automatically target and fire at the nearest enemy.")
        return
    siege_battle.call("_update_defensive_towers", 0.1)
    if siege_battle.get("projectiles").size() != tower_projectiles_before + 1:
        _fail("Archer watchtower ignored its firing cooldown.")
        return
    var tower_units: Array = siege_battle.get("units")
    var tower_target_index := int(siege_battle.call("_unit_index_by_id", tower_target_id))
    var tower_target_hp := float(tower_units[tower_target_index]["hp"])
    tower_projectiles = siege_battle.get("projectiles")
    tower_projectiles[-1]["pos"] = Vector2(tower_units[tower_target_index]["pos"]) - Vector2(2.0, 0.0)
    tower_projectiles[-1]["speed"] = 340.0
    siege_battle.set("projectiles", tower_projectiles)
    siege_battle.call("_update_projectiles", 0.1)
    tower_units = siege_battle.get("units")
    tower_target_index = int(siege_battle.call("_unit_index_by_id", tower_target_id))
    if tower_target_index < 0 or float(tower_units[tower_target_index]["hp"]) >= tower_target_hp:
        _fail("Archer watchtower projectile did not damage its selected enemy target.")
        return

    var siege_tower_wall: Dictionary = siege_buildings[target_wall_index]
    var siege_wall_position := Vector2(siege_tower_wall["pos"])
    var bridge_approach := siege_wall_position + Vector2(0.0, 120.0)
    var bridge_destination := siege_wall_position + Vector2(0.0, -120.0)
    if bool(siege_battle.call("_siege_tower_bridge_open", bridge_approach, bridge_destination, false)):
        _fail("A wall assault bridge opened without a deployed mobile siege tower.")
        return
    siege_battle.call("_spawn", "siege_tower", siege_wall_position + Vector2(0.0, 82.0), false)
    var siege_tower_units: Array = siege_battle.get("units")
    var mobile_tower_index := -1
    for mobile_index in range(siege_tower_units.size()):
        if not bool(siege_tower_units[mobile_index]["enemy"]) and str(siege_tower_units[mobile_index]["kind"]) == "siege_tower":
            mobile_tower_index = mobile_index
            break
    if mobile_tower_index < 0:
        _fail("Mobile siege tower could not be recruited or spawned.")
        return
    if not bool(siege_battle.call("_siege_tower_bridge_open", bridge_approach, bridge_destination, false)):
        _fail("A deployed siege tower did not open an assault bridge through the nearby intact enemy wall.")
        return
    var bridge_position: Vector2 = siege_battle.call("_move_with_terrain", bridge_approach, bridge_destination, 80.0, 1.0, "spear", false)
    bridge_position = siege_battle.call("_move_with_terrain", bridge_position, bridge_destination, 80.0, 1.0, "spear", false)
    if bridge_position.y >= siege_wall_position.y:
        _fail("Friendly infantry could not cross the intact wall using the deployed siege tower assault bridge.")
        return
    var bridge_spear := {"id": -9001, "kind": "spear", "enemy": false, "pos": bridge_approach}
    if not is_equal_approx(float(siege_battle.call("_siege_cover_damage_multiplier", bridge_spear)), 0.85):
        _fail("Friendly infantry near the mobile siege tower did not receive its cover bonus.")
        return
    bridge_spear["pos"] = bridge_approach + Vector2(180.0, 0.0)
    if not is_equal_approx(float(siege_battle.call("_siege_cover_damage_multiplier", bridge_spear)), 1.0):
        _fail("Mobile siege tower cover bonus incorrectly applied outside its protection radius.")
        return
    siege_tower_units[mobile_tower_index]["pos"] = siege_wall_position + Vector2(0.0, 260.0)
    siege_battle.set("units", siege_tower_units)
    if bool(siege_battle.call("_siege_tower_bridge_open", bridge_approach, bridge_destination, false)):
        _fail("A distant mobile siege tower incorrectly kept the wall assault bridge open.")
        return
    siege_battle.queue_free()

    var conquest_battle: Node = packed.instantiate()
    root.add_child(conquest_battle)
    await process_frame
    conquest_battle.call("_capture_city_by_conquest")
    var conquered_city: Dictionary = conquest_battle.get("city_state")
    if not bool(conquered_city.get("captured", false)) or bool(conquered_city.get("owner_enemy", true)) or not bool(conquered_city.get("plunder_allowed", false)):
        _fail("Palace assault capture must transfer city ownership and enable one-time plunder.")
        return
    var conquest_buildings: Array = conquest_battle.get("buildings")
    for captured_building in conquest_buildings:
        if str(captured_building.get("kind", "")) == "wall" and Vector2(captured_building.get("pos", Vector2.ZERO)).distance_to(Vector2(3500.0, 900.0)) <= 620.0 and bool(captured_building.get("enemy", true)):
            _fail("Conquest must transfer ownership of every surviving Bukhara wall section.")
            return
    var conquest_gold_before := int(conquest_battle.get("resources")["gold"])
    conquest_battle.call("_plunder_city")
    var conquest_after_plunder: Dictionary = conquest_battle.get("city_state")
    if not bool(conquest_after_plunder.get("plundered", false)) or bool(conquest_after_plunder.get("plunder_allowed", true)) or int(conquest_after_plunder.get("loyalty", 100)) != 10:
        _fail("Plunder must be one-time, disable further plunder, and reduce city loyalty to 10.")
        return
    if int(conquest_battle.get("resources")["gold"]) != conquest_gold_before + 300:
        _fail("Successful plunder must grant exactly 300 gold.")
        return
    conquest_battle.call("_plunder_city")
    if int(conquest_battle.get("resources")["gold"]) != conquest_gold_before + 300:
        _fail("A captured city must not be plundered more than once.")
        return
    var governor_selector: OptionButton = conquest_battle.get("governor_option")
    governor_selector.select(4)
    conquest_battle.call("_assign_selected_governor")
    conquered_city = conquest_battle.get("city_state")
    if str(conquered_city.get("governor_type", "")) != "just" or not is_equal_approx(float(conquered_city.get("governor_fidelity", 0.0)), 70.0):
        _fail("Assigning a just governor must update the city governor and fidelity.")
        return
    conquered_city["loyalty"] = 20.0
    conquest_battle.set("city_state", conquered_city)
    conquest_battle.call("_start_city_rebellion")
    var conquest_rebel_units: Array = conquest_battle.get("units")
    var conquest_rebel_count := 0
    for rebel_index in range(conquest_rebel_units.size()):
        if bool(conquest_rebel_units[rebel_index].get("rebel", false)):
            conquest_rebel_count += 1
            conquest_rebel_units[rebel_index]["hp"] = 0.0
    conquest_battle.set("units", conquest_rebel_units)
    if conquest_rebel_count <= 0:
        _fail("Low loyalty must spawn a rebel wave inside the captured city.")
        return
    var city_food_before := float(conquest_battle.get("city_state").get("food", 0.0))
    conquest_battle.call("_update_city_governance", 15.0)
    conquered_city = conquest_battle.get("city_state")
    if bool(conquered_city.get("rebellion_active", true)) or int(conquered_city.get("rebellion_wave", -1)) != 0:
        _fail("Killing the rebel wave and holding the city must complete suppression after the required time.")
        return
    if float(conquered_city.get("food", 0.0)) <= city_food_before:
        _fail("Captured-city food production must replenish local reserves during governance updates.")
        return
    conquest_battle.queue_free()

    var surrender_battle: Node = packed.instantiate()
    root.add_child(surrender_battle)
    await process_frame
    var surrender_buildings: Array = surrender_battle.get("buildings")
    var palace_found := false
    for palace_index in range(surrender_buildings.size()):
        if str(surrender_buildings[palace_index].get("kind", "")) == "palace" and bool(surrender_buildings[palace_index].get("enemy", false)):
            surrender_buildings[palace_index]["hp"] = 500.0
            palace_found = true
            break
    surrender_battle.set("buildings", surrender_buildings)
    if not palace_found:
        _fail("Surrender integration test could not find Bukhara's palace.")
        return
    var respect_before_honourable_surrender := float(surrender_battle.get("player_respect"))
    surrender_battle.call("_accept_honourable_surrender")
    var surrendered_city: Dictionary = surrender_battle.get("city_state")
    if not bool(surrendered_city.get("captured", false)) or not bool(surrendered_city.get("honourable_surrender", false)) or bool(surrendered_city.get("plunder_allowed", true)):
        _fail("Honourable surrender must capture Bukhara while prohibiting plunder.")
        return
    if not is_equal_approx(float(surrender_battle.get("player_respect")) - respect_before_honourable_surrender, 10.0):
        _fail("Honourable surrender must grant exactly 10 additional player respect.")
        return
    var surrendered_units: Array = surrender_battle.get("units")
    var neutral_escape_count := 0
    for surrendered_unit in surrendered_units:
        if bool(surrendered_unit.get("neutral", false)) and float(surrendered_unit.get("hp", 0.0)) > 0.0:
            neutral_escape_count += 1
    if neutral_escape_count != 6:
        _fail("Honourable surrender must allow exactly half of Bukhara's twelve defenders to leave neutrally.")
        return
    var surrender_gold_before := int(surrender_battle.get("resources")["gold"])
    surrender_battle.call("_plunder_city")
    if int(surrender_battle.get("resources")["gold"]) != surrender_gold_before:
        _fail("Honourable surrender must never allow plunder.")
        return
    surrender_battle.queue_free()

    var unconditional_battle: Node = packed.instantiate()
    root.add_child(unconditional_battle)
    await process_frame
    var unconditional_buildings: Array = unconditional_battle.get("buildings")
    for palace_index in range(unconditional_buildings.size()):
        if str(unconditional_buildings[palace_index].get("kind", "")) == "palace" and bool(unconditional_buildings[palace_index].get("enemy", false)):
            unconditional_buildings[palace_index]["hp"] = 500.0
            break
    unconditional_battle.set("buildings", unconditional_buildings)
    var unconditional_units: Array = unconditional_battle.get("units")
    for defender_index in range(unconditional_units.size()):
        if bool(unconditional_units[defender_index].get("enemy", false)) and str(unconditional_units[defender_index].get("kind", "")) != "peasant":
            unconditional_units[defender_index]["morale"] = 0.0
    unconditional_battle.set("units", unconditional_units)
    var unconditional_enemy_resources: Dictionary = unconditional_battle.get("enemy_resources")
    unconditional_enemy_resources["food"] = 0
    unconditional_battle.set("enemy_resources", unconditional_enemy_resources)
    unconditional_battle.call("_accept_unconditional_surrender")
    var unconditional_city: Dictionary = unconditional_battle.get("city_state")
    if not bool(unconditional_city.get("captured", false)) or bool(unconditional_city.get("honourable_surrender", true)) or int(unconditional_city.get("loyalty", 100)) != 20:
        _fail("Unconditional surrender must transfer Bukhara at 20 loyalty and remove its combat garrison.")
        return
    if int(unconditional_battle.get("player_authority")) != -15:
        _fail("Unconditional surrender under simultaneous starvation and broken morale must cost 15 authority.")
        return
    if bool(unconditional_city.get("plunder_allowed", true)):
        _fail("Unconditional surrender must prohibit plunder.")
        return
    var remaining_enemy_combat := 0
    for surrendered_unit in unconditional_battle.get("units"):
        if bool(surrendered_unit.get("enemy", false)) and str(surrendered_unit.get("kind", "")) != "peasant" and float(surrendered_unit.get("hp", 0.0)) > 0.0:
            remaining_enemy_combat += 1
    if remaining_enemy_combat != 0:
        _fail("Unconditional surrender must remove all living enemy combat defenders from the city.")
        return
    unconditional_battle.queue_free()

    var assault_battle: Node = packed.instantiate()
    root.add_child(assault_battle)
    await process_frame
    var assault_buildings: Array = assault_battle.get("buildings")
    for palace_index in range(assault_buildings.size()):
        if str(assault_buildings[palace_index].get("kind", "")) == "palace" and bool(assault_buildings[palace_index].get("enemy", false)):
            assault_buildings[palace_index]["hp"] = 0.0
            break
    assault_battle.set("buildings", assault_buildings)
    var assault_units: Array = assault_battle.get("units")
    for defender_index in range(assault_units.size()):
        if bool(assault_units[defender_index].get("enemy", false)) and str(assault_units[defender_index].get("kind", "")) != "peasant":
            assault_units[defender_index]["hp"] = 0.0
    assault_battle.set("units", assault_units)
    assault_battle.call("_check_end")
    var assault_city: Dictionary = assault_battle.get("city_state")
    if not bool(assault_city.get("captured", false)) or bool(assault_city.get("owner_enemy", true)):
        _fail("Destroying the palace and clearing the defenders must trigger actual conquest through the battle end-state check.")
        return
    assault_battle.queue_free()

    var truce_battle: Node = packed.instantiate()
    root.add_child(truce_battle)
    await process_frame
    var truce_units: Array = truce_battle.get("units")
    for truce_index in range(truce_units.size()):
        truce_units[truce_index]["order"] = "hold"
        truce_units[truce_index]["target"] = truce_units[truce_index]["pos"]
    var truce_player: Dictionary = truce_units[0]
    truce_player["hp"] = 100.0
    truce_player["pos"] = Vector2(1300.0, 3000.0)
    truce_player["cooldown"] = 0.0
    truce_player["order"] = "idle"
    truce_player["target_scan_ready"] = false
    truce_units[0] = truce_player
    var truce_enemy: Dictionary = truce_units[7]
    truce_enemy["hp"] = 100.0
    truce_enemy["pos"] = Vector2(1320.0, 3000.0)
    truce_enemy["cooldown"] = 0.0
    truce_enemy["order"] = "idle"
    truce_enemy["target_scan_ready"] = false
    truce_units[7] = truce_enemy
    truce_battle.set("units", truce_units)
    truce_battle.set("campaign_truce_until", 90.0)
    truce_battle.call("_process", 0.2)
    truce_units = truce_battle.get("units")
    if float(truce_units[0]["hp"]) < 100.0 or float(truce_units[7]["hp"]) < 100.0:
        _fail("The council's 90-second truce must prevent all unit damage.")
        return
    truce_battle.set("campaign_truce_until", 0.0)
    truce_battle.queue_free()

    print("PASS: battle scene, palace assault capture, plunder, governor appointment, rebellion suppression, local food production, honourable and unconditional surrender, neutral garrison escape, siege units, watchtowers, wall navigation, recruitment, and economy.")
    quit(0)


func _fail(message: String) -> void:
    push_error("REGRESSION TEST FAILED: " + message)
    quit(1)
