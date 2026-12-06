extends Node3D

const WORLD_HALF_SIZE := Vector2(60.0, 40.0)
const CAMERA_HEIGHT := 38.0
const CAMERA_DISTANCE := 34.0
const UNIT_PICK_RADIUS := 42.0
const NAV_CELL_SIZE := 2.0
const UNIT_MOVE_SPEED := 7.0
const UNIT_SEPARATION := 1.15
const COMBAT_DETECTION_RANGE := 22.0
const MELEE_RANGE := 1.8
const PROJECTILE_SPEED := 22.0
const NAV_OBSTACLES := [Vector4(-3.0, -2.0, 6.0, 8.0), Vector4(12.0, -18.0, 8.0, 5.0)]

var camera: Camera3D
var navigation_grid: AStarGrid2D
var camera_focus := Vector3.ZERO
var units: Array[Node3D] = []
var structures: Array[Node3D] = []
var projectiles: Array[Dictionary] = []
var next_projectile_id := 1
var selected_units: Array[Node3D] = []
var pointer_down := false
var pointer_moved := false
var drag_select_mode := false
var selection_rect: ColorRect
var touch_points: Dictionary = {}
var last_pinch_distance := 0.0
var pointer_start := Vector2.ZERO
var pointer_current := Vector2.ZERO
var hud_label: Label
var headless_test_mode := false


func _ready() -> void:
    headless_test_mode = DisplayServer.get_name() == "headless"
    _build_world()
    _build_navigation_grid()
    _build_settlement()
    _build_camera()
    _build_hud()
    _spawn_test_armies()
    _refresh_selection_label()


func _build_world() -> void:
    # Headless CI uses the dummy renderer, which cannot create mesh RIDs.
    # Keep gameplay nodes active there and build visuals on real render devices.
    if headless_test_mode:
        return

    var environment_node := WorldEnvironment.new()
    var environment := Environment.new()
    environment.background_mode = Environment.BG_SKY
    environment.sky = Sky.new()
    environment.sky.sky_material = ProceduralSkyMaterial.new()
    environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    environment.ambient_light_color = Color(0.72, 0.76, 0.78)
    environment.ambient_light_energy = 0.55
    environment_node.environment = environment
    add_child(environment_node)

    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-48.0, -32.0, 0.0)
    sun.light_energy = 1.25
    sun.shadow_enabled = true
    add_child(sun)

    var ground := MeshInstance3D.new()
    var ground_mesh := PlaneMesh.new()
    ground_mesh.size = Vector2(WORLD_HALF_SIZE.x * 2.0, WORLD_HALF_SIZE.y * 2.0)
    ground.mesh = ground_mesh
    var ground_material := StandardMaterial3D.new()
    ground_material.albedo_color = Color("#71834f")
    ground_material.roughness = 1.0
    ground.material_override = ground_material
    add_child(ground)

    var border := MeshInstance3D.new()
    var border_mesh := BoxMesh.new()
    border_mesh.size = Vector3(WORLD_HALF_SIZE.x * 2.0, 0.25, WORLD_HALF_SIZE.y * 2.0)
    border.mesh = border_mesh
    border.position.y = -0.18
    var border_material := StandardMaterial3D.new()
    border_material.albedo_color = Color("#514b38")
    border.material_override = border_material
    add_child(border)
    move_child(border, 0)
    _build_obstacle_visuals()


func _build_settlement() -> void:
    # Logical structures are always present (including headless CI); meshes are
    # only created when a real renderer is available.
    var plans: Array[Dictionary] = [
        {"kind": "aul", "position": Vector3(-42.0, 0.0, -26.0), "size": Vector3(5.0, 2.8, 4.0), "color": Color("#a88a5c")},
        {"kind": "aul", "position": Vector3(-34.0, 0.0, -26.0), "size": Vector3(5.0, 2.8, 4.0), "color": Color("#a88a5c")},
        {"kind": "house", "position": Vector3(-42.0, 0.0, -17.0), "size": Vector3(5.0, 3.5, 5.0), "color": Color("#92734f")},
        {"kind": "house", "position": Vector3(-34.0, 0.0, -17.0), "size": Vector3(5.0, 3.5, 5.0), "color": Color("#92734f")},
        {"kind": "barracks", "position": Vector3(-43.0, 0.0, 17.0), "size": Vector3(9.0, 4.0, 6.0), "color": Color("#74634b")},
        {"kind": "stable", "position": Vector3(-30.0, 0.0, 17.0), "size": Vector3(8.0, 3.6, 6.0), "color": Color("#806044")},
        {"kind": "smithy", "position": Vector3(-43.0, 0.0, 27.0), "size": Vector3(7.0, 3.2, 5.0), "color": Color("#55504a")},
        {"kind": "market", "position": Vector3(-30.0, 0.0, 27.0), "size": Vector3(8.0, 3.0, 5.0), "color": Color("#a17b48")},
        {"kind": "palace", "position": Vector3(44.0, 0.0, -26.0), "size": Vector3(12.0, 6.0, 10.0), "color": Color("#c1a16a")},
        {"kind": "wall", "position": Vector3(35.0, 0.0, -34.0), "size": Vector3(8.0, 3.0, 1.4), "color": Color("#777064")},
        {"kind": "wall", "position": Vector3(53.0, 0.0, -34.0), "size": Vector3(8.0, 3.0, 1.4), "color": Color("#777064")},
        {"kind": "watchtower", "position": Vector3(35.0, 0.0, -26.0), "size": Vector3(3.0, 7.0, 3.0), "color": Color("#8b7658")},
        {"kind": "watchtower", "position": Vector3(53.0, 0.0, -26.0), "size": Vector3(3.0, 7.0, 3.0), "color": Color("#8b7658")}
    ]
    for plan in plans:
        var structure := Node3D.new()
        structure.name = String(plan["kind"]).capitalize() + "_" + str(structures.size() + 1)
        structure.set_meta("kind", plan["kind"])
        structure.position = plan["position"]
        add_child(structure)
        structures.append(structure)
        if not headless_test_mode:
            _build_structure_visual(structure, plan)
    # Reserve the palace footprint in navigation without blocking the central
    # test corridor or the playable starting area.
    _mark_obstacle_cells(Vector4(38.0, -31.0, 12.0, 10.0))


func _build_structure_visual(structure: Node3D, plan: Dictionary) -> void:
    var footprint: Vector3 = plan["size"]
    var kind := String(plan["kind"])
    var stone := _make_structure_material(plan["color"])
    var roof_color := Color("#594332") if kind != "palace" else Color("#8b3f32")
    var roof_material := _make_structure_material(roof_color)
    var trim := _make_structure_material(Color("#d0b27a"))
    var dark := _make_structure_material(Color("#35271e"))

    # Raised stone foundation and main wall mass.
    _add_structure_box(structure, Vector3(footprint.x + 0.5, 0.35, footprint.z + 0.5),
        Vector3(0.0, 0.18, 0.0), _make_structure_material(Color("#625744")))
    _add_structure_box(structure, footprint, Vector3(0.0, footprint.y * 0.5 + 0.28, 0.0), stone)

    if kind in ["aul", "house", "barracks", "stable", "smithy", "market", "palace"]:
        var roof := MeshInstance3D.new()
        var roof_mesh := PrismMesh.new()
        roof_mesh.size = Vector3(footprint.x * 1.12, maxf(1.0, footprint.y * 0.42), footprint.z * 1.12)
        roof.mesh = roof_mesh
        roof.position.y = footprint.y + footprint.y * 0.21 + 0.28
        roof.material_override = roof_material
        structure.add_child(roof)
        # Ridge beam and visible eaves give the silhouette readable scale.
        _add_structure_box(structure, Vector3(footprint.x * 0.82, 0.18, 0.22),
            Vector3(0.0, footprint.y + footprint.y * 0.42 + 0.25, 0.0), trim)
        for side in [-1.0, 1.0]:
            _add_structure_box(structure, Vector3(footprint.x * 1.16, 0.16, 0.22),
                Vector3(0.0, footprint.y + 0.30, side * footprint.z * 0.48), dark)

        # A visible entrance, lintel and paired windows on the front facade.
        var door_width := 1.0 if kind != "palace" else 1.6
        _add_structure_box(structure, Vector3(door_width, footprint.y * 0.58, 0.12),
            Vector3(0.0, footprint.y * 0.29 + 0.28, footprint.z * 0.505), dark)
        _add_structure_box(structure, Vector3(door_width + 0.28, 0.18, 0.22),
            Vector3(0.0, footprint.y * 0.59 + 0.28, footprint.z * 0.51), trim)
        if kind in ["palace", "barracks", "market", "stable"]:
            for side in [-1.0, 1.0]:
                _add_structure_box(structure, Vector3(0.58, 0.72, 0.12),
                    Vector3(side * footprint.x * 0.29, footprint.y * 0.67, footprint.z * 0.505), trim)
                _add_structure_box(structure, Vector3(0.12, 0.82, 0.14),
                    Vector3(side * footprint.x * 0.29, footprint.y * 0.67, footprint.z * 0.52), dark)
        if kind == "palace":
            for x_offset in [-footprint.x * 0.34, 0.0, footprint.x * 0.34]:
                _add_structure_box(structure, Vector3(0.55, footprint.y * 0.92, 0.55),
                    Vector3(x_offset, footprint.y * 0.48, footprint.z * 0.60), trim)
                _add_structure_box(structure, Vector3(0.72, 0.32, 0.72),
                    Vector3(x_offset, footprint.y + footprint.y * 0.92, footprint.z * 0.60), roof_material)
    elif kind == "wall":
        # Stone coping and regularly spaced merlons along the rampart.
        _add_structure_box(structure, Vector3(footprint.x + 0.25, 0.28, footprint.z + 0.24),
            Vector3(0.0, footprint.y + 0.42, 0.0), trim)
        var crenel_count := maxi(2, floori(footprint.x / 2.0))
        for index in range(crenel_count):
            var x := -footprint.x * 0.5 + (float(index) + 0.5) * footprint.x / float(crenel_count)
            _add_structure_box(structure, Vector3(0.72, 0.62, footprint.z + 0.12),
                Vector3(x, footprint.y + 0.82, 0.0), stone)
    elif kind == "watchtower":
        _add_structure_box(structure, Vector3(footprint.x + 0.6, 0.45, footprint.z + 0.6),
            Vector3(0.0, footprint.y + 0.28, 0.0), trim)
        _add_structure_box(structure, Vector3(footprint.x * 1.3, 0.5, footprint.z * 1.3),
            Vector3(0.0, footprint.y + 0.72, 0.0), roof_material)
        for side in [-1.0, 1.0]:
            _add_structure_box(structure, Vector3(0.16, 0.75, footprint.z * 0.62),
                Vector3(side * footprint.x * 0.52, footprint.y * 0.45, 0.0), trim)


func _make_structure_material(color: Color) -> StandardMaterial3D:
    var material := StandardMaterial3D.new()
    material.albedo_color = color
    material.roughness = 0.92
    return material


func _add_structure_box(parent: Node3D, dimensions: Vector3, local_position: Vector3,
        material: StandardMaterial3D) -> void:
    var instance := MeshInstance3D.new()
    var mesh := BoxMesh.new()
    mesh.size = dimensions
    instance.mesh = mesh
    instance.position = local_position
    instance.material_override = material
    parent.add_child(instance)


func _build_navigation_grid() -> void:
    navigation_grid = AStarGrid2D.new()
    navigation_grid.region = Rect2i(0, 0, 60, 40)
    navigation_grid.cell_size = Vector2(NAV_CELL_SIZE, NAV_CELL_SIZE)
    navigation_grid.offset = Vector2(-WORLD_HALF_SIZE.x, -WORLD_HALF_SIZE.y)
    navigation_grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
    navigation_grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
    navigation_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_AT_LEAST_ONE_WALKABLE
    navigation_grid.update()
    for obstacle in NAV_OBSTACLES:
        _mark_obstacle_cells(obstacle)


func _mark_obstacle_cells(obstacle: Vector4) -> void:
    var min_cell := _world_to_grid(Vector3(obstacle.x, 0.0, obstacle.y))
    var max_cell := _world_to_grid(Vector3(obstacle.x + obstacle.z, 0.0, obstacle.y + obstacle.w))
    for x in range(min_cell.x, max_cell.x + 1):
        for z in range(min_cell.y, max_cell.y + 1):
            if navigation_grid.is_in_bounds(x, z):
                navigation_grid.set_point_solid(Vector2i(x, z), true)


func _build_obstacle_visuals() -> void:
    for obstacle in NAV_OBSTACLES:
        var block := MeshInstance3D.new()
        var mesh := BoxMesh.new()
        mesh.size = Vector3(obstacle.z, 2.2, obstacle.w)
        block.mesh = mesh
        block.position = Vector3(obstacle.x + obstacle.z * 0.5, 1.1, obstacle.y + obstacle.w * 0.5)
        var material := StandardMaterial3D.new()
        material.albedo_color = Color("#77664c")
        material.roughness = 1.0
        block.material_override = material
        add_child(block)


func _world_to_grid(position: Vector3) -> Vector2i:
    return Vector2i(
        clampi(floori((position.x + WORLD_HALF_SIZE.x) / NAV_CELL_SIZE), 0, 59),
        clampi(floori((position.z + WORLD_HALF_SIZE.y) / NAV_CELL_SIZE), 0, 39)
    )


func _grid_to_world(cell: Vector2i) -> Vector3:
    return Vector3(
        -WORLD_HALF_SIZE.x + (float(cell.x) + 0.5) * NAV_CELL_SIZE,
        0.0,
        -WORLD_HALF_SIZE.y + (float(cell.y) + 0.5) * NAV_CELL_SIZE
    )


func _find_path(start: Vector3, destination: Vector3) -> Array[Vector3]:
    var start_cell := _world_to_grid(start)
    var end_cell := _world_to_grid(destination)
    if navigation_grid.is_point_solid(end_cell):
        end_cell = _nearest_walkable_cell(end_cell)
    if navigation_grid.is_point_solid(start_cell):
        start_cell = _nearest_walkable_cell(start_cell)
    var path_cells := navigation_grid.get_id_path(start_cell, end_cell)
    var path: Array[Vector3] = []
    for cell in path_cells:
        path.append(_grid_to_world(cell))
    if path.is_empty() and start_cell == end_cell:
        path.append(_grid_to_world(end_cell))
    if not path.is_empty():
        path[path.size() - 1] = _clamp_world(destination) if not _is_world_position_blocked(destination) else path[path.size() - 1]
    return path


func _nearest_walkable_cell(origin: Vector2i) -> Vector2i:
    for radius in range(1, 8):
        for x in range(origin.x - radius, origin.x + radius + 1):
            for z in range(origin.y - radius, origin.y + radius + 1):
                if navigation_grid.is_in_bounds(x, z) and not navigation_grid.is_point_solid(Vector2i(x, z)):
                    return Vector2i(x, z)
    return Vector2i(30, 20)


func _is_world_position_blocked(position: Vector3) -> bool:
    return navigation_grid.is_point_solid(_world_to_grid(position))


func _build_camera() -> void:
    camera = Camera3D.new()
    camera.projection = Camera3D.PROJECTION_ORTHOGONAL
    camera.size = 58.0
    add_child(camera)
    _update_camera_transform()
    camera.current = true


func _update_camera_transform() -> void:
    if not is_instance_valid(camera):
        return
    camera.global_position = camera_focus + Vector3(0.0, CAMERA_HEIGHT, CAMERA_DISTANCE)
    camera.look_at(camera_focus, Vector3.UP)


func _build_hud() -> void:
    var canvas := CanvasLayer.new()
    add_child(canvas)
    var panel := PanelContainer.new()
    panel.position = Vector2(16.0, 16.0)
    panel.custom_minimum_size = Vector2(390.0, 68.0)
    var panel_style := StyleBoxFlat.new()
    panel_style.bg_color = Color(0.08, 0.12, 0.10, 0.91)
    panel_style.border_color = Color("#b28a4c")
    panel_style.set_border_width_all(2)
    panel_style.set_corner_radius_all(12)
    panel_style.content_margin_left = 16
    panel_style.content_margin_right = 16
    panel_style.content_margin_top = 10
    panel_style.content_margin_bottom = 10
    panel.add_theme_stylebox_override("panel", panel_style)
    canvas.add_child(panel)
    selection_rect = ColorRect.new()
    selection_rect.color = Color(0.95, 0.82, 0.25, 0.18)
    selection_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
    selection_rect.visible = false
    selection_rect.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
    canvas.add_child(selection_rect)
    hud_label = Label.new()
    hud_label.text = "ПОЛЕ БИТВЫ  ·  Выбрано: 0"
    hud_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    hud_label.add_theme_font_size_override("font_size", 16)
    hud_label.add_theme_color_override("font_color", Color("#f0e2c2"))
    panel.add_child(hud_label)

    var back_button := Button.new()
    back_button.text = "✦  МЕНЮ"
    back_button.position = Vector2(0.0, 16.0)
    back_button.anchor_left = 1.0
    back_button.anchor_right = 1.0
    back_button.offset_left = -154.0
    back_button.offset_right = -16.0
    back_button.custom_minimum_size = Vector2(138.0, 58.0)
    var back_style := StyleBoxFlat.new()
    back_style.bg_color = Color("#26372d")
    back_style.border_color = Color("#a9874f")
    back_style.set_border_width_all(2)
    back_style.set_corner_radius_all(10)
    back_button.add_theme_stylebox_override("normal", back_style)
    back_button.add_theme_color_override("font_color", Color("#f0e2c2"))
    back_button.pressed.connect(func() -> void:
        get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")
    )
    canvas.add_child(back_button)

    var camera_controls := HBoxContainer.new()
    camera_controls.anchor_left = 1.0
    camera_controls.anchor_top = 1.0
    camera_controls.anchor_right = 1.0
    camera_controls.anchor_bottom = 1.0
    camera_controls.offset_left = -292.0
    camera_controls.offset_top = -82.0
    camera_controls.offset_right = -16.0
    camera_controls.offset_bottom = -16.0
    camera_controls.add_theme_constant_override("separation", 8)
    canvas.add_child(camera_controls)
    _add_camera_control(camera_controls, "−", _zoom_out)
    _add_camera_control(camera_controls, "+", _zoom_in)
    _add_camera_control(camera_controls, "◎", _center_camera)


func _add_camera_control(parent: HBoxContainer, caption: String, action: Callable) -> void:
    var button := Button.new()
    button.text = caption
    button.custom_minimum_size = Vector2(76.0, 60.0)
    button.add_theme_font_size_override("font_size", 25)
    button.add_theme_color_override("font_color", Color("#f0e2c2"))
    var style := StyleBoxFlat.new()
    style.bg_color = Color(0.08, 0.12, 0.10, 0.94)
    style.border_color = Color("#b28a4c")
    style.set_border_width_all(2)
    style.set_corner_radius_all(10)
    button.add_theme_stylebox_override("normal", style)
    button.pressed.connect(action)
    parent.add_child(button)


func _zoom_in() -> void:
    camera.size = maxf(24.0, camera.size - 5.0)


func _zoom_out() -> void:
    camera.size = minf(90.0, camera.size + 5.0)


func _center_camera() -> void:
    if not selected_units.is_empty():
        var center := Vector3.ZERO
        var count := 0
        for unit in selected_units:
            if is_instance_valid(unit):
                center += unit.global_position
                count += 1
        if count > 0:
            camera_focus = center / float(count)
    else:
        camera_focus = Vector3.ZERO
    _clamp_camera_focus()
    _update_camera_transform()


func _clamp_camera_focus() -> void:
    camera_focus.x = clampf(camera_focus.x, -WORLD_HALF_SIZE.x, WORLD_HALF_SIZE.x)
    camera_focus.z = clampf(camera_focus.z, -WORLD_HALF_SIZE.y, WORLD_HALF_SIZE.y)


func _spawn_test_armies() -> void:
    for i in range(6):
        var friendly_position := Vector3(-24.0 + float(i % 3) * 4.0, 0.0, -8.0 + float(i / 3) * 5.0)
        _spawn_unit("spear", friendly_position, false)
        var enemy_position := Vector3(18.0 + float(i % 3) * 4.0, 0.0, -8.0 + float(i / 3) * 5.0)
        _spawn_unit("spear", enemy_position, true)


func _spawn_unit(kind: String, position: Vector3, is_enemy: bool) -> Node3D:
    var unit := Node3D.new()
    unit.name = ("Enemy_" if is_enemy else "Player_") + kind + "_" + str(units.size() + 1)
    unit.set_meta("kind", kind)
    unit.set_meta("enemy", is_enemy)
    unit.set_meta("moving", false)
    unit.set_meta("move_target", position)
    unit.set_meta("max_health", 100.0)
    unit.set_meta("health", 100.0)
    unit.set_meta("armor", 3.0 if kind == "spear" else (2.0 if kind == "cavalry" else 1.0))
    unit.set_meta("attack_damage", 12.0 if kind == "spear" else (24.0 if kind == "cavalry" else 18.0))
    unit.set_meta("attack_cooldown", 1.0 if kind == "spear" else (1.2 if kind == "cavalry" else 1.4))
    unit.set_meta("attack_timer", 0.0)
    unit.set_meta("attack_range", 2.2 if kind == "cavalry" else (MELEE_RANGE if kind == "spear" else COMBAT_DETECTION_RANGE))
    unit.set_meta("attack_target", false)
    unit.set_meta("hit_flash_timer", 0.0)

    if not headless_test_mode:
        var material := StandardMaterial3D.new()
        material.albedo_color = Color("#a94d43") if is_enemy else Color("#397fa9")
        material.roughness = 0.78

        var body := MeshInstance3D.new()
        var body_mesh := CapsuleMesh.new()
        body_mesh.radius = 0.48
        body_mesh.height = 1.65
        body.mesh = body_mesh
        body.position.y = 1.0
        body.material_override = material
        unit.add_child(body)

        var head := MeshInstance3D.new()
        var head_mesh := SphereMesh.new()
        head_mesh.radius = 0.3
        head_mesh.height = 0.6
        head.mesh = head_mesh
        head.position.y = 2.0
        head.material_override = material
        unit.add_child(head)

        var selection_ring := MeshInstance3D.new()
        var ring_mesh := CylinderMesh.new()
        ring_mesh.top_radius = 0.82
        ring_mesh.bottom_radius = 0.82
        ring_mesh.height = 0.045
        selection_ring.mesh = ring_mesh
        selection_ring.position.y = 0.05
        var ring_material := StandardMaterial3D.new()
        ring_material.albedo_color = Color("#f1d45c")
        ring_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
        selection_ring.material_override = ring_material
        selection_ring.visible = false
        selection_ring.name = "SelectionRing"
        unit.add_child(selection_ring)
        _build_unit_combat_visuals(unit)

    unit.position = _clamp_world(position)
    add_child(unit)
    units.append(unit)
    return unit

func _process(delta: float) -> void:
    var keyboard_pan := Input.get_vector("move_left", "move_right", "move_up", "move_down")
    if keyboard_pan.length_squared() > 0.0:
        var pan_speed := camera.size * 0.72
        camera_focus.x += keyboard_pan.x * pan_speed * delta
        camera_focus.z += keyboard_pan.y * pan_speed * delta
        _clamp_camera_focus()
        _update_camera_transform()
    for unit in units:
        if not is_instance_valid(unit) or not bool(unit.get_meta("moving", false)):
            continue
        var path: Array = unit.get_meta("move_path", [])
        var path_index := int(unit.get_meta("path_index", 0))
        if path_index >= path.size():
            unit.set_meta("moving", false)
            continue
        var waypoint: Vector3 = path[path_index]
        var flat_waypoint := Vector3(waypoint.x, unit.position.y, waypoint.z)
        var movement_speed := UNIT_MOVE_SPEED * (1.3 if String(unit.get_meta("kind", "")) == "cavalry" else 1.0)
        unit.position = unit.position.move_toward(flat_waypoint, movement_speed * delta)
        if Vector2(unit.position.x - waypoint.x, unit.position.z - waypoint.z).length() < 0.24:
            unit.position = flat_waypoint
            path_index += 1
            unit.set_meta("path_index", path_index)
            if path_index >= path.size():
                unit.set_meta("moving", false)
    _process_combat(delta)
    _process_projectiles(delta)
    _update_unit_visuals(delta)
    _resolve_unit_collisions()


func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventMouseButton:
        if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
            pointer_down = true
            pointer_moved = false
            pointer_start = event.position
            pointer_current = event.position
            drag_select_mode = is_instance_valid(_unit_at_screen(event.position))
        elif event.button_index == MOUSE_BUTTON_LEFT and not event.pressed and pointer_down:
            if pointer_moved and drag_select_mode:
                _select_units_in_screen_rect(pointer_start, event.position)
            elif not pointer_moved:
                _handle_tap(event.position)
            pointer_down = false
            selection_rect.visible = false
        elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
            _issue_move(_world_from_screen(event.position))
        elif event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
            camera.size = maxf(28.0, camera.size - 4.0)
        elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
            camera.size = minf(82.0, camera.size + 4.0)
    elif event is InputEventScreenTouch:
        if event.pressed:
            touch_points[event.index] = event.position
            if touch_points.size() == 1:
                pointer_down = true
                pointer_moved = false
                pointer_start = event.position
                pointer_current = event.position
                drag_select_mode = is_instance_valid(_unit_at_screen(event.position))
            else:
                # A second finger switches the gesture to camera zoom; it must
                # never accidentally select a unit or issue a movement order.
                pointer_down = false
                pointer_moved = true
                selection_rect.visible = false
                last_pinch_distance = 0.0
        else:
            var was_single_pointer := touch_points.size() == 1 and pointer_down
            touch_points.erase(event.index)
            if was_single_pointer:
                if pointer_moved and drag_select_mode:
                    _select_units_in_screen_rect(pointer_start, event.position)
                elif not pointer_moved:
                    _handle_tap(event.position)
            pointer_down = false
            selection_rect.visible = false
            last_pinch_distance = 0.0
    elif event is InputEventMouseMotion and pointer_down:
        _update_pointer_drag(event.position, event.relative)
    elif event is InputEventScreenDrag:
        touch_points[event.index] = event.position
        if touch_points.size() >= 2:
            _update_pinch_zoom()
        elif pointer_down:
            _update_pointer_drag(event.position, event.relative)


func _update_pointer_drag(position: Vector2, relative: Vector2) -> void:
    pointer_current = position
    if position.distance_to(pointer_start) > 9.0:
        pointer_moved = true
        if drag_select_mode:
            _update_selection_rect(position)
            return
        var world_per_pixel := camera.size / maxf(1.0, get_viewport().get_visible_rect().size.y)
        var right := camera.global_transform.basis.x
        right.y = 0.0
        right = right.normalized()
        var forward := -camera.global_transform.basis.z
        forward.y = 0.0
        forward = forward.normalized()
        camera_focus -= right * relative.x * world_per_pixel
        camera_focus += forward * relative.y * world_per_pixel
        _clamp_camera_focus()
        _update_camera_transform()


func _update_selection_rect(position: Vector2) -> void:
    var rect := Rect2(pointer_start, position - pointer_start).abs()
    selection_rect.position = rect.position
    selection_rect.size = rect.size
    selection_rect.visible = true


func _unit_at_screen(screen_position: Vector2) -> Node3D:
    var nearest: Node3D
    var nearest_distance := UNIT_PICK_RADIUS
    for unit in units:
        if bool(unit.get_meta("enemy", false)):
            continue
        var projected := camera.unproject_position(unit.global_position + Vector3.UP)
        var distance := projected.distance_to(screen_position)
        if distance < nearest_distance:
            nearest_distance = distance
            nearest = unit
    return nearest


func _select_units_in_screen_rect(first: Vector2, second: Vector2) -> void:
    var rect := Rect2(first, second - first).abs()
    var new_selection: Array[Node3D] = []
    for unit in units:
        if bool(unit.get_meta("enemy", false)):
            continue
        var projected := camera.unproject_position(unit.global_position + Vector3.UP)
        if rect.has_point(projected):
            new_selection.append(unit)
    _set_selection(new_selection)
    selection_rect.visible = false


func _update_pinch_zoom() -> void:
    var points: Array = touch_points.values()
    if points.size() < 2:
        last_pinch_distance = 0.0
        return
    var distance: float = points[0].distance_to(points[1])
    if last_pinch_distance > 0.0:
        camera.size = clampf(camera.size * last_pinch_distance / maxf(1.0, distance), 24.0, 90.0)
    last_pinch_distance = distance


func _handle_tap(screen_position: Vector2) -> void:
    var nearest := _unit_at_screen(screen_position)
    if is_instance_valid(nearest):
        _set_selection([nearest])
    elif not selected_units.is_empty():
        _issue_move(_world_from_screen(screen_position))


func _issue_move(destination: Vector3) -> void:
    if selected_units.is_empty():
        return
    var columns := mini(3, selected_units.size())
    var rows := ceili(float(selected_units.size()) / float(columns))
    for i in range(selected_units.size()):
        var unit := selected_units[i]
        if not is_instance_valid(unit):
            continue
        var row := floori(float(i) / float(columns))
        var column := i % columns
        var row_width := mini(columns, selected_units.size() - row * columns)
        var offset_x := (float(column) - float(row_width - 1) * 0.5) * 2.2
        var offset_z := (float(row) - float(rows - 1) * 0.5) * 2.2
        var target := _clamp_world(destination + Vector3(offset_x, 0.0, offset_z))
        var path := _find_path(unit.position, target)
        unit.set_meta("move_target", target)
        unit.set_meta("move_path", path)
        unit.set_meta("path_index", 0)
        unit.set_meta("moving", not path.is_empty())
    _refresh_selection_label("Приказ на перемещение отдан.")




func _build_unit_combat_visuals(unit: Node3D) -> void:
    var bar := Node3D.new()
    bar.name = "HealthBar"
    bar.position = Vector3(0.0, 2.65, 0.0)
    unit.add_child(bar)

    var background := MeshInstance3D.new()
    var background_mesh := BoxMesh.new()
    background_mesh.size = Vector3(1.45, 0.13, 0.07)
    background.mesh = background_mesh
    var background_material := StandardMaterial3D.new()
    background_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    background_material.albedo_color = Color(0.12, 0.08, 0.07, 0.9)
    background.material_override = background_material
    bar.add_child(background)

    var fill := MeshInstance3D.new()
    fill.name = "Fill"
    var fill_mesh := BoxMesh.new()
    fill_mesh.size = Vector3(1.35, 0.085, 0.085)
    fill.mesh = fill_mesh
    var fill_material := StandardMaterial3D.new()
    fill_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    fill_material.albedo_color = Color("#58c96b")
    fill.material_override = fill_material
    fill.position.z = -0.055
    bar.add_child(fill)
    _update_health_bar(unit)


func _update_health_bar(unit: Node3D) -> void:
    if headless_test_mode or not is_instance_valid(unit):
        return
    var bar := unit.get_node_or_null("HealthBar") as Node3D
    if not is_instance_valid(bar):
        return
    var fill := bar.get_node_or_null("Fill") as MeshInstance3D
    if not is_instance_valid(fill):
        return
    var maximum := maxf(1.0, float(unit.get_meta("max_health", 100.0)))
    var fraction := clampf(float(unit.get_meta("health", maximum)) / maximum, 0.0, 1.0)
    fill.scale.x = maxf(0.001, fraction)
    fill.position.x = -0.675 + 0.675 * fraction
    var material := fill.material_override as StandardMaterial3D
    if fraction <= 0.3:
        material.albedo_color = Color("#df5148")
    elif fraction <= 0.6:
        material.albedo_color = Color("#e6b94c")
    else:
        material.albedo_color = Color("#58c96b")


func _create_arrow_visual() -> Node3D:
    var arrow := Node3D.new()
    arrow.name = "ArrowProjectile"
    var shaft := MeshInstance3D.new()
    var shaft_mesh := CylinderMesh.new()
    shaft_mesh.top_radius = 0.035
    shaft_mesh.bottom_radius = 0.035
    shaft_mesh.height = 0.62
    shaft.mesh = shaft_mesh
    var material := StandardMaterial3D.new()
    material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    material.albedo_color = Color("#e9d39a")
    material.emission_enabled = true
    material.emission = Color("#8d7040")
    shaft.material_override = material
    arrow.add_child(shaft)
    var tip := MeshInstance3D.new()
    var tip_mesh := SphereMesh.new()
    tip_mesh.radius = 0.09
    tip_mesh.height = 0.18
    tip.mesh = tip_mesh
    tip.position.y = -0.34
    tip.material_override = material
    arrow.add_child(tip)
    return arrow


func _update_unit_visuals(delta: float) -> void:
    if headless_test_mode:
        return
    for unit in units:
        if not is_instance_valid(unit):
            continue
        var flash := maxf(0.0, float(unit.get_meta("hit_flash_timer", 0.0)) - delta)
        unit.set_meta("hit_flash_timer", flash)
        var body := unit.get_node_or_null("MeshInstance3D") as MeshInstance3D
        if is_instance_valid(body):
            var material := body.material_override as StandardMaterial3D
            if is_instance_valid(material):
                if flash > 0.0:
                    material.albedo_color = Color("#fff1cf")
                else:
                    material.albedo_color = Color("#a94d43") if bool(unit.get_meta("enemy", false)) else Color("#397fa9")
        _update_health_bar(unit)


func _process_combat(delta: float) -> void:
    for unit in units:
        if not is_instance_valid(unit):
            continue
        var timer := maxf(0.0, float(unit.get_meta("attack_timer", 0.0)) - delta)
        unit.set_meta("attack_timer", timer)
        var target = unit.get_meta("attack_target", false)
        if not is_instance_valid(target) or bool(target.get_meta("enemy", false)) == bool(unit.get_meta("enemy", false)):
            target = _find_combat_target(unit)
            unit.set_meta("attack_target", target)
        if not is_instance_valid(target):
            continue
        var distance := Vector2(unit.position.x - target.position.x, unit.position.z - target.position.z).length()
        var is_archer := String(unit.get_meta("kind", "spear")) == "archer"
        var attack_range := float(unit.get_meta("attack_range", MELEE_RANGE))
        if distance > attack_range:
            if not is_archer and not bool(unit.get_meta("moving", false)):
                var approach := _find_path(unit.position, target.position)
                unit.set_meta("move_path", approach)
                unit.set_meta("path_index", 0)
                unit.set_meta("moving", not approach.is_empty())
            continue
        # A melee unit must stop its previous approach order once it reaches
        # attack range; otherwise it can walk through or past its target.
        if not is_archer:
            unit.set_meta("moving", false)
            unit.set_meta("move_path", [])
            unit.set_meta("path_index", 0)
        if timer > 0.0:
            continue
        unit.set_meta("attack_timer", float(unit.get_meta("attack_cooldown", 1.0)))
        if is_archer:
            _fire_projectile(unit, target)
        else:
            _apply_damage(target, float(unit.get_meta("attack_damage", 12.0)))


func _find_combat_target(unit: Node3D) -> Node3D:
    var best_target: Node3D
    var best_distance := COMBAT_DETECTION_RANGE
    for candidate in units:
        if not is_instance_valid(candidate) or candidate == unit:
            continue
        if bool(candidate.get_meta("enemy", false)) == bool(unit.get_meta("enemy", false)):
            continue
        var distance := Vector2(candidate.position.x - unit.position.x, candidate.position.z - unit.position.z).length()
        if distance < best_distance and float(candidate.get_meta("health", 0.0)) > 0.0:
            best_distance = distance
            best_target = candidate
    return best_target


func _apply_damage(target: Node3D, raw_damage: float) -> void:
    if not is_instance_valid(target):
        return
    var armor := maxf(0.0, float(target.get_meta("armor", 0.0)))
    var damage := maxf(1.0, raw_damage - armor)
    var health := maxf(0.0, float(target.get_meta("health", 0.0)) - damage)
    target.set_meta("health", health)
    target.set_meta("hit_flash_timer", 0.16)
    _update_health_bar(target)
    if health <= 0.0:
        _remove_combat_unit(target)


func _fire_projectile(attacker: Node3D, target: Node3D) -> void:
    if not is_instance_valid(target):
        return
    var projectile_visual: Node3D
    if not headless_test_mode:
        projectile_visual = _create_arrow_visual()
        add_child(projectile_visual)
        projectile_visual.global_position = attacker.global_position + Vector3.UP * 1.5
    projectiles.append({
        "id": next_projectile_id,
        "position": attacker.position + Vector3.UP * 1.5,
        "target": target,
        "damage": float(attacker.get_meta("attack_damage", 18.0)),
        "speed": PROJECTILE_SPEED,
        "visual": projectile_visual
    })
    next_projectile_id += 1


func _process_projectiles(delta: float) -> void:
    var remaining: Array[Dictionary] = []
    for projectile in projectiles:
        var target = projectile.get("target", null)
        var visual = projectile.get("visual", null)
        if not is_instance_valid(target):
            if is_instance_valid(visual):
                visual.queue_free()
            continue
        var projectile_position: Vector3 = projectile.get("position", Vector3.ZERO)
        var destination: Vector3 = target.position + Vector3.UP * 1.0
        var next_position := projectile_position.move_toward(destination, float(projectile.get("speed", PROJECTILE_SPEED)) * delta)
        if is_instance_valid(visual):
            visual.global_position = next_position
            var travel_direction := destination - next_position
            if travel_direction.length_squared() > 0.001:
                visual.quaternion = Quaternion(Vector3.UP, travel_direction.normalized())
        if next_position.distance_to(destination) <= 0.35:
            _apply_damage(target, float(projectile.get("damage", 18.0)))
            if is_instance_valid(visual):
                visual.queue_free()
        else:
            projectile["position"] = next_position
            remaining.append(projectile)
    projectiles = remaining


func _remove_combat_unit(target: Node3D) -> void:
    if not is_instance_valid(target):
        return
    units.erase(target)
    selected_units.erase(target)
    for unit in units:
        if not is_instance_valid(unit):
            continue
        var current_target = unit.get_meta("attack_target", false)
        if current_target is Node3D and current_target == target:
            unit.set_meta("attack_target", false)
    if not headless_test_mode:
        target.queue_free()
    else:
        target.free()
    _refresh_selection_label("Отряд уничтожен.")


func _resolve_unit_collisions() -> void:
    # Keep formations separated within each army. Opposing units may approach
    # one another for melee combat, so collision resolution is faction-local.
    for enemy_faction in [false, true]:
        var faction_units: Array[Node3D] = []
        for unit in units:
            if is_instance_valid(unit) and bool(unit.get_meta("enemy", false)) == enemy_faction:
                faction_units.append(unit)
        for _pass in range(3):
            for i in range(faction_units.size()):
                for j in range(i + 1, faction_units.size()):
                    var first := faction_units[i]
                    var second := faction_units[j]
                    var difference := Vector2(second.position.x - first.position.x, second.position.z - first.position.z)
                    var distance := difference.length()
                    if distance >= UNIT_SEPARATION:
                        continue
                    var direction := Vector2.RIGHT.rotated(float(i * 31 + j * 17) * 0.41) if distance < 0.001 else difference / distance
                    var push := (UNIT_SEPARATION - distance) * 0.5
                    var first_position := _clamp_world(first.position - Vector3(direction.x * push, 0.0, direction.y * push))
                    var second_position := _clamp_world(second.position + Vector3(direction.x * push, 0.0, direction.y * push))
                    if not _is_world_position_blocked(first_position):
                        first.position = first_position
                    if not _is_world_position_blocked(second_position):
                        second.position = second_position


func _set_selection(new_selection: Array[Node3D]) -> void:
    selected_units = new_selection
    for unit in units:
        var ring := unit.get_node_or_null("SelectionRing") as MeshInstance3D
        if is_instance_valid(ring):
            ring.visible = selected_units.has(unit)
    _refresh_selection_label()


func _refresh_selection_label(message: String = "") -> void:
    if not is_instance_valid(hud_label):
        return
    if message.is_empty():
        hud_label.text = "3D-полигон | Выбрано: %d | Перетащить — камера, колесо/масштаб — приближение" % selected_units.size()
    else:
        hud_label.text = message


func _world_from_screen(screen_position: Vector2) -> Vector3:
    var ray_origin := camera.project_ray_origin(screen_position)
    var ray_direction := camera.project_ray_normal(screen_position)
    if absf(ray_direction.y) < 0.0001:
        return camera_focus
    var distance := -ray_origin.y / ray_direction.y
    if distance < 0.0:
        return camera_focus
    return _clamp_world(ray_origin + ray_direction * distance)


func _clamp_world(position: Vector3) -> Vector3:
    return Vector3(
        clampf(position.x, -WORLD_HALF_SIZE.x, WORLD_HALF_SIZE.x),
        0.0,
        clampf(position.z, -WORLD_HALF_SIZE.y, WORLD_HALF_SIZE.y)
    )
