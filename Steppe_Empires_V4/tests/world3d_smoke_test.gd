extends SceneTree


func _initialize() -> void:
    call_deferred("_run_tests")


func _run_tests() -> void:
    var packed: PackedScene = load("res://scenes/World3D.tscn")
    if packed == null:
        _fail("3D world scene could not be loaded.")
        return

    var world: Node = packed.instantiate()
    root.add_child(world)
    await process_frame

    var units: Array = world.get("units")
    if units.size() != 13:
        _fail("3D test world should spawn six friendly and six enemy units plus one worker.")
        return
    var roster_counts := {"spear": 0, "archer": 0, "cavalry": 0}
    var friendly_count := 0
    var enemy_count := 0
    for unit in units:
        var kind := String(unit.get_meta("kind", ""))
        if roster_counts.has(kind):
            roster_counts[kind] += 1
        if bool(unit.get_meta("enemy", false)):
            enemy_count += 1
        elif kind != "worker":
            friendly_count += 1
    if friendly_count != 6 or enemy_count != 6 or roster_counts["spear"] != 4 or roster_counts["archer"] != 4 or roster_counts["cavalry"] != 4:
        _fail("Both armies should contain two spearmen, two archers, and two cavalry units.")
        return

    var enemy_scout: Node3D = units[1]
    var distant_enemy_target = world.call("_find_combat_target", enemy_scout)
    if not is_instance_valid(distant_enemy_target):
        _fail("Enemy AI did not detect a player unit across the battlefield.")
        return
    var detection_distance := Vector2(distant_enemy_target.position.x - enemy_scout.position.x, distant_enemy_target.position.z - enemy_scout.position.z).length()
    if detection_distance <= 22.0:
        _fail("Enemy long-range detection test did not place the target outside the normal combat radius.")
        return
    if not is_instance_valid(world.get("camera")):
        _fail("3D RTS camera was not initialized.")
        return
    if bool(world.get("headless_test_mode")):
        var headless_unit: Node3D = units[0]
        if headless_unit.get_node_or_null("HealthBar") != null:
            _fail("Headless test mode should not create health-bar render nodes.")
            return

    var camera: Camera3D = world.get("camera")
    var first_row_points: Array[Vector2] = []
    for unit_index in [0, 2, 4]:
        var friendly: Node3D = units[unit_index]
        first_row_points.append(camera.unproject_position(friendly.global_position + Vector3.UP))
    var rect_min := first_row_points[0]
    var rect_max := first_row_points[0]
    for point in first_row_points:
        rect_min = rect_min.min(point)
        rect_max = rect_max.max(point)
    world.call("_select_units_in_screen_rect", rect_min - Vector2(8.0, 8.0), rect_max + Vector2(8.0, 8.0))
    var selected: Array = world.get("selected_units")
    if selected.size() != 3:
        _fail("3D drag selection should select all friendly units inside the screen rectangle.")
        return

    var obstacle_path: Array = world.call("_find_path", Vector3(-12.0, 0.0, 2.0), Vector3(12.0, 0.0, 2.0))
    if obstacle_path.size() < 3:
        _fail("3D pathfinder did not route around the central obstacle.")
        return
    var navigation_grid: AStarGrid2D = world.get("navigation_grid")
    for waypoint in obstacle_path:
        var waypoint_position: Vector3 = waypoint
        var waypoint_cell: Vector2i = world.call("_world_to_grid", waypoint_position)
        if navigation_grid.is_point_solid(waypoint_cell):
            _fail("3D pathfinder returned a waypoint inside a blocked obstacle cell.")
            return

    var collision_first: Node3D = units[0]
    var collision_second: Node3D = units[2]
    collision_first.position = Vector3(-16.0, 0.0, -16.0)
    collision_second.position = collision_first.position
    world.call("_resolve_unit_collisions")
    var separation := Vector2(collision_first.position.x - collision_second.position.x, collision_first.position.z - collision_second.position.z).length()
    if separation < 1.0:
        _fail("3D unit separation did not resolve overlapping friendly units.")
        return

    var enemy_first: Node3D = units[1]
    var enemy_second: Node3D = units[3]
    enemy_first.position = Vector3(20.0, 0.0, 20.0)
    enemy_second.position = enemy_first.position
    world.call("_resolve_unit_collisions")
    var enemy_separation := Vector2(enemy_first.position.x - enemy_second.position.x, enemy_first.position.z - enemy_second.position.z).length()
    if enemy_separation < 1.0:
        _fail("3D unit separation did not resolve overlapping enemy units.")
        return

    var first_unit: Node3D = units[0]
    var starting_position: Vector3 = first_unit.position
    var selection_fixture: Array[Node3D] = [first_unit]
    world.call("_set_selection", selection_fixture)
    world.call("_issue_move", Vector3(-10.0, 0.0, -10.0))
    world.call("_process", 0.1)
    if first_unit.position.distance_to(starting_position) <= 0.01:
        _fail("Selected 3D unit did not move toward its issued destination.")
        return
    if not bool(first_unit.get_meta("moving", false)):
        _fail("3D unit did not retain its movement state before reaching the destination.")
        return

    var economy_world: Node = packed.instantiate()
    root.add_child(economy_world)
    await process_frame
    var economy_units: Array = economy_world.get("units")
    var worker: Node3D = economy_units[12]
    if String(worker.get_meta("kind", "")) != "worker":
        _fail("3D settlement should spawn a worker unit.")
        return
    var economy_resources: Dictionary = economy_world.get("resources")
    var initial_wood := int(economy_resources["wood"])
    var wood_node: Dictionary = economy_world.get("resource_nodes")[0]
    worker.position = wood_node["position"]
    var worker_selection: Array[Node3D] = [worker]
    economy_world.call("_set_selection", worker_selection)
    economy_world.call("_command_gather")
    worker.set_meta("moving", false)
    economy_world.call("_process_economy", 2.1)
    if int(economy_world.get("resources")["wood"]) != initial_wood + 5:
        _fail("Worker did not gather five wood after a completed work interval.")
        return

    economy_world.call("_begin_build_mode")
    if not bool(economy_world.call("_place_settlement", Vector3(-25.0, 0.0, 15.0))):
        _fail("Settlement placement should succeed when the player can afford it.")
        return
    var buildings: Array = economy_world.get("buildings")
    if buildings.size() != 1:
        _fail("Settlement placement did not create a building.")
        return
    var settlement: Node3D = buildings[0]
    worker.position = settlement.position
    worker.set_meta("moving", false)
    economy_world.call("_process_economy", 10.1)
    if not bool(settlement.get_meta("complete", false)):
        _fail("Assigned worker did not complete settlement construction.")
        return
    if int(economy_world.get("resources")["wood"]) != initial_wood - 15:
        _fail("Settlement construction did not deduct its wood cost after gathering.")
        return
    economy_world.queue_free()

    var combat_world: Node = packed.instantiate()
    root.add_child(combat_world)
    await process_frame
    var combat_units: Array = combat_world.get("units")
    var melee_attacker: Node3D = combat_world.call("_spawn_unit", "spear", Vector3(-2.0, 0.0, 0.0), false)
    var melee_target: Node3D = combat_world.call("_spawn_unit", "spear", Vector3(-0.5, 0.0, 0.0), true)
    var before_health := float(melee_target.get_meta("health"))
    combat_world.call("_process_combat", 1.1)
    if float(melee_target.get_meta("health")) >= before_health:
        _fail("Melee attack did not damage an enemy in range after cooldown.")
        return
    var damaged_health := float(melee_target.get_meta("health"))
    if is_equal_approx(before_health - damaged_health, 12.0):
        _fail("Armor did not reduce incoming melee damage.")
        return
    melee_attacker.set_meta("moving", true)
    melee_attacker.set_meta("move_path", [Vector3(0.0, 0.0, 0.0)])
    combat_world.call("_process_combat", 0.1)
    if bool(melee_attacker.get_meta("moving", false)) or not (melee_attacker.get_meta("move_path", []) as Array).is_empty():
        _fail("Melee unit did not stop its approach order after reaching attack range.")
        return
    var archer_pursuer: Node3D = combat_world.call("_spawn_unit", "archer", Vector3(10.0, 0.0, 10.0), false)
    var distant_archer_target: Node3D = combat_world.call("_spawn_unit", "spear", Vector3(10.0, 0.0, 40.0), true)
    archer_pursuer.set_meta("attack_target", distant_archer_target)
    combat_world.call("_process_combat", 0.1)
    if not bool(archer_pursuer.get_meta("moving", false)):
        _fail("Archer did not advance into firing range when its target was too far away.")
        return
    archer_pursuer.position = Vector3(10.0, 0.0, 20.0)
    combat_world.call("_process_combat", 0.1)
    if bool(archer_pursuer.get_meta("moving", false)) or not (archer_pursuer.get_meta("move_path", []) as Array).is_empty():
        _fail("Archer did not stop at its effective firing range.")
        return
    var archer: Node3D = combat_world.call("_spawn_unit", "archer", Vector3(0.0, 0.0, 12.0), false)
    var arrow_target: Node3D = combat_world.call("_spawn_unit", "spear", Vector3(0.0, 0.0, 17.0), true)
    var arrow_health := float(arrow_target.get_meta("health"))
    archer.set_meta("attack_target", arrow_target)
    combat_world.call("_fire_projectile", archer, arrow_target)
    if combat_world.get("projectiles").is_empty():
        _fail("Archer projectile was not created.")
        return
    combat_world.call("_process_projectiles", 0.05)
    if float(arrow_target.get_meta("health")) != arrow_health:
        _fail("Arrow applied damage before traveling to its target.")
        return
    combat_world.call("_process_projectiles", 1.0)
    if float(arrow_target.get_meta("health")) >= arrow_health:
        _fail("Arrow did not damage its target after traveling.")
        return
    var friendly_target: Node3D = combat_world.call("_spawn_unit", "spear", Vector3(2.0, 0.0, 12.0), false)
    var friendly_health := float(friendly_target.get_meta("health"))
    archer.set_meta("attack_target", friendly_target)
    combat_world.call("_process_combat", 2.0)
    if float(friendly_target.get_meta("health")) != friendly_health:
        _fail("Combat system allowed friendly fire.")
        return
    var cavalry: Node3D = combat_world.call("_spawn_unit", "cavalry", Vector3(38.0, 0.0, 30.0), false)
    var cavalry_target: Node3D = combat_world.call("_spawn_unit", "spear", Vector3(39.5, 0.0, 30.0), true)
    var cavalry_target_health := float(cavalry_target.get_meta("health"))
    combat_world.call("_process_combat", 1.3)
    if not is_equal_approx(cavalry_target_health - float(cavalry_target.get_meta("health")), 21.0):
        _fail("Cavalry should apply its stronger charge damage after target armor.")
        return
    if float(cavalry.get_meta("attack_damage")) <= float(melee_attacker.get_meta("attack_damage")):
        _fail("Cavalry should have a higher base attack value than spearmen.")
        return

    var doomed: Node3D = combat_world.call("_spawn_unit", "spear", Vector3(30.0, 0.0, 30.0), true)
    archer.set_meta("attack_target", doomed)
    var unit_count_before_death: int = combat_world.get("units").size()
    combat_world.call("_apply_damage", doomed, 500.0)
    if is_instance_valid(doomed) or combat_world.get("units").size() != unit_count_before_death - 1:
        _fail("Destroyed combat unit was not safely removed.")
        return
    if archer.get_meta("attack_target") != false:
        _fail("Combat unit retained a stale target reference after death.")
        return
    combat_world.queue_free()

    print("PASS: 3D world scene, group selection, obstacle pathfinding, unit separation, formation order, movement, worker gathering, settlement placement and construction, combat visuals, projectiles, cavalry modifiers, and headless visual guards.")
    quit(0)


func _fail(message: String) -> void:
    push_error("3D WORLD SMOKE TEST FAILED: " + message)
    quit(1)
