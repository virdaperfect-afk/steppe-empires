extends Node2D

const WORLD := Vector2(4096, 4096)
const UNIT_DATA := "res://data/units.json"

var defs: Dictionary = {}
var units: Array[Dictionary] = []
var selected: Array[int] = []
var resources := {"food": 400, "wood": 300, "gold": 200}
var population := 0
var pop_limit := 40
var camera_pos := Vector2(850, 2000)
var camera_zoom := 0.9
var drag_start := Vector2.ZERO
var drag_end := Vector2.ZERO
var selecting := false
var hud: CanvasLayer
var info_label: Label
var status_label: Label
var game_over := false
var ai_clock := 0.0
var income_clock := 0.0
var ail_hp := 800.0
var palace_hp := 1200.0
var hit_clock: Dictionary = {}

func _ready() -> void:
    randomize()
    var parsed = JSON.parse_string(FileAccess.get_file_as_string(UNIT_DATA))
    if parsed is Dictionary:
        defs = parsed
    _spawn("jigit", Vector2(520, 1950), false)
    _spawn("batyr", Vector2(590, 2010), false)
    for i in range(6):
        _spawn("peasant", Vector2(420 + i * 30, 2100 + (i % 2) * 28), false)
    for i in range(8):
        _spawn("spear", Vector2(3450 + (i % 4) * 34, 1850 + int(i / 4) * 42), true)
    for i in range(4):
        _spawn("archer", Vector2(3500 + i * 32, 2050), true)
    _make_hud()
    _refresh_hud()

func _spawn(kind: String, pos: Vector2, enemy: bool) -> void:
    if not defs.has(kind):
        return
    var d: Dictionary = defs[kind]
    units.append({
        "kind": kind, "pos": pos, "hp": float(d.hp), "max_hp": float(d.hp),
        "attack": float(d.attack), "speed": float(d.speed), "armor": float(d.armor),
        "range": float(d.range), "enemy": enemy, "cooldown": randf_range(0.0, 0.5),
        "order": "idle", "target": pos, "target_id": -1
    })
    if not enemy:
        population += 1

func _make_hud() -> void:
    hud = CanvasLayer.new()
    add_child(hud)
    var panel := PanelContainer.new()
    panel.position = Vector2(8, 8)
    panel.add_theme_stylebox_override("panel", _panel_style())
    hud.add_child(panel)
    var column := VBoxContainer.new()
    panel.add_child(column)
    info_label = Label.new()
    column.add_child(info_label)
    status_label = Label.new()
    status_label.text = "Выдели войска и веди их к дворцу Бухары."
    column.add_child(status_label)

    var bottom := PanelContainer.new()
    bottom.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
    bottom.offset_left = 8
    bottom.offset_right = -8
    bottom.offset_top = -82
    bottom.offset_bottom = -8
    bottom.add_theme_stylebox_override("panel", _panel_style())
    hud.add_child(bottom)
    var row := HBoxContainer.new()
    bottom.add_child(row)
    _add_button(row, "Армия", _select_army)
    _add_button(row, "Идти", func(): _give_order("move"))
    _add_button(row, "Атака", func(): _give_order("attack_move"))
    _add_button(row, "Стоп", func(): _give_order("idle"))
    _add_button(row, "Крестьянин", func(): _hire("peasant"))
    _add_button(row, "Копейщик", func(): _hire("spear"))
    _add_button(row, "Лучник", func(): _hire("archer"))
    _add_button(row, "Джигит", func(): _hire("jigit"))
    _add_button(row, "Батыр", func(): _hire("batyr"))
    _add_button(row, "Заново", func(): get_tree().reload_current_scene())

func _panel_style() -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    style.bg_color = Color(0.05, 0.07, 0.06, 0.94)
    style.border_color = Color("#a18a5a")
    style.set_border_width_all(2)
    style.set_corner_radius_all(7)
    style.content_margin_left = 8
    style.content_margin_right = 8
    style.content_margin_top = 6
    style.content_margin_bottom = 6
    return style

func _add_button(parent: HBoxContainer, caption: String, action: Callable) -> void:
    var button := Button.new()
    button.text = caption
    button.custom_minimum_size = Vector2(88, 52)
    button.pressed.connect(action)
    parent.add_child(button)

func _refresh_hud() -> void:
    if not is_instance_valid(info_label):
        return
    info_label.text = "Еда %d   Дерево %d   Золото %d   Население %d/%d   Аил %d   Дворец %d" % [
        resources.food, resources.wood, resources.gold, population, pop_limit,
        int(ail_hp), int(palace_hp)
    ]

func _hire(kind: String) -> void:
    if game_over or not defs.has(kind):
        return
    var d: Dictionary = defs[kind]
    var cost: Array = d.cost
    if population >= pop_limit or resources.food < cost[0] or resources.wood < cost[1] or resources.gold < cost[2]:
        _say("Не хватает ресурсов или мест населения.")
        return
    resources.food -= cost[0]
    resources.wood -= cost[1]
    resources.gold -= cost[2]
    _spawn(kind, Vector2(500 + randf_range(-35, 35), 1950 + randf_range(-35, 35)), false)
    _refresh_hud()

func _say(message: String) -> void:
    if is_instance_valid(status_label):
        status_label.text = message

func _select_army() -> void:
    selected.clear()
    for i in range(units.size()):
        if not units[i].enemy and units[i].kind != "peasant":
            selected.append(i)
    _refresh_hud()

func _give_order(order: String) -> void:
    for index in selected:
        if index >= 0 and index < units.size():
            units[index].order = order
            units[index].target_id = -1
    _say("Приказ: " + order)

func _screen_to_world(point: Vector2) -> Vector2:
    return (point - get_viewport_rect().size * 0.5) / camera_zoom + camera_pos

func _unhandled_input(event: InputEvent) -> void:
    if game_over:
        return
    if event is InputEventMouseButton:
        if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
            drag_start = _screen_to_world(event.position)
            drag_end = drag_start
            selecting = true
        elif event.button_index == MOUSE_BUTTON_LEFT and not event.pressed and selecting:
            drag_end = _screen_to_world(event.position)
            _select_in_rect(drag_start, drag_end, Input.is_key_pressed(KEY_SHIFT))
            selecting = false
        elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
            var destination := _screen_to_world(event.position)
            for index in selected:
                if index < units.size():
                    units[index].target = destination + Vector2(randf_range(-18, 18), randf_range(-18, 18))
                    units[index].order = "attack_move"
                    units[index].target_id = -1
        elif event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
            camera_zoom = min(1.6, camera_zoom + 0.1)
        elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
            camera_zoom = max(0.6, camera_zoom - 0.1)
    elif event is InputEventScreenTouch:
        if event.pressed:
            drag_start = _screen_to_world(event.position)
            selecting = true
        elif selecting:
            drag_end = _screen_to_world(event.position)
            _select_in_rect(drag_start, drag_end, false)
            selecting = false
    elif event is InputEventScreenDrag:
        camera_pos -= event.relative / camera_zoom
    elif event is InputEventKey and event.pressed:
        if event.keycode == KEY_W:
            camera_pos.y -= 90
        elif event.keycode == KEY_S:
            camera_pos.y += 90
        elif event.keycode == KEY_A:
            camera_pos.x -= 90
        elif event.keycode == KEY_D:
            camera_pos.x += 90
        elif event.keycode == KEY_ESCAPE:
            get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")

func _select_in_rect(a: Vector2, b: Vector2, add: bool) -> void:
    if not add:
        selected.clear()
    var rect := Rect2(a, b - a).abs()
    for i in range(units.size()):
        if not units[i].enemy and rect.has_point(units[i].pos) and not selected.has(i):
            selected.append(i)
    if selected.is_empty():
        var nearest := -1
        var nearest_distance := 54.0
        for i in range(units.size()):
            if units[i].enemy:
                continue
            var distance: float = units[i].pos.distance_to(b)
            if distance < nearest_distance:
                nearest_distance = distance
                nearest = i
        if nearest >= 0:
            selected.append(nearest)
    _refresh_hud()

func _process(delta: float) -> void:
    if game_over:
        return
    income_clock += delta
    ai_clock += delta
    if income_clock >= 5.0:
        income_clock = 0.0
        resources.food += 18
        resources.wood += 10
        resources.gold += 5
    if ai_clock >= 0.4:
        ai_clock = 0.0
        _ai_tick()

    for i in range(units.size()):
        var unit: Dictionary = units[i]
        unit.cooldown = maxf(0.0, unit.cooldown - delta)
        var target_index := int(unit.target_id)
        if target_index < 0 or target_index >= units.size() or units[target_index].hp <= 0.0 or units[target_index].enemy == unit.enemy:
            target_index = _nearest_enemy(i, 160.0 if unit.order == "idle" else 260.0)
            unit.target_id = target_index
        if target_index >= 0:
            var target: Dictionary = units[target_index]
            var distance: float = unit.pos.distance_to(target.pos)
            if unit.kind == "archer" and distance < 40.0:
                unit.pos += (unit.pos - target.pos).normalized() * unit.speed * delta
            elif distance <= unit.range:
                if unit.cooldown <= 0.0:
                    target.hp -= maxf(1.0, unit.attack - target.armor)
                    units[target_index] = target
                    unit.cooldown = 1.4 if unit.kind == "archer" else 1.0
            else:
                unit.pos = unit.pos.move_toward(target.pos, unit.speed * delta)
        elif unit.order in ["move", "attack_move"]:
            unit.pos = unit.pos.move_toward(unit.target, unit.speed * delta)
            if unit.pos.distance_to(unit.target) < 10.0:
                unit.order = "idle"
        units[i] = unit

    _remove_dead_units()
    _check_end()
    _refresh_hud()
    queue_redraw()

func _nearest_enemy(index: int, radius: float) -> int:
    var best := -1
    var best_distance := radius
    var side: bool = units[index].enemy
    for j in range(units.size()):
        if j == index or units[j].enemy == side or units[j].hp <= 0.0:
            continue
        var distance: float = units[index].pos.distance_to(units[j].pos)
        if distance < best_distance:
            best_distance = distance
            best = j
    return best

func _ai_tick() -> void:
    var enemy_count := 0
    for i in range(units.size()):
        if units[i].enemy and units[i].hp > 0.0:
            enemy_count += 1
            if units[i].order == "idle":
                units[i].target = Vector2(520, 1950)
                units[i].order = "attack_move"
    if enemy_count < 12 and resources.food >= 60 and resources.wood >= 20:
        resources.food -= 60
        resources.wood -= 20
        _spawn("spear", Vector2(3480 + randf_range(-50, 50), 1900 + randf_range(-70, 70)), true)

func _remove_dead_units() -> void:
    var kept: Array[Dictionary] = []
    var remapped_selection: Array[int] = []
    for old_index in range(units.size()):
        var unit: Dictionary = units[old_index]
        if unit.hp > 0.0:
            if selected.has(old_index):
                remapped_selection.append(kept.size())
            kept.append(unit)
    units = kept
    selected = remapped_selection
    population = 0
    for unit in units:
        if not unit.enemy:
            population += 1

func _check_end() -> void:
    if ail_hp <= 0.0:
        game_over = true
        _say("ПОРАЖЕНИЕ — твой аил разрушен. Нажми «Заново».")
    elif palace_hp <= 0.0:
        var defenders := 0
        for unit in units:
            if unit.enemy and unit.pos.distance_to(Vector2(3540, 1900)) < 500.0:
                defenders += 1
        if defenders == 0:
            game_over = true
            _say("ПОБЕДА — дворец Бухары пал. Нажми «Заново».")

func _draw() -> void:
    draw_set_transform(get_viewport_rect().size * 0.5 - camera_pos * camera_zoom, 0.0, Vector2(camera_zoom, camera_zoom))
    draw_rect(Rect2(Vector2.ZERO, WORLD), Color("#c9b17a"))
    draw_rect(Rect2(Vector2(180, 1650), Vector2(900, 900)), Color("#91a45d"), true)
    draw_rect(Rect2(Vector2(800, 1200), Vector2(500, 1700)), Color("#7898a2"), true)
    draw_rect(Rect2(Vector2(1350, 700), Vector2(950, 2500)), Color("#d8c28c"), true)
    draw_rect(Rect2(Vector2(2500, 1200), Vector2(700, 1400)), Color("#9b875f"), true)
    for x in range(0, 4096, 64):
        draw_line(Vector2(x, 0), Vector2(x, 4096), Color(0, 0, 0, 0.055), 1.0)
    for y in range(0, 4096, 64):
        draw_line(Vector2(0, y), Vector2(4096, y), Color(0, 0, 0, 0.055), 1.0)
    draw_rect(Rect2(Vector2(320, 1800), Vector2(300, 260)), Color("#64794a"), true)
    draw_string(ThemeDB.fallback_font, Vector2(330, 1780), "КЫРГЫЗСКИЙ АИЛ", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color.WHITE)
    draw_rect(Rect2(Vector2(3370, 1700), Vector2(360, 420)), Color("#66574b"), true)
    draw_rect(Rect2(Vector2(3450, 1800), Vector2(190, 180)), Color("#8e6044"), true)
    draw_string(ThemeDB.fallback_font, Vector2(3460, 1670), "БУХАРА", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color.WHITE)
    draw_rect(Rect2(Vector2(3500, 1840), Vector2(100, 90)), Color("#d6b36a"), true)
    draw_string(ThemeDB.fallback_font, Vector2(3505, 1895), "ДВОРЕЦ", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.BLACK)

    for i in range(units.size()):
        var unit: Dictionary = units[i]
        var tint := Color("#a83d35") if unit.enemy else Color("#276b9a")
        draw_circle(unit.pos, 13, tint)
        draw_circle(unit.pos, 5, Color("#ead8b5"))
        if unit.hp < unit.max_hp:
            draw_rect(Rect2(unit.pos + Vector2(-14, -22), Vector2(28, 4)), Color("#3a2520"))
            draw_rect(Rect2(unit.pos + Vector2(-14, -22), Vector2(28 * maxf(0.0, unit.hp / unit.max_hp), 4)), Color("#64c45e"))
        if selected.has(i):
            draw_arc(unit.pos, 20, 0, TAU, 24, Color.YELLOW, 2)

    if selecting:
        var selection_rect := Rect2(drag_start, drag_end - drag_start).abs()
        draw_rect(selection_rect, Color(1, 1, 0, 0.12), true)
        draw_rect(selection_rect, Color.YELLOW, false, 2)
