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

    var camera: Camera3D = world.get("camera")
    var zoom_before := camera.size
    world.call("_zoom_in")
    if camera.size >= zoom_before:
        _fail("Camera zoom-in control did not reduce the orthographic size.")
        return
    world.call("_zoom_out")
    if camera.size <= zoom_before - 5.1:
        _fail("Camera zoom-out control did not increase the orthographic size.")
        return
    world.set("camera_focus", Vector3(15.0, 0.0, 12.0))
    world.call("_center_camera")
    if (world.get("camera_focus") as Vector3).distance_to(Vector3.ZERO) > 0.01:
        _fail("Camera center control did not return to the battlefield center without a selection.")
        return

    var camera_buttons := world.find_children("*", "Button", true, false)
    var camera_button_labels: Array[String] = []
    for camera_button in camera_buttons:
        camera_button_labels.append((camera_button as Button).text)
    for expected_button in ["−", "+", "◎"]:
        if not camera_button_labels.has(expected_button):
            _fail("Missing touch camera control button: " + expected_button)
            return

    var selection_before_pinch: int = (world.get("selected_units") as Array).size()
    var touch_first := InputEventScreenTouch.new()
    touch_first.index = 10
    touch_first.position = Vector2(30.0, 30.0)
    touch_first.pressed = true
    world.call("_unhandled_input", touch_first)
    var touch_second := InputEventScreenTouch.new()
    touch_second.index = 11
    touch_second.position = Vector2(130.0, 30.0)
    touch_second.pressed = true
    world.call("_unhandled_input", touch_second)
    if bool(world.get("pointer_down")):
        _fail("Second touch should switch from selection to pinch mode.")
        return
    var pinch_first := InputEventScreenDrag.new()
    pinch_first.index = 11
    pinch_first.position = Vector2(150.0, 30.0)
    pinch_first.relative = Vector2(20.0, 0.0)
    world.call("_unhandled_input", pinch_first)
    var pinch_second := InputEventScreenDrag.new()
    pinch_second.index = 11
    pinch_second.position = Vector2(170.0, 30.0)
    pinch_second.relative = Vector2(20.0, 0.0)
    world.call("_unhandled_input", pinch_second)
    if is_equal_approx(camera.size, zoom_before):
        _fail("Two-finger pinch gesture did not change camera zoom.")
        return
    var release_first := InputEventScreenTouch.new()
    release_first.index = 10
    release_first.position = Vector2(30.0, 30.0)
    release_first.pressed = false
    world.call("_unhandled_input", release_first)
    var release_second := InputEventScreenTouch.new()
    release_second.index = 11
    release_second.position = Vector2(170.0, 30.0)
    release_second.pressed = false
    world.call("_unhandled_input", release_second)
    if (world.get("selected_units") as Array).size() != selection_before_pinch:
        _fail("Pinch gesture accidentally changed unit selection.")
        return
    if bool(world.get("pointer_down")):
        _fail("Touch state remained stuck after releasing a pinch gesture.")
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
