extends Control

const WORLD_SIZE := Vector2(4096.0, 4096.0)

func _process(_delta: float) -> void:
    queue_redraw()


func _gui_input(event: InputEvent) -> void:
    var clicked := false
    var local_position := Vector2.ZERO
    if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
        clicked = true
        local_position = event.position
    elif event is InputEventScreenTouch and event.pressed:
        clicked = true
        local_position = event.position
    if not clicked:
        return
    _center_camera_at(local_position)
    accept_event()


func _center_camera_at(local_position: Vector2) -> void:
    var world := get_parent().get_parent()
    if world == null or size.x <= 0.0 or size.y <= 0.0:
        return
    var target := Vector2(
        clampf(local_position.x / size.x, 0.0, 1.0) * WORLD_SIZE.x,
        clampf(local_position.y / size.y, 0.0, 1.0) * WORLD_SIZE.y
    )
    world.set("camera_pos", target)
    world.call("_clamp_camera")
    world.queue_redraw()


func _draw() -> void:
    var world := get_parent().get_parent()
    if world == null:
        return
    var units: Array = world.get("units")
    var buildings: Array = world.get("buildings")
    var resources: Array = world.get("resource_nodes")
    var camera_position: Vector2 = world.get("camera_pos")
    var camera_zoom: float = float(world.get("camera_zoom"))
    var scale_x := size.x / WORLD_SIZE.x
    var scale_y := size.y / WORLD_SIZE.y
    var map_rect := Rect2(Vector2.ZERO, size)

    draw_rect(map_rect, Color("#c7b184"))
    draw_rect(Rect2(Vector2(0, 1800) * Vector2(scale_x, scale_y), Vector2(1750, 2296) * Vector2(scale_x, scale_y)), Color("#71865b"))
    draw_rect(Rect2(Vector2(2550, 0) * Vector2(scale_x, scale_y), Vector2(1546, 4096) * Vector2(scale_x, scale_y)), Color("#b99562"))
    draw_rect(Rect2(Vector2(1750, 0) * Vector2(scale_x, scale_y), Vector2(360, 4096) * Vector2(scale_x, scale_y)), Color("#63899a"))
    draw_rect(Rect2(Vector2(1740, 1940) * Vector2(scale_x, scale_y), Vector2(380, 250) * Vector2(scale_x, scale_y)), Color("#d5c293"))
    draw_rect(Rect2(Vector2(2420, 900) * Vector2(scale_x, scale_y), Vector2(500, 720) * Vector2(scale_x, scale_y)), Color("#77766d"))
    draw_rect(Rect2(Vector2(2600, 1450) * Vector2(scale_x, scale_y), Vector2(180, 170) * Vector2(scale_x, scale_y)), Color("#d5c293"))

    for node in resources:
        var point: Vector2 = Vector2(node["pos"]) * Vector2(scale_x, scale_y)
        draw_circle(point, 2.0, Color("#f0d26c"))

    for building in buildings:
        if float(building["hp"]) <= 0.0:
            continue
        var point: Vector2 = Vector2(building["pos"]) * Vector2(scale_x, scale_y)
        var building_color := Color("#d65b4d") if bool(building["enemy"]) else Color("#e6d29a")
        var building_size := Vector2(5.0, 5.0) if str(building["kind"]) == "palace" or str(building["kind"]) == "aul" else Vector2(3.0, 3.0)
        draw_rect(Rect2(point - building_size * 0.5, building_size), building_color)

    for unit in units:
        if float(unit["hp"]) <= 0.0:
            continue
        var point: Vector2 = Vector2(unit["pos"]) * Vector2(scale_x, scale_y)
        var unit_color := Color("#e35b52") if bool(unit["enemy"]) else Color("#6bd0e5")
        var radius := 1.5 if str(unit["kind"]) == "peasant" else 2.5
        draw_circle(point, radius, unit_color)

    var viewport_size: Vector2 = world.get_viewport_rect().size / maxf(0.6, camera_zoom)
    var camera_rect := Rect2(
        (camera_position - viewport_size * 0.5) * Vector2(scale_x, scale_y),
        viewport_size * Vector2(scale_x, scale_y)
    )
    draw_rect(camera_rect, Color("#fff3c9"), false, 1.5)
    draw_rect(map_rect, Color("#d8c59d"), false, 2.0)
