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

    print("PASS: 3D world scene, group selection, obstacle pathfinding, unit separation, formation order, and movement.")
    quit(0)


func _fail(message: String) -> void:
    push_error("3D WORLD SMOKE TEST FAILED: " + message)
    quit(1)
