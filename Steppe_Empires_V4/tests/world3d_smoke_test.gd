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
    if units.size() != 12:
        _fail("3D test world should spawn six friendly and six enemy units.")
        return
    if not is_instance_valid(world.get("camera")):
        _fail("3D RTS camera was not initialized.")
        return
    var economy: Node = world.get("economy")
    if not is_instance_valid(economy):
        _fail("3D world did not initialize its worker economy.")
        return
    var building_manager: Node = world.get("building_manager")
    if not is_instance_valid(building_manager):
        _fail("3D world did not initialize its building manager.")
        return
    var world_buildings: Dictionary = building_manager.get("buildings")
    if not world_buildings.has("starting_house") or not world_buildings.has("starting_barracks"):
        _fail("3D world did not start its initial house and barracks construction.")
        return
    var recruitment: Node = world.get("recruitment_manager")
    if not is_instance_valid(recruitment):
        _fail("3D world did not initialize recruitment.")
        return
    if recruitment.call("has_operational_barracks"):
        _fail("Barracks should not be operational before construction finishes.")
        return
    building_manager.call("advance_simulation", 24.0)
    if not recruitment.call("has_operational_barracks"):
        _fail("Starting barracks did not become operational after construction time.")
        return
    if not recruitment.call("enqueue_recruit", "spear"):
        _fail("Recruitment could not start after barracks completion.")
        return
    recruitment.call("advance_simulation", 8.0)
    var recruited_spearmen := 0
    for candidate in units:
        if is_instance_valid(candidate) and not bool(candidate.get_meta("enemy", false)) and String(candidate.get_meta("kind", "")) == "spear":
            recruited_spearmen += 1
    if recruited_spearmen < 7:
        _fail("Completed spear training did not add a friendly unit to the battlefield.")
        return
    var economy_workers: Dictionary = economy.get("workers")
    if not economy_workers.has("settler_1"):
        _fail("3D world did not initialize its starting settler.")
        return
    var worker_before: Dictionary = economy_workers["settler_1"]
    var worker_start_position: Vector2 = worker_before["position"]
    world.call("_process", 0.1)
    economy_workers = economy.get("workers")
    var worker_after: Dictionary = economy_workers["settler_1"]
    var worker_end_position: Vector2 = worker_after["position"]
    if worker_end_position.distance_to(worker_start_position) <= 0.01:
        _fail("Starting settler did not move toward its assigned resource node.")
        return
    var hud_label: Label = world.get("hud_label")
    if not hud_label.text.contains("Дерево") or not hud_label.text.contains("Золото") or not hud_label.text.contains("Стройки") or not hud_label.text.contains("Очередь найма"):
        _fail("3D HUD did not display resources and construction status.")
        return
    if not bool(world.get("headless_test_mode")):
        if not is_instance_valid(world.get("worker_visual")):
            _fail("Visible settler model was not created in rendered mode.")
            return
        if world.get_node_or_null("WoodResourceMarker") == null or world.get_node_or_null("StoneResourceMarker") == null or world.get_node_or_null("HouseConstructionSite") == null or world.get_node_or_null("BarracksConstructionSite") == null:
            _fail("Visible resource markers or house construction site were not created in rendered mode.")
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

    print("PASS: 3D world scene, group selection, obstacle pathfinding, unit separation, formation order, movement, combat visuals, projectiles, cavalry modifiers, and headless visual guards.")
    quit(0)


func _fail(message: String) -> void:
    push_error("3D WORLD SMOKE TEST FAILED: " + message)
    quit(1)
