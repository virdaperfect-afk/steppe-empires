extends Node2D

const WORLD_SIZE := Vector2(2400.0, 1500.0)
const UNIT_DATA_PATH := "res://data/units.json"
const START_POSITION := Vector2(620.0, 760.0)

var defs: Dictionary = {}
var units: Array[Dictionary] = []
var selected: Array[int] = []
var resource_nodes: Array[Dictionary] = []

var resources := {"food": 400, "wood": 300, "gold": 200}
var enemy_resources := {"food": 360, "wood": 120}
var population := 0
var population_limit := 40

var resource_timer := 0.0
var enemy_income_timer := 0.0
var ai_timer := 0.0

var camera_pos := Vector2(900.0, 750.0)
var camera_zoom := 1.0
var mouse_dragging := false
var mouse_drag_start := Vector2.ZERO
var mouse_drag_screen_start := Vector2.ZERO
var touch_active := false
var touch_moved := false

var pending_order := "move"
var game_over := false
var formation_mode := "line"
var control_groups: Dictionary = {}
var next_unit_id := 1
var separation_timer := 0.0
var last_right_click_ms := 0
var last_right_click_position := Vector2.ZERO

var hud: CanvasLayer
var resource_label: Label
var status_label: Label


func _ready() -> void:
    var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(UNIT_DATA_PATH))
    if not parsed is Dictionary:
        push_error("Не удалось загрузить data/units.json")
        return
    defs = parsed
    resource_nodes = [
        {"type": "food", "pos": Vector2(620, 1080), "amount": 900.0, "radius": 34.0},
        {"type": "wood", "pos": Vector2(250, 1120), "amount": 900.0, "radius": 38.0},
        {"type": "gold", "pos": Vector2(820, 420), "amount": 700.0, "radius": 34.0}
    ]
    _make_hud()

    _spawn("jigit", Vector2(620, 760), false)
    _spawn("batyr", Vector2(680, 820), false)
    for i in range(5):
        _spawn("peasant", Vector2(450 + i * 25, 900), false)
    for i in range(7):
        _spawn("spear", Vector2(1760 + i * 22, 700 + (i % 3) * 35), true)
    for i in range(3):
        _spawn("archer", Vector2(1800 + i * 25, 850), true)

    _refresh_hud()
    _clamp_camera()
    queue_redraw()


func _make_hud() -> void:
    hud = CanvasLayer.new()
    add_child(hud)

    var panel := PanelContainer.new()
    panel.position = Vector2(10, 10)
    panel.custom_minimum_size = Vector2(550, 112)
    hud.add_child(panel)

    var column := VBoxContainer.new()
    column.add_theme_constant_override("separation", 5)
    panel.add_child(column)

    resource_label = Label.new()
    resource_label.add_theme_font_size_override("font_size", 16)
    column.add_child(resource_label)

    status_label = Label.new()
    status_label.text = "Выбери отряд. Затем укажи точку назначения."
    status_label.add_theme_font_size_override("font_size", 14)
    column.add_child(status_label)

    var recruit_row := HBoxContainer.new()
    recruit_row.add_theme_constant_override("separation", 5)
    column.add_child(recruit_row)

    var recruits := [
        ["Крестьянин", "peasant"],
        ["Копейщик", "spear"],
        ["Лучник", "archer"],
        ["Джигит", "jigit"],
        ["Батыр", "batyr"]
    ]
    for item in recruits:
        var button := Button.new()
        button.text = item[0]
        button.custom_minimum_size = Vector2(98, 42)
        button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        button.pressed.connect(_hire.bind(item[1]))
        recruit_row.add_child(button)

    var action_row := HBoxContainer.new()
    action_row.position = Vector2(10, 132)
    action_row.add_theme_constant_override("separation", 6)
    hud.add_child(action_row)

    var actions := [
        ["Движение", "move"],
        ["Атака-марш", "attack_move"],
        ["Собирать", "gather"],
        ["Строй: линия", "formation"],
        ["Вся армия", "select_army"],
        ["Стоп", "stop"],
        ["Заново", "restart"]
    ]
    for item in actions:
        var button := Button.new()
        button.text = item[0]
        button.custom_minimum_size = Vector2(100, 48)
        button.pressed.connect(_action.bind(item[1]))
        action_row.add_child(button)


func _refresh_hud() -> void:
    if is_instance_valid(resource_label):
        resource_label.text = "Еда %d   Дерево %d   Золото %d   Войско %d/%d   Выбрано %d" % [
            resources["food"], resources["wood"], resources["gold"],
            population, population_limit, selected.size()
        ]


func _set_status(message: String) -> void:
    if is_instance_valid(status_label):
        status_label.text = message


func _spawn(kind: String, position: Vector2, enemy: bool) -> void:
    if not defs.has(kind):
        push_warning("Неизвестный тип юнита: " + kind)
        return
    var data: Dictionary = defs[kind]
    units.append({
        "id": next_unit_id,
        "kind": kind,
        "unit_name": str(data.get("name", kind)),
        "pos": _world_clamp(position),
        "hp": float(data.get("hp", 50)),
        "max_hp": float(data.get("hp", 50)),
        "attack": float(data.get("attack", 5)),
        "speed": float(data.get("speed", 80)),
        "armor": float(data.get("armor", 0)),
        "range": float(data.get("range", 30)),
        "enemy": enemy,
        "cooldown": randf_range(0.0, 0.5),
        "order": "idle",
        "target": Vector2.ZERO,
        "gather_node": -1,
        "gather_timer": 0.0
    })
    next_unit_id += 1
    if not enemy:
        population += 1


func _hire(kind: String) -> void:
    if game_over or not defs.has(kind):
        return
    var data: Dictionary = defs[kind]
    var cost: Array = data.get("cost", [0, 0, 0])
    if population >= population_limit:
        _set_status("Достигнут предел населения. Увеличь его в следующих постройках.")
        return
    if resources["food"] < cost[0] or resources["wood"] < cost[1] or resources["gold"] < cost[2]:
        _set_status("Не хватает ресурсов для найма: " + str(data.get("name", kind)))
        return

    resources["food"] -= cost[0]
    resources["wood"] -= cost[1]
    resources["gold"] -= cost[2]
    var spawn_position := Vector2(410 + randf_range(-35, 35), 760 + randf_range(-35, 35))
    _spawn(kind, spawn_position, false)
    _set_status("Нанят: " + str(data.get("name", kind)))
    _refresh_hud()
    queue_redraw()


func _action(action: String) -> void:
    if action == "formation":
        if formation_mode == "line":
            formation_mode = "wedge"
        elif formation_mode == "wedge":
            formation_mode = "square"
        else:
            formation_mode = "line"
        _set_status("Строй армии: " + _formation_name())
        _refresh_hud()
        queue_redraw()
        return
    if action == "select_army":
        selected.clear()
        for i in range(units.size()):
            if not units[i]["enemy"] and float(units[i]["hp"]) > 0.0:
                selected.append(i)
        _set_status("Выбрана вся армия: %d отрядов." % selected.size())
        _refresh_hud()
        queue_redraw()
        return
    if action == "restart":
        get_tree().reload_current_scene()
        return
    if selected.is_empty():
        _set_status("Сначала выбери один или несколько своих отрядов.")
        return
    if action == "stop":
        for index in selected:
            if index >= 0 and index < units.size():
                units[index]["order"] = "idle"
                units[index]["target"] = units[index]["pos"]
        pending_order = "move"
        _set_status("Отряды остановлены.")
    else:
        pending_order = action
        if action == "attack_move":
            _set_status("Режим атаки-марша: нажми на точку карты.")
        elif action == "gather":
            _set_status("Выбери крестьянина, затем нажми на месторождение.")
        else:
            _set_status("Режим движения: нажми на точку карты.")
    _refresh_hud()
    queue_redraw()


func _issue_order_at(world_position: Vector2) -> void:
    if selected.is_empty():
        return
    var destination := _world_clamp(world_position)
    if pending_order == "gather":
        var node_index := _nearest_resource_node(destination, 100.0)
        if node_index < 0:
            _set_status("Рядом нет месторождения. Выбери участок с едой, деревом или золотом.")
            return
        var assigned := 0
        for index in selected:
            if index < 0 or index >= units.size():
                continue
            if units[index]["enemy"] or units[index]["kind"] != "peasant":
                continue
            units[index]["order"] = "gather"
            units[index]["gather_node"] = node_index
            units[index]["gather_timer"] = 0.0
            units[index]["target"] = resource_nodes[node_index]["pos"]
            assigned += 1
        if assigned == 0:
            _set_status("Ресурсы добывают только крестьяне. Выбери крестьян.")
        else:
            _set_status("Крестьяне отправлены добывать: " + _resource_name(str(resource_nodes[node_index]["type"])))
        _refresh_hud()
        queue_redraw()
        return
    var count := selected.size()
    for slot in range(count):
        var index := selected[slot]
        if index < 0 or index >= units.size():
            continue
        var offset := _formation_offset(slot, count)
        units[index]["target"] = _world_clamp(destination + offset)
        units[index]["order"] = pending_order
    _set_status("Приказ отдан: " + ("атака-марш" if pending_order == "attack_move" else "движение"))
    _refresh_hud()
    queue_redraw()


func _formation_name() -> String:
    match formation_mode:
        "wedge": return "клин"
        "square": return "каре"
    return "линия"


func _formation_offset(slot: int, count: int) -> Vector2:
    if formation_mode == "wedge":
        var row := int(floor(sqrt(float(slot))))
        var first_in_row := row * row
        var position_in_row := slot - first_in_row
        return Vector2((float(position_in_row) - float(row) * 0.5) * 30.0, float(row) * 30.0)
    if formation_mode == "square":
        var columns := maxi(1, int(ceil(sqrt(float(count)))))
        var row := int(slot / columns)
        var column := slot % columns
        var rows := int(ceil(float(count) / float(columns)))
        return Vector2((float(column) - float(columns - 1) * 0.5) * 30.0, (float(row) - float(rows - 1) * 0.5) * 30.0)
    return Vector2((float(slot) - float(count - 1) * 0.5) * 30.0, 0.0)


func _handle_tap(world_position: Vector2) -> void:
    var nearest := -1
    var nearest_distance := 46.0
    for i in range(units.size()):
        if units[i]["enemy"] or units[i]["hp"] <= 0:
            continue
        var distance: float = units[i]["pos"].distance_to(world_position)
        if distance < nearest_distance:
            nearest_distance = distance
            nearest = i

    if nearest >= 0:
        if not Input.is_key_pressed(KEY_SHIFT):
            selected.clear()
        if not selected.has(nearest):
            selected.append(nearest)
        _set_status("Выбран: " + str(units[nearest]["unit_name"]) + ". Выбери приказ.")
        _refresh_hud()
        queue_redraw()
    elif not selected.is_empty():
        _issue_order_at(world_position)


func _select_rectangle(start: Vector2, finish: Vector2, additive: bool = false) -> void:
    if not additive:
        selected.clear()
    var area := Rect2(start, finish - start).abs()
    for i in range(units.size()):
        if units[i]["enemy"] or units[i]["hp"] <= 0:
            continue
        if area.has_point(units[i]["pos"]):
            selected.append(i)
    _set_status("Выбрано отрядов: %d" % selected.size())
    _refresh_hud()
    queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
    if game_over:
        return

    if event is InputEventMouseButton:
        if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
            mouse_dragging = true
            mouse_drag_screen_start = event.position
            mouse_drag_start = _screen_to_world(event.position)
        elif event.button_index == MOUSE_BUTTON_LEFT and not event.pressed and mouse_dragging:
            var finish := _screen_to_world(event.position)
            if mouse_drag_screen_start.distance_to(event.position) > 14.0:
                _select_rectangle(mouse_drag_start, finish, Input.is_key_pressed(KEY_SHIFT))
            else:
                _handle_tap(finish)
            mouse_dragging = false
        elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
            var now_ms := Time.get_ticks_msec()
            var world_click := _screen_to_world(event.position)
            if now_ms - last_right_click_ms <= 420 and world_click.distance_to(last_right_click_position) <= 64.0:
                pending_order = "attack_move"
            elif pending_order != "gather":
                pending_order = "move"
            last_right_click_ms = now_ms
            last_right_click_position = world_click
            _issue_order_at(world_click)
        elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
            camera_zoom = minf(1.8, camera_zoom + 0.1)
            _clamp_camera()
            queue_redraw()
        elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
            camera_zoom = maxf(0.55, camera_zoom - 0.1)
            _clamp_camera()
            queue_redraw()

    elif event is InputEventScreenTouch:
        if event.pressed:
            touch_active = true
            touch_moved = false
        elif touch_active:
            if not touch_moved:
                _handle_tap(_screen_to_world(event.position))
            touch_active = false
            queue_redraw()

    elif event is InputEventScreenDrag:
        if touch_active:
            if event.relative.length() > 2.0:
                touch_moved = true
            camera_pos -= event.relative / camera_zoom
            _clamp_camera()
            queue_redraw()

    elif event is InputEventKey and event.pressed and not event.echo:
        if event.keycode >= KEY_1 and event.keycode <= KEY_9:
            var group_id: int = int(event.keycode - KEY_0)
            if event.ctrl_pressed:
                var saved_ids: Array[int] = []
                for unit_index in selected:
                    if unit_index >= 0 and unit_index < units.size():
                        saved_ids.append(int(units[unit_index]["id"]))
                control_groups[group_id] = saved_ids
                _set_status("Группа %d сохранена: %d отрядов." % [group_id, saved_ids.size()])
            else:
                selected.clear()
                for unit_index in range(units.size()):
                    if not units[unit_index]["enemy"] and int(units[unit_index]["id"]) in control_groups.get(group_id, []):
                        selected.append(unit_index)
                _set_status("Группа %d: %d отрядов." % [group_id, selected.size()])
            _refresh_hud()
            queue_redraw()
            return
        var step := 60.0 / camera_zoom
        if event.keycode == KEY_W:
            camera_pos.y -= step
        elif event.keycode == KEY_S:
            camera_pos.y += step
        elif event.keycode == KEY_A:
            camera_pos.x -= step
        elif event.keycode == KEY_D:
            camera_pos.x += step
        elif event.keycode == KEY_ESCAPE:
            selected.clear()
            _set_status("Выбор снят.")
            _refresh_hud()
        _clamp_camera()
        queue_redraw()


func _process(delta: float) -> void:
    if game_over:
        return

    resource_timer += delta
    enemy_income_timer += delta
    ai_timer += delta
    separation_timer += delta

    if resource_timer >= 5.0:
        resource_timer = 0.0
        resources["food"] = mini(9999, resources["food"] + 18)
        resources["wood"] = mini(9999, resources["wood"] + 10)
        resources["gold"] = mini(9999, resources["gold"] + 5)

    if enemy_income_timer >= 8.0:
        enemy_income_timer = 0.0
        enemy_resources["food"] = mini(9999, enemy_resources["food"] + 24)
        enemy_resources["wood"] = mini(9999, enemy_resources["wood"] + 12)

    if ai_timer >= 0.5:
        ai_timer = 0.0
        _ai_tick()

    for i in range(units.size()):
        var unit: Dictionary = units[i]
        if unit["hp"] <= 0:
            continue

        unit["cooldown"] = float(unit["cooldown"]) - delta
        var order: String = unit["order"]
        var target_index := -1

        if order == "idle":
            target_index = _nearest_enemy(i, 150.0)
        elif order == "attack_move":
            target_index = _nearest_enemy(i, 280.0)

        if order == "gather":
            var node_index := int(unit["gather_node"])
            if node_index < 0 or node_index >= resource_nodes.size() or float(resource_nodes[node_index]["amount"]) <= 0.0:
                unit["order"] = "idle"
                unit["gather_node"] = -1
            else:
                var node: Dictionary = resource_nodes[node_index]
                var node_distance: float = unit["pos"].distance_to(node["pos"])
                if node_distance > float(node["radius"]):
                    unit["pos"] = unit["pos"].move_toward(node["pos"], float(unit["speed"]) * delta)
                else:
                    unit["gather_timer"] = float(unit["gather_timer"]) + delta
                    if float(unit["gather_timer"]) >= 1.5:
                        unit["gather_timer"] = 0.0
                        var resource_type: String = str(node["type"])
                        var amount := mini(10, int(node["amount"]))
                        resources[resource_type] = mini(9999, int(resources[resource_type]) + amount)
                        node["amount"] = float(node["amount"]) - amount
                        resource_nodes[node_index] = node
                        if float(node["amount"]) <= 0.0:
                            unit["order"] = "idle"
                            unit["gather_node"] = -1
        elif target_index >= 0:
            var target: Dictionary = units[target_index]
            var distance: float = unit["pos"].distance_to(target["pos"])
            if distance <= float(unit["range"]):
                if float(unit["cooldown"]) <= 0.0:
                    target["hp"] = float(target["hp"]) - maxf(1.0, float(unit["attack"]) - float(target["armor"]))
                    unit["cooldown"] = 1.35 if unit["kind"] == "archer" else 1.0
                    units[target_index] = target
            else:
                unit["pos"] = unit["pos"].move_toward(target["pos"], float(unit["speed"]) * delta)
        elif order in ["move", "attack_move"]:
            unit["pos"] = unit["pos"].move_toward(unit["target"], float(unit["speed"]) * delta)
            if unit["pos"].distance_to(unit["target"]) < 9.0:
                unit["order"] = "idle"

        unit["pos"] = _world_clamp(unit["pos"])
        units[i] = unit

    if separation_timer >= 0.12:
        separation_timer = 0.0
        _apply_separation()
    _remove_dead_units()
    _check_end()
    _refresh_hud()
    queue_redraw()


func _apply_separation() -> void:
    var buckets: Dictionary = {}
    for i in range(units.size()):
        if float(units[i]["hp"]) <= 0.0:
            continue
        var cell := Vector2i(int(floor(float(units[i]["pos"].x) / 48.0)), int(floor(float(units[i]["pos"].y) / 48.0)))
        if not buckets.has(cell):
            buckets[cell] = []
        buckets[cell].append(i)
    for i in range(units.size()):
        if float(units[i]["hp"]) <= 0.0:
            continue
        var cell := Vector2i(int(floor(float(units[i]["pos"].x) / 48.0)), int(floor(float(units[i]["pos"].y) / 48.0)))
        for dx in range(-1, 2):
            for dy in range(-1, 2):
                var nearby_cell := cell + Vector2i(dx, dy)
                if not buckets.has(nearby_cell):
                    continue
                for other_variant in buckets[nearby_cell]:
                    var j := int(other_variant)
                    if j <= i or float(units[j]["hp"]) <= 0.0:
                        continue
                    var difference: Vector2 = units[j]["pos"] - units[i]["pos"]
                    var distance := difference.length()
                    if distance > 0.001 and distance < 25.0:
                        var push := difference / distance * ((25.0 - distance) * 0.5)
                        units[i]["pos"] = _world_clamp(units[i]["pos"] - push)
                        units[j]["pos"] = _world_clamp(units[j]["pos"] + push)


func _remove_dead_units() -> void:
    var remap := {}
    var survivors: Array[Dictionary] = []
    for old_index in range(units.size()):
        if float(units[old_index]["hp"]) > 0.0:
            remap[old_index] = survivors.size()
            survivors.append(units[old_index])

    var new_selection: Array[int] = []
    for old_index in selected:
        if remap.has(old_index):
            new_selection.append(int(remap[old_index]))

    units = survivors
    selected = new_selection
    population = 0
    for unit in units:
        if not unit["enemy"]:
            population += 1


func _nearest_resource_node(position: Vector2, radius: float) -> int:
    var best := -1
    var best_distance := radius
    for i in range(resource_nodes.size()):
        if float(resource_nodes[i]["amount"]) <= 0.0:
            continue
        var distance: float = position.distance_to(resource_nodes[i]["pos"])
        if distance < best_distance:
            best_distance = distance
            best = i
    return best


func _resource_name(resource_type: String) -> String:
    match resource_type:
        "food": return "еду"
        "wood": return "дерево"
        "gold": return "золото"
    return resource_type


func _nearest_enemy(index: int, radius: float) -> int:
    if index < 0 or index >= units.size():
        return -1
    var best := -1
    var best_distance := radius
    var side: bool = units[index]["enemy"]
    for j in range(units.size()):
        if j == index or bool(units[j]["enemy"]) == side or float(units[j]["hp"]) <= 0.0:
            continue
        var distance: float = units[index]["pos"].distance_to(units[j]["pos"])
        if distance < best_distance:
            best_distance = distance
            best = j
    return best


func _ai_tick() -> void:
    var enemy_army := 0
    for unit in units:
        if unit["enemy"] and float(unit["hp"]) > 0.0:
            enemy_army += 1
            if unit["order"] == "idle" and unit["pos"].distance_to(START_POSITION) > 60.0:
                unit["target"] = START_POSITION
                unit["order"] = "attack_move"

    if enemy_army < 8 and enemy_resources["food"] >= 60 and enemy_resources["wood"] >= 20:
        enemy_resources["food"] -= 60
        enemy_resources["wood"] -= 20
        _spawn("spear", Vector2(1770 + randf_range(-50, 50), 760 + randf_range(-70, 70)), true)


func _check_end() -> void:
    var player_alive := false
    var enemy_alive := false
    for unit in units:
        if unit["enemy"]:
            enemy_alive = true
        else:
            player_alive = true

    if not player_alive:
        game_over = true
        _set_status("Поражение! Твои войска разбиты.")
    elif not enemy_alive:
        game_over = true
        _set_status("Победа! Бухарский гарнизон разбит.")


func _screen_to_world(screen_position: Vector2) -> Vector2:
    return (screen_position - get_viewport_rect().size * 0.5) / camera_zoom + camera_pos


func _world_clamp(position: Vector2) -> Vector2:
    return Vector2(
        clampf(position.x, 20.0, WORLD_SIZE.x - 20.0),
        clampf(position.y, 20.0, WORLD_SIZE.y - 20.0)
    )


func _clamp_camera() -> void:
    var half_view := get_viewport_rect().size * 0.5 / camera_zoom
    var min_x := minf(half_view.x, WORLD_SIZE.x - half_view.x)
    var max_x := maxf(half_view.x, WORLD_SIZE.x - half_view.x)
    var min_y := minf(half_view.y, WORLD_SIZE.y - half_view.y)
    var max_y := maxf(half_view.y, WORLD_SIZE.y - half_view.y)
    camera_pos.x = clampf(camera_pos.x, min_x, max_x)
    camera_pos.y = clampf(camera_pos.y, min_y, max_y)


func _draw() -> void:
    draw_set_transform(
        get_viewport_rect().size * 0.5 - camera_pos * camera_zoom,
        0.0,
        Vector2(camera_zoom, camera_zoom)
    )
    draw_rect(Rect2(Vector2.ZERO, WORLD_SIZE), Color("#c5ad78"))
    draw_rect(Rect2(Vector2(180, 300), Vector2(520, 700)), Color("#8b9b55"))
    draw_rect(Rect2(Vector2(950, 200), Vector2(320, 1100)), Color("#7f9eae"))
    draw_rect(Rect2(Vector2(1300, 250), Vector2(650, 900)), Color("#b9a16c"))
    draw_rect(Rect2(Vector2(960, 680), Vector2(300, 90)), Color("#d2c28b"))

    for x in range(0, int(WORLD_SIZE.x), 64):
        draw_line(Vector2(x, 0), Vector2(x, WORLD_SIZE.y), Color(0, 0, 0, 0.07), 1.0)
    for y in range(0, int(WORLD_SIZE.y), 64):
        draw_line(Vector2(0, y), Vector2(WORLD_SIZE.x, y), Color(0, 0, 0, 0.07), 1.0)

    draw_rect(Rect2(Vector2(320, 650), Vector2(210, 220)), Color("#5f7448"), true)
    draw_string(ThemeDB.fallback_font, Vector2(340, 635), "КЫРГЫЗСКИЙ АИЛ", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color.WHITE)
    draw_rect(Rect2(Vector2(1690, 560), Vector2(300, 300)), Color("#66574b"), true)
    draw_rect(Rect2(Vector2(1750, 620), Vector2(180, 180)), Color("#8e6044"), true)
    draw_string(ThemeDB.fallback_font, Vector2(1740, 540), "БУХАРА", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color.WHITE)
    draw_rect(Rect2(Vector2(1785, 675), Vector2(110, 90)), Color("#d6b36a"), true)
    draw_string(ThemeDB.fallback_font, Vector2(1790, 720), "ДВОРЕЦ", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.BLACK)

    for node in resource_nodes:
        var node_color: Color = Color("#d9c34d") if node["type"] == "gold" else (Color("#5c9b4e") if node["type"] == "wood" else Color("#d69b45"))
        draw_circle(node["pos"], 25.0, node_color)
        draw_circle(node["pos"], 14.0, node_color.lightened(0.25))
        draw_string(ThemeDB.fallback_font, node["pos"] + Vector2(-24, -34), _resource_name(str(node["type"])), HORIZONTAL_ALIGNMENT_LEFT, 70, 13, Color("#29251c"))
        draw_rect(Rect2(node["pos"] + Vector2(-22, 30), Vector2(44, 4)), Color("#352d22"))
        draw_rect(Rect2(node["pos"] + Vector2(-22, 30), Vector2(44.0 * clampf(float(node["amount"]) / 900.0, 0.0, 1.0), 4)), Color("#80bd63"))

    for i in range(units.size()):
        var unit: Dictionary = units[i]
        var unit_color := Color("#a83d35") if unit["enemy"] else Color("#276b9a")
        draw_circle(unit["pos"], 13.0, unit_color)
        draw_circle(unit["pos"], 5.0, Color("#ead8b5"))
        if float(unit["hp"]) < float(unit["max_hp"]):
            draw_rect(Rect2(unit["pos"] + Vector2(-14, -22), Vector2(28, 4)), Color("#3a2520"))
            draw_rect(
                Rect2(unit["pos"] + Vector2(-14, -22), Vector2(28.0 * maxf(0.0, float(unit["hp"]) / float(unit["max_hp"])), 4)),
                Color("#64c45e")
            )
        if selected.has(i):
            draw_arc(unit["pos"], 20.0, 0.0, TAU, 24, Color.YELLOW, 2.0)

    if mouse_dragging and mouse_drag_screen_start.distance_to(get_global_mouse_position()) > 14.0:
        var current_world := _screen_to_world(get_global_mouse_position())
        var selection_rect := Rect2(mouse_drag_start, current_world - mouse_drag_start).abs()
        draw_rect(selection_rect, Color(0.9, 0.9, 0.3, 0.12), true)
        draw_rect(selection_rect, Color(1.0, 0.9, 0.25, 0.9), false, 2.0)

    if game_over:
        draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
        draw_rect(Rect2(Vector2(0, 0), get_viewport_rect().size), Color(0, 0, 0, 0.28), true)
