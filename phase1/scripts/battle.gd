extends Node2D
# Степные Империи — Фаза 1. Играбельное ядро RTS.
# Координаты мира 4096x4096; логика вынесена из _draw, ИИ обновляется дискретно.

const WORLD_SIZE := Vector2(4096, 4096)
const TILE := 64
const GRID_SIZE := 64
const START_RES := {"food": 400, "wood": 300, "gold": 200}
const PLAYER_BASE := Vector2(3328, 2048)
const ENEMY_CITY := Vector2(640, 2048)
const SAVELESS_RESTART := true
const ENEMY_REINFORCEMENT_INTERVAL := 18.0
const ENEMY_REINFORCEMENTS_MAX := 8

var unit_defs: Dictionary = {}
var building_defs: Dictionary = {}
var steel_arrowheads := false
var units: Array[Dictionary] = []
var buildings: Array[Dictionary] = []
var resources_nodes: Array[Dictionary] = []
var projectiles: Array[Dictionary] = []
var selected: Array[int] = []
var control_groups: Dictionary = {}
var player_resources: Dictionary = START_RES.duplicate()
var population := 0
var population_limit := 40
var camera_pos := PLAYER_BASE
var camera_zoom := 0.85
var build_mode := ""
var formation := "line"
var game_state := "playing"
var game_clock := 0.0
var ai_clock := 0.0
var economy_clock := 0.0
var touch_points: Dictionary = {}
var pinch_start_distance := 0.0
var pinch_start_zoom := 0.85
var pinch_start_midpoint := Vector2.ZERO
var pinch_world_anchor := Vector2.ZERO
var touch_start_screen := Vector2.ZERO
var touch_drag_moved := false
var touch_selection_mode := false
var pending_order := ""
var drag_selecting := false
var drag_start := Vector2.ZERO
var drag_end := Vector2.ZERO
var last_click_time := 0.0
var last_click_world := Vector2.ZERO
var hud: CanvasLayer
var top_label: Label
var message_label: Label
var selection_label: Label
var event_label: Label
var minimap: Control
var astar := AStarGrid2D.new()
var event_log: Array[String] = []
var player_ail_id := -1
var enemy_palace_id := -1
var next_unit_id := 1
var next_building_id := 1
var recent_deaths: Array[Dictionary] = []
var enemy_reinforcement_clock := 0.0
var enemy_reinforcements_remaining := ENEMY_REINFORCEMENTS_MAX

func _ready() -> void:
    randomize()
    _load_data()
    _build_world()
    _build_hud()
    _spawn_starting_armies()
    _refresh_ui()
    queue_redraw()

func _load_data() -> void:
    var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://data/units.json"))
    if parsed is Dictionary:
        unit_defs = parsed
    var building_data = JSON.parse_string(FileAccess.get_file_as_string("res://data/buildings.json"))
    if building_data is Dictionary:
        building_defs = building_data
    astar.region = Rect2i(0, 0, GRID_SIZE, GRID_SIZE)
    astar.cell_size = Vector2(TILE, TILE)
    astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_AT_LEAST_ONE_WALKABLE
    astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
    astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
    astar.update()
    _mark_blocked_terrain()

func _build_world() -> void:
    resources_nodes = [
        {"kind":"food","pos":Vector2(3000,1800),"amount":5000,"label":"Оазисные поля"},
        {"kind":"food","pos":Vector2(3100,2250),"amount":5000,"label":"Пастбище"},
        {"kind":"wood","pos":Vector2(3500,1850),"amount":4000,"label":"Роща"},
        {"kind":"gold","pos":Vector2(3540,2250),"amount":3000,"label":"Рудник"}
    ]
    _add_building("ail", PLAYER_BASE, false, 800, 1.0)
    _add_building("palace", ENEMY_CITY + Vector2(-110, 0), true, 1200, 1.0)
    _add_building("barracks", ENEMY_CITY + Vector2(-20, -190), true, 650, 1.0)
    # Городская стена с воротами на юге. Ворота оставлены проходимыми.
    for i in range(7):
        _add_building("wall", ENEMY_CITY + Vector2(-250 + i * 64, -270), true, 400, 1.0)
        _add_building("wall", ENEMY_CITY + Vector2(-250 + i * 64, 270), true, 400, 1.0)
    for i in range(5):
        _add_building("wall", ENEMY_CITY + Vector2(-250, -206 + i * 100), true, 400, 1.0)
        if i != 2: # восточные ворота оставлены открытыми
            _add_building("wall", ENEMY_CITY + Vector2(134, -206 + i * 100), true, 400, 1.0)

func _mark_blocked_terrain() -> void:
    # Вертикальная река. Единственный переход — брод в центральной части.
    for y in range(GRID_SIZE):
        for x in range(31, 33):
            if y < 28 or y > 35:
                astar.set_point_solid(Vector2i(x, y), true)
    # Горные гряды и скальные участки по краям карты.
    for x in range(0, 9):
        for y in range(0, 64):
            if (x + y) % 4 != 0:
                astar.set_point_solid(Vector2i(x, y), true)
    for x in range(56, 64):
        for y in range(0, 64):
            if (x * 3 + y) % 5 != 0:
                astar.set_point_solid(Vector2i(x, y), true)
    # Проходы к броду и стартовым поселениям.
    for x in range(29, 35):
        for y in range(28, 36):
            astar.set_point_solid(Vector2i(x, y), false)

func _build_hud() -> void:
    hud = CanvasLayer.new()
    add_child(hud)
    var top := PanelContainer.new()
    top.set_anchors_preset(Control.PRESET_TOP_WIDE)
    top.offset_left = 8
    top.offset_right = -8
    top.offset_top = 8
    top.offset_bottom = 72
    top.add_theme_stylebox_override("panel", _panel_style())
    hud.add_child(top)
    var top_box := HBoxContainer.new()
    top.add_child(top_box)
    top_label = Label.new()
    top_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    top_box.add_child(top_label)
    var center := CenterContainer.new()
    center.set_anchors_preset(Control.PRESET_CENTER)
    center.offset_left = -220
    center.offset_right = 220
    center.offset_top = -20
    center.offset_bottom = 20
    hud.add_child(center)
    message_label = Label.new()
    message_label.add_theme_color_override("font_color", Color("#fff1c8"))
    center.add_child(message_label)

    var bottom := PanelContainer.new()
    bottom.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
    bottom.offset_left = 8
    bottom.offset_right = -8
    bottom.offset_top = -112
    bottom.offset_bottom = -12
    bottom.add_theme_stylebox_override("panel", _panel_style())
    hud.add_child(bottom)
    var scroll := ScrollContainer.new()
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
    scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    bottom.add_child(scroll)
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 6)
    scroll.add_child(row)
    _button(row, "Армия", _select_army)
    _button(row, "Идти", func(): _issue_order("move"))
    _button(row, "Атака", func(): _issue_order("attack_move"))
    _button(row, "Стоп", func(): _issue_order("stop"))
    _button(row, "Строй", _cycle_formation)
    _button(row, "Рамка: выкл", _toggle_touch_selection)
    _button(row, "Дом", func(): _set_build_mode("house"))
    _button(row, "Казарма", func(): _set_build_mode("barracks"))
    _button(row, "Конюшня", func(): _set_build_mode("stable"))
    _button(row, "Кузница", func(): _set_build_mode("forge"))
    _button(row, "Крестьянин", func(): _recruit("peasant"))
    _button(row, "Копейщик", func(): _recruit("spearman"))
    _button(row, "Лучник", func(): _recruit("archer"))
    _button(row, "Джигит", func(): _recruit("jigit"))
    _button(row, "Батыр", func(): _recruit("batyr"))
    _button(row, "Наконеч.", _research_steel_arrows)
    _button(row, "Заново", func(): get_tree().reload_current_scene())

    var info := PanelContainer.new()
    info.position = Vector2(8, 68)
    info.add_theme_stylebox_override("panel", _panel_style())
    hud.add_child(info)
    minimap = Control.new()
    # Anchor the minimap to the upper-right corner so it remains visible
    # on narrow phone screens and wide desktop viewports.
    var viewport_size := get_viewport_rect().size
    var minimap_width := clampf(viewport_size.x * 0.34, 132.0, 260.0)
    var minimap_height := minimap_width * 0.615
    minimap.set_anchors_preset(Control.PRESET_TOP_RIGHT)
    minimap.offset_left = -minimap_width - 8.0
    minimap.offset_right = -8.0
    minimap.offset_top = 82.0
    minimap.offset_bottom = 82.0 + minimap_height
    minimap.custom_minimum_size = Vector2(minimap_width, minimap_height)
    minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
    minimap.draw.connect(_draw_minimap)
    hud.add_child(minimap)
    var info_col := VBoxContainer.new()
    info.add_child(info_col)
    selection_label = Label.new()
    info_col.add_child(selection_label)
    event_label = Label.new()
    event_label.add_theme_font_size_override("font_size", 12)
    info_col.add_child(event_label)
    var help := Label.new()
    help.text = "ЛКМ — выбор/рамка • Shift — добавить • ПКМ — приказ • WASD — камера • 1–9 — группы"
    help.add_theme_font_size_override("font_size", 12)
    info_col.add_child(help)

func _panel_style() -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    style.bg_color = Color(0.055, 0.075, 0.065, 0.94)
    style.border_color = Color("#b69a62")
    style.set_border_width_all(2)
    style.set_corner_radius_all(7)
    style.content_margin_left = 8
    style.content_margin_right = 8
    style.content_margin_top = 5
    style.content_margin_bottom = 5
    return style

func _toggle_touch_selection() -> void:
    touch_selection_mode = not touch_selection_mode
    _say("Рамочное выделение касанием: " + ("включено" if touch_selection_mode else "выключено"))

func _button(parent: HBoxContainer, caption: String, action: Callable) -> void:
    var b := Button.new()
    b.text = caption
    b.custom_minimum_size = Vector2(112, 76)
    b.pressed.connect(action)
    parent.add_child(b)

func _spawn_starting_armies() -> void:
    _spawn_unit("jigit", PLAYER_BASE + Vector2(-90, -100), false)
    _spawn_unit("batyr", PLAYER_BASE + Vector2(-150, -30), false)
    for i in range(6):
        _spawn_unit("peasant", PLAYER_BASE + Vector2(90 + (i % 3) * 32, -60 + int(i / 3) * 42), false)
    for i in range(8):
        _spawn_unit("spearman", ENEMY_CITY + Vector2(65 + (i % 4) * 30, -120 + int(i / 4) * 48), true)
    for i in range(4):
        _spawn_unit("archer", ENEMY_CITY + Vector2(70 + i * 26, 130), true)
    _log("Хан! Собери ресурсы, укрепи аил и возьми дворец Бухары.")

func _spawn_unit(kind: String, position: Vector2, enemy: bool) -> void:
    if not unit_defs.has(kind):
        return
    var d: Dictionary = unit_defs[kind]
    units.append({
        "id":next_unit_id, "kind":kind, "pos":position, "hp":float(d.hp), "max_hp":float(d.hp),
        "attack":float(d.attack), "speed":float(d.speed), "armor":float(d.armor),
        "range":float(d.range), "enemy":enemy, "cooldown":randf_range(0.0,0.5),
        "order":"idle", "target":position, "path":PackedVector2Array(), "path_index":0,
        "morale":100.0, "retreat":0.0, "carry":0.0, "carry_kind":"", "gather_kind":"", "gather_target":Vector2.ZERO,
        "group_slot":Vector2.ZERO
    })
    next_unit_id += 1
    if not enemy:
        population += 1

func _add_building(kind: String, position: Vector2, enemy: bool, hp: float, progress: float) -> int:
    var id := next_building_id
    next_building_id += 1
    buildings.append({"id":id,"kind":kind,"pos":position,"enemy":enemy,"hp":hp,"max_hp":hp,"progress":progress,"complete":progress >= 1.0,"queue":[],"queue_time":0.0,"builder_id":-1})
    if kind == "ail" and not enemy:
        player_ail_id = id
    if kind == "palace" and enemy:
        enemy_palace_id = id
    if kind == "wall" and progress >= 1.0:
        var cell := Vector2i(roundi(position.x / TILE), roundi(position.y / TILE))
        if astar.is_in_boundsv(cell):
            astar.set_point_solid(cell, true)
    return id

func _process(delta: float) -> void:
    if game_state != "playing":
        queue_redraw()
        return
    game_clock += delta
    _edge_scroll(delta)
    _clamp_camera()
    ai_clock += delta
    economy_clock += delta
    if ai_clock >= 0.4:
        ai_clock = 0.0
        _ai_tick()
    if economy_clock >= 1.0:
        economy_clock = 0.0
        _economy_tick()
    _update_buildings(delta)
    _update_units(delta)
    _update_projectiles(delta)
    _remove_destroyed_buildings()
    _check_victory()
    _refresh_ui()
    queue_redraw()

func _economy_tick() -> void:
    for u in units:
        if u.enemy or u.kind != "peasant" or u.order not in ["gather", "to_resource", "return_resource"]:
            continue
        if u.order == "return_resource":
            if u.pos.distance_to(_get_building_pos(player_ail_id)) <= 55:
                var resource_key := str(u.get("carry_kind", ""))
                if resource_key.is_empty():
                    resource_key = str(u.gather_kind)
                player_resources[resource_key] = int(player_resources[resource_key]) + int(u.carry)
                u.carry = 0
                u.carry_kind = ""
                u.order = "gather"
            continue
        var node_index := _nearest_resource_node(u.gather_kind, u.pos)
        if node_index < 0:
            if float(u.carry) > 0.0:
                u.order = "return_resource"
                _set_unit_path(u, _get_building_pos(player_ail_id))
            else:
                u.order = "idle"
            continue
        var node: Dictionary = resources_nodes[node_index]
        if node.amount <= 0:
            if u.carry > 0:
                u.order = "return_resource"
                _set_unit_path(u,_get_building_pos(player_ail_id))
            else:
                u.order = "idle"
            continue
        if u.pos.distance_to(node.pos) > 42:
            if u.order != "to_resource":
                _set_unit_path(u, node.pos)
            u.order = "to_resource"
        else:
            u.order = "gather"
            var harvested := minf(5.0, float(node.amount))
            node.amount -= harvested
            if float(u.carry) <= 0.0:
                u.carry_kind = str(u.gather_kind)
            u.carry += harvested
            if u.carry >= 20 or node.amount <= 0:
                u.order = "return_resource"
                u.gather_target = node.pos
                _set_unit_path(u, _get_building_pos(player_ail_id))
    _refresh_ui()

func _nearest_resource_node(kind: String, from: Vector2) -> int:
    var best := -1
    var distance := INF
    for i in range(resources_nodes.size()):
        var n: Dictionary = resources_nodes[i]
        if n.kind != kind or n.amount <= 0:
            continue
        var d: float = from.distance_to(n.pos)
        if d < distance:
            distance = d
            best = i
    return best

func _update_buildings(delta: float) -> void:
    for b in buildings:
        if not b.complete:
            var builder_index := _unit_index_by_id(int(b.builder_id))
            if builder_index >= 0 and str(units[builder_index].order) != "build" and units[builder_index].pos.distance_to(b.pos) > 100.0:
                builder_index = -1
            if builder_index < 0:
                var replacement_index := -1
                var replacement_distance := 160.0
                for candidate_index in range(units.size()):
                    var candidate: Dictionary = units[candidate_index]
                    if candidate.enemy or bool(candidate.get("neutral", false)) or candidate.kind != "peasant" or candidate.order != "idle":
                        continue
                    var candidate_distance: float = candidate.pos.distance_to(b.pos)
                    if candidate_distance < replacement_distance:
                        replacement_distance = candidate_distance
                        replacement_index = candidate_index
                if replacement_index >= 0:
                    var replacement_target := _find_build_approach(units[replacement_index].pos, b.pos)
                    if replacement_target.x >= -100000.0:
                        builder_index = replacement_index
                        b.builder_id = int(units[builder_index].id)
                        units[builder_index].order = "build"
                        units[builder_index].target = replacement_target
                        _set_unit_path(units[builder_index], units[builder_index].target)
            if builder_index >= 0 and units[builder_index].pos.distance_to(b.pos) <= 100:
                b.progress = minf(1.0, b.progress + delta / 30.0)
            if b.progress >= 1.0:
                b.complete = true
                b.hp = b.max_hp
                if b.kind == "house":
                    population_limit += 10
                if builder_index >= 0:
                    units[builder_index].order = "idle"
                    units[builder_index].path = PackedVector2Array()
                var cell := Vector2i(roundi(b.pos.x / TILE),roundi(b.pos.y / TILE))
                if astar.is_in_boundsv(cell):
                    astar.set_point_solid(cell,true)
                _log("Завершено строительство: " + _building_name(b.kind))
        if not b.enemy and b.queue.size() > 0 and b.complete:
            b.queue_time -= delta
            if b.queue_time <= 0:
                var kind: String = b.queue.pop_front()
                _spawn_unit(kind, b.pos + Vector2(randf_range(-35,35),randf_range(-35,35)), false)
                _log("Подготовлен отряд: " + str(unit_defs[kind].name))
                if b.queue.size() > 0:
                    b.queue_time = float(unit_defs[b.queue[0]].build_time)

func _update_units(delta: float) -> void:
    for i in range(units.size()):
        var u: Dictionary = units[i]
        if float(u.hp) <= 0.0:
            continue
        u.cooldown = maxf(0.0, u.cooldown - delta)
        u.retreat = maxf(0.0, u.retreat - delta)
        if u.retreat > 0:
            var nearest := _nearest_enemy_unit(u.pos, 500.0, u.enemy)
            if nearest >= 0:
                u.pos = u.pos.move_toward(u.pos + (u.pos - units[nearest].pos).normalized() * 260.0, u.speed * delta)
            units[i] = u
            continue
        if u.order in ["move","attack_move","to_resource","return_resource","build"]:
            _follow_path(u, delta)
        if u.kind in ["jigit","batyr"] and _terrain_at(u.pos) == "steppe":
            u.speed = float(unit_defs[u.kind].speed) * 1.15
        else:
            u.speed = float(unit_defs[u.kind].speed)
        if u.morale < 100.0:
            var nearby_enemy := _nearest_enemy_unit(u.pos, 190.0, u.enemy)
            if nearby_enemy < 0:
                u.morale = minf(100.0, u.morale + 10.0 * delta)
        if u.morale < 25.0 and u.retreat <= 0.0:
            u.retreat = 6.0
            _say("Отряд теряет мораль и отступает!")
        var target_index := _best_enemy_target(u, 160.0 if u.order == "idle" else 220.0)
        if target_index >= 0 and u.order not in ["move","to_resource","return_resource","build"]:
            var target: Dictionary = units[target_index]
            var distance: float = u.pos.distance_to(target.pos)
            if u.kind == "archer" and distance < 40:
                u.pos += (u.pos - target.pos).normalized() * u.speed * delta
            elif (distance <= float(u.range) if u.kind == "archer" else distance <= 36.0):
                if u.cooldown <= 0:
                    var raw_damage: float = u.attack
                    if u.kind == "archer" and steel_arrowheads:
                        raw_damage *= 1.15
                    if u.kind == "batyr" and _has_flank(i,target_index):
                        raw_damage *= 1.3
                    var defense_bonus := 2.0 if _terrain_at(target.pos) == "mountain" and target.kind in ["jigit","batyr"] else 0.0
                    var damage := maxf(1.0, raw_damage - target.armor - defense_bonus)
                    if u.kind == "archer":
                        _fire_arrow(u.pos, target.pos, target_index, damage)
                        u.cooldown = 1.4
                    else:
                        target.hp -= damage
                        units[target_index] = target
                        u.cooldown = 1.0
            elif u.order == "attack_move":
                if u.path.is_empty():
                    _set_unit_path(u,target.pos)
            elif u.order == "idle":
                u.pos = u.pos.move_toward(target.pos, u.speed * delta)
        elif u.order == "attack_move":
            var building_index := _nearest_enemy_building(u.pos, 60.0, u.enemy)
            if building_index >= 0 and u.cooldown <= 0:
                buildings[building_index].hp -= maxf(1.0, u.attack - 1.0)
                u.cooldown = 1.0
        units[i] = u
    _remove_dead_units()
    while recent_deaths.size() > 0 and game_clock - float(recent_deaths[0].time) > 8.0:
        recent_deaths.pop_front()

func _update_projectiles(delta: float) -> void:
    for i in range(projectiles.size() - 1, -1, -1):
        var p: Dictionary = projectiles[i]
        p.life -= delta
        if p.life <= 0:
            var idx := _unit_index_by_id(int(p.target_id))
            if idx >= 0:
                units[idx].hp -= float(p.damage)
            projectiles.remove_at(i)
        else:
            projectiles[i] = p

func _fire_arrow(from: Vector2, to: Vector2, target_index: int, damage: float) -> void:
    projectiles.append({"from":from,"to":to,"target_id":units[target_index].id,"damage":damage,"life":from.distance_to(to)/280.0})

func _remove_dead_units() -> void:
    var kept: Array[Dictionary] = []
    var new_selected: Array[int] = []
    for old_i in range(units.size()):
        if units[old_i].hp > 0:
            if selected.has(old_i):
                new_selected.append(kept.size())
            kept.append(units[old_i])
        else:
            var dead: Dictionary = units[old_i]
            recent_deaths.append({"pos":dead.pos,"enemy":dead.enemy,"time":game_clock})
            if not bool(dead.get("neutral", false)):
                for ally in units:
                    if ally.enemy == dead.enemy and ally.hp > 0 and ally.pos.distance_to(dead.pos) <= 120:
                        ally.morale = maxf(0.0,ally.morale-8.0)
            if not dead.enemy and not bool(dead.get("neutral", false)):
                _log("Потерян отряд: " + str(unit_defs[dead.kind].name))
    units = kept
    selected = new_selected
    population = 0
    for u in units:
        if not u.enemy and not bool(u.get("neutral", false)):
            population += 1

func _has_flank(attacker_index: int, target_index: int) -> bool:
    var target: Dictionary = units[target_index]
    var attacker: Dictionary = units[attacker_index]
    var attack_vector: Vector2 = (attacker.pos - target.pos).normalized()
    for ally in units:
        if ally.enemy != attacker.enemy or bool(ally.get("neutral", false)) or ally.id == attacker.id or ally.hp <= 0:
            continue
        if ally.pos.distance_to(target.pos) <= 58 and attack_vector.dot((ally.pos-target.pos).normalized()) < -0.25:
            return true
    return false

func _terrain_at(point: Vector2) -> String:
    if point.x < 576 or point.x > 3584:
        return "mountain"
    if point.x > 2750 and point.x < 3650 and point.y > 1300 and point.y < 2800:
        return "oasis"
    if point.x > 1984 and point.x < 2112:
        return "river"
    return "steppe"

func _best_enemy_target(attacker: Dictionary, radius: float) -> int:
    # Weighted target selection inspired by mature RTS combat AI:
    # distance is the baseline; exposed, dangerous and already-wounded targets
    # receive higher priority. This avoids brittle nearest-only target choice.
    var best_index := -1
    var best_score := INF
    for i in range(units.size()):
        var candidate: Dictionary = units[i]
        if bool(candidate.enemy) == bool(attacker.enemy):
            continue
        if bool(candidate.get("neutral", false)) or float(candidate.hp) <= 0.0:
            continue
        var distance: float = attacker.pos.distance_to(candidate.pos)
        if distance > radius:
            continue
        var health_ratio: float = clampf(float(candidate.hp) / maxf(1.0, float(candidate.get("max_hp", candidate.hp))), 0.0, 1.0)
        var threat_bonus := 0.0
        if str(candidate.kind) in ["archer", "jigit", "batyr", "light_cannon", "heavy_cannon"]:
            threat_bonus = 34.0
        elif str(candidate.kind) in ["spearman", "ram"]:
            threat_bonus = 18.0
        var wounded_bonus: float = (1.0 - health_ratio) * 28.0
        var score: float = distance - threat_bonus - wounded_bonus
        # Keep a small role preference: cavalry seeks ranged threats, infantry
        # screens siege engines and nearby melee units.
        if str(attacker.kind) in ["jigit", "batyr"] and str(candidate.kind) == "archer":
            score -= 18.0
        elif str(attacker.kind) == "spearman" and str(candidate.kind) in ["ram", "light_cannon", "heavy_cannon"]:
            score -= 22.0
        if score < best_score:
            best_score = score
            best_index = i
    return best_index

func _nearest_enemy_unit(from: Vector2, radius: float, own_side_is_enemy: bool) -> int:
    var best := -1
    var best_distance := radius
    for i in range(units.size()):
        if units[i].enemy == own_side_is_enemy or bool(units[i].get("neutral", false)) or float(units[i].hp) <= 0.0:
            continue
        var d: float = from.distance_to(units[i].pos)
        if d < best_distance:
            best_distance = d
            best = i
    return best

func _nearest_enemy_building(from: Vector2, radius: float, own_side_is_enemy: bool) -> int:
    var best := -1
    var best_distance := radius
    for i in range(buildings.size()):
        if buildings[i].enemy == own_side_is_enemy or buildings[i].hp <= 0 or buildings[i].kind == "wall":
            continue
        var d: float = from.distance_to(buildings[i].pos)
        if d < best_distance:
            best_distance = d
            best = i
    return best

func _ai_tick() -> void:
    var enemy_spears := 0
    var enemy_archers := 0
    for u in units:
        if u.enemy:
            if u.kind == "spearman": enemy_spears += 1
            if u.kind == "archer": enemy_archers += 1
    var phase2_manager := get_node_or_null("Phase2Manager")
    var city_captured := phase2_manager != null and bool(phase2_manager.get("city_captured"))
    var reinforcement_needed := enemy_spears < 8 or (enemy_archers < 4 and game_clock > 45.0)
    if not city_captured and enemy_reinforcements_remaining > 0 and reinforcement_needed:
        enemy_reinforcement_clock += 0.4
        if enemy_reinforcement_clock >= ENEMY_REINFORCEMENT_INTERVAL:
            if enemy_spears < 8:
                _spawn_unit("spearman", ENEMY_CITY + Vector2(randf_range(60,110),randf_range(-150,150)), true)
                enemy_reinforcements_remaining -= 1
                enemy_reinforcement_clock = 0.0
            elif enemy_archers < 4 and game_clock > 45.0:
                _spawn_unit("archer", ENEMY_CITY + Vector2(90,randf_range(-100,100)), true)
                enemy_reinforcements_remaining -= 1
                enemy_reinforcement_clock = 0.0
    elif not reinforcement_needed:
        enemy_reinforcement_clock = 0.0

    # Enemy forces defend Bukhara until the player actually threatens the city.
    # The previous default target sent the entire garrison across the map to
    # destroy the player's aul, causing an unattended early defeat.
    var player_threats: Array[int] = []
    for i in range(units.size()):
        var unit: Dictionary = units[i]
        if not unit.enemy and not bool(unit.get("neutral", false)) and unit.kind != "peasant" and unit.pos.distance_to(ENEMY_CITY) < 500.0:
            player_threats.append(i)

    for i in range(units.size()):
        if not units[i].enemy:
            continue
        if player_threats.is_empty():
            # Keep the garrison in its defensive area; nearby enemies are still
            # engaged by the normal combat scan in _update_units().
            if str(units[i].order) == "attack_move" and units[i].target.distance_to(PLAYER_BASE) < 900.0:
                units[i].order = "idle"
                units[i].path = PackedVector2Array()
                units[i].target = units[i].pos
            continue

        var nearest_player := player_threats[0]
        var nearest_distance := INF
        for player_index in player_threats:
            var distance: float = units[i].pos.distance_to(units[player_index].pos)
            if distance < nearest_distance:
                nearest_distance = distance
                nearest_player = player_index
        var desired_target: Vector2 = units[nearest_player].pos
        if str(units[i].order) != "attack_move" or units[i].target.distance_to(desired_target) > 80.0:
            units[i].order = "attack_move"
            units[i].target = desired_target
            _set_unit_path(units[i], desired_target)

func _set_unit_path(u: Dictionary, destination: Vector2) -> void:
    var from_cell := Vector2i(clampi(roundi(u.pos.x / TILE),0,GRID_SIZE-1),clampi(roundi(u.pos.y / TILE),0,GRID_SIZE-1))
    var to_cell := Vector2i(clampi(roundi(destination.x / TILE),0,GRID_SIZE-1),clampi(roundi(destination.y / TILE),0,GRID_SIZE-1))
    var points := astar.get_point_path(from_cell, to_cell)
    if points.size() > 0:
        u.path = points
        u.path_index = 0
    elif from_cell == to_cell:
        u.path = PackedVector2Array([destination])
        u.path_index = 0
    else:
        # Never route units directly through blocked terrain when A* finds no route.
        u.path = PackedVector2Array()
        u.path_index = 0
        u.target = u.pos
        if str(u.get("order", "")) in ["move", "attack_move", "build", "to_resource", "return_resource"]:
            u.order = "idle"

func _follow_path(u: Dictionary, delta: float) -> void:
    if u.path.is_empty():
        _set_unit_path(u, u.target)
    if u.path.is_empty():
        return
    var point: Vector2 = u.path[min(int(u.path_index), u.path.size()-1)]
    u.pos = u.pos.move_toward(point, u.speed * delta)
    if u.pos.distance_to(point) < 12:
        u.path_index += 1
        if u.path_index >= u.path.size():
            u.path = PackedVector2Array()
            if u.order == "move":
                u.order = "idle"

func _issue_order(order: String) -> void:
    if order == "stop":
        for idx in selected:
            if idx < units.size() and not units[idx].enemy and not bool(units[idx].get("neutral", false)):
                units[idx].order = "idle"
                units[idx].path = PackedVector2Array()
                units[idx].target = units[idx].pos
        pending_order = ""
        _say("Отряд остановлен.")
    else:
        pending_order = order
        _say("Приказ выбран: коснись карты, чтобы указать цель.")

func _select_army() -> void:
    selected.clear()
    for i in range(units.size()):
        if not units[i].enemy and not bool(units[i].get("neutral", false)) and units[i].kind != "peasant":
            selected.append(i)
    _refresh_ui()

func _cycle_formation() -> void:
    formation = "wedge" if formation == "line" else ("square" if formation == "wedge" else "line")
    _say("Строй: " + formation)

func _set_build_mode(kind: String) -> void:
    build_mode = kind
    _say("Выбери место для здания: " + _building_name(kind))

func _find_build_approach(from_position: Vector2, building_position: Vector2) -> Vector2:
    var from_cell := Vector2i(clampi(roundi(from_position.x / TILE), 0, GRID_SIZE - 1), clampi(roundi(from_position.y / TILE), 0, GRID_SIZE - 1))
    var direction := (from_position - building_position).normalized()
    if direction.length() < 0.1:
        direction = Vector2.RIGHT
    var directions: Array[Vector2] = [direction, direction.rotated(PI / 2.0), direction.rotated(-PI / 2.0), -direction]
    for candidate_direction in directions:
        var candidate := building_position + candidate_direction * 80.0
        var candidate_cell := Vector2i(clampi(roundi(candidate.x / TILE), 0, GRID_SIZE - 1), clampi(roundi(candidate.y / TILE), 0, GRID_SIZE - 1))
        if not astar.is_in_boundsv(candidate_cell) or astar.is_point_solid(candidate_cell):
            continue
        var route := astar.get_point_path(from_cell, candidate_cell)
        if from_cell == candidate_cell or not route.is_empty():
            return candidate
    return Vector2(-999999.0, -999999.0)

func _place_building(position: Vector2) -> void:
    if not building_defs.has(build_mode):
        _say("Выбери корректный тип здания.")
        return
    var placement := position.snapped(Vector2(TILE, TILE))
    var placement_cell := Vector2i(roundi(placement.x / TILE), roundi(placement.y / TILE))
    if not astar.is_in_boundsv(placement_cell) or astar.is_point_solid(placement_cell):
        _say("На этом участке нельзя строить: препятствие или непроходимая местность.")
        return
    if _resource_at(placement) >= 0:
        _say("Нельзя перекрывать источник ресурсов.")
        return
    var cost := _building_cost(build_mode)
    if not _can_afford(cost):
        _say("Недостаточно ресурсов.")
        return
    if placement.distance_to(PLAYER_BASE) > 620:
        _say("Строить можно только рядом со своим аилом.")
        return
    for b in buildings:
        if b.pos.distance_to(placement) < 90:
            _say("Место занято.")
            return
    var builder_index := -1
    for idx in selected:
        if idx < units.size() and units[idx].kind == "peasant" and not units[idx].enemy and not bool(units[idx].get("neutral", false)):
            builder_index = idx
            break
    if builder_index < 0:
        var nearest_distance := 700.0
        for i in range(units.size()):
            if units[i].enemy or bool(units[i].get("neutral", false)) or units[i].kind != "peasant":
                continue
            var candidate_distance: float = units[i].pos.distance_to(placement)
            if candidate_distance < nearest_distance:
                nearest_distance = candidate_distance
                builder_index = i
    if builder_index < 0:
        _say("Для строительства нужен крестьянин.")
        return
    var builder_target := _find_build_approach(units[builder_index].pos, placement)
    if builder_target.x < -100000.0:
        _say("До строительной площадки нет свободного пути.")
        return
    _pay(cost)
    var hp := _building_hp(build_mode)
    var building_id := _add_building(build_mode, placement, false, hp, 0.0)
    units[builder_index].order = "build"
    units[builder_index].target = builder_target
    _set_unit_path(units[builder_index],units[builder_index].target)
    for b in buildings:
        if b.id == building_id:
            b.builder_id = units[builder_index].id
    _log("Начато строительство: " + _building_name(build_mode))
    build_mode = ""

func _building_cost(kind: String) -> Dictionary:
    var data: Dictionary = building_defs.get(kind,{})
    return data.get("cost",{})

func _building_hp(kind: String) -> float:
    var data: Dictionary = building_defs.get(kind,{})
    return float(data.get("hp",400))

func _research_steel_arrows() -> void:
    if steel_arrowheads:
        _say("Стальные наконечники уже исследованы.")
        return
    var forge_index := _find_building("forge", false)
    if forge_index < 0 or not bool(buildings[forge_index].complete):
        _say("Сначала дострой кузницу.")
        return
    var cost := {"wood":100,"gold":60}
    if not _can_afford(cost):
        _say("Для исследования нужно 100 дерева и 60 золота.")
        return
    _pay(cost)
    steel_arrowheads = true
    _log("Исследование завершено: стальные наконечники. Урон лучников +15%.")

func _can_afford(cost: Dictionary) -> bool:
    for key in cost:
        if int(player_resources.get(key,0)) < int(cost[key]):
            return false
    return true

func _pay(cost: Dictionary) -> void:
    for key in cost:
        player_resources[key] = int(player_resources[key]) - int(cost[key])

func _recruit(kind: String) -> void:
    if game_state != "playing" or not unit_defs.has(kind):
        return
    var d: Dictionary = unit_defs[kind]
    var queued_population := 0
    for b in buildings:
        if not b.enemy:
            queued_population += b.queue.size()
    if population + queued_population >= population_limit:
        _say("Лимит населения достигнут. Построй дом.")
        return
    var required := "ail" if kind == "peasant" else ("stable" if kind in ["jigit","batyr"] else "barracks")
    var producer := _find_building(required, false)
    if producer < 0 or not buildings[producer].complete:
        _say("Сначала построй: " + _building_name(required))
        return
    var cost: Dictionary = {"food":int(d.cost[0]),"wood":int(d.cost[1]),"gold":int(d.cost[2])}
    if not _can_afford(cost):
        _say("Не хватает ресурсов для найма.")
        return
    _pay(cost)
    buildings[producer].queue.append(kind)
    if buildings[producer].queue.size() == 1:
        buildings[producer].queue_time = float(d.build_time)
    _say("Отряд поставлен в очередь: " + str(d.name))

func _find_building(kind: String, enemy: bool) -> int:
    for i in range(buildings.size()):
        if buildings[i].kind == kind and buildings[i].enemy == enemy and buildings[i].hp > 0:
            return i
    return -1

func _get_building_pos(id: int) -> Vector2:
    for b in buildings:
        if b.id == id:
            return b.pos
    return PLAYER_BASE

func _building_name(kind: String) -> String:
    var data: Dictionary = building_defs.get(kind,{})
    return str(data.get("name",kind))

func _remove_destroyed_buildings() -> void:
    for i in range(buildings.size()-1,-1,-1):
        var b: Dictionary = buildings[i]
        if b.hp > 0:
            continue
        var builder_index := _unit_index_by_id(int(b.builder_id))
        if builder_index >= 0 and str(units[builder_index].order) == "build":
            units[builder_index].order = "idle"
            units[builder_index].path = PackedVector2Array()
            units[builder_index].target = units[builder_index].pos
        if b.kind == "house" and not b.enemy:
            population_limit = maxi(40,population_limit-10)
        var cell := Vector2i(roundi(b.pos.x/TILE),roundi(b.pos.y/TILE))
        if astar.is_in_boundsv(cell):
            astar.set_point_solid(cell,false)
        _log("Разрушено здание: " + _building_name(b.kind))
        buildings.remove_at(i)

func _check_victory() -> void:
    var ail_hp := 0.0
    var palace_hp := 0.0
    for b in buildings:
        if b.id == player_ail_id: ail_hp = b.hp
        if b.id == enemy_palace_id: palace_hp = b.hp
    if ail_hp <= 0:
        game_state = "defeat"
        _log("Поражение: аил разрушен.")
    elif palace_hp <= 0:
        var defenders := 0
        for u in units:
            if u.enemy and u.kind != "peasant" and u.pos.distance_to(ENEMY_CITY) < 500:
                defenders += 1
        if defenders == 0:
            game_state = "victory"
            _log("Победа! Дворец Бухары пал, гарнизон разбит.")

func _edge_scroll(delta: float) -> void:
    if DisplayServer.get_name() == "headless":
        return
    var mouse := get_viewport().get_mouse_position()
    var view := get_viewport_rect().size
    var edge := 12.0
    var speed := 720.0 / camera_zoom
    if mouse.x < edge: camera_pos.x -= speed * delta
    elif mouse.x > view.x-edge: camera_pos.x += speed * delta
    if mouse.y < edge: camera_pos.y -= speed * delta
    elif mouse.y > view.y-edge: camera_pos.y += speed * delta

func _clamp_camera() -> void:
    # Keep the camera inside the world even on unusually wide/tall screens.
    var half := get_viewport_rect().size * 0.5 / camera_zoom
    if half.x * 2.0 >= WORLD_SIZE.x:
        camera_pos.x = WORLD_SIZE.x * 0.5
    else:
        camera_pos.x = clampf(camera_pos.x, half.x, WORLD_SIZE.x - half.x)
    if half.y * 2.0 >= WORLD_SIZE.y:
        camera_pos.y = WORLD_SIZE.y * 0.5
    else:
        camera_pos.y = clampf(camera_pos.y, half.y, WORLD_SIZE.y - half.y)

func _screen_to_world(p: Vector2) -> Vector2:
    return (p - get_viewport_rect().size * 0.5) / camera_zoom + camera_pos

func _set_zoom_at_screen_point(next_zoom: float, screen_point: Vector2) -> void:
    # Preserve the exact world point under the cursor/finger while zooming.
    var anchor_world := _screen_to_world(screen_point)
    camera_zoom = clampf(next_zoom, 0.6, 1.6)
    camera_pos = anchor_world - (screen_point - get_viewport_rect().size * 0.5) / camera_zoom
    _clamp_camera()

func _unhandled_input(event: InputEvent) -> void:
    if game_state != "playing":
        if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
            get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")
        return
    if event is InputEventMouseButton:
        if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
            drag_start = _screen_to_world(event.position)
            drag_end = drag_start
            drag_selecting = true
        elif event.button_index == MOUSE_BUTTON_LEFT and not event.pressed and drag_selecting:
            drag_end = _screen_to_world(event.position)
            if not build_mode.is_empty():
                _place_building(drag_end)
            elif not pending_order.is_empty():
                _give_selected_order(pending_order,drag_end)
                pending_order = ""
            else:
                var node_index := _resource_at(drag_end)
                if node_index >= 0:
                    _assign_gather_order(node_index)
                else:
                    _select_rect(drag_start,drag_end,Input.is_key_pressed(KEY_SHIFT))
            drag_selecting = false
        elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
            var dest := _screen_to_world(event.position)
            var resource_index := _resource_at(dest)
            if resource_index >= 0:
                _assign_gather_order(resource_index)
            elif last_click_time > 0.0 and Time.get_ticks_msec() / 1000.0 - last_click_time < 0.35 and dest.distance_to(last_click_world) < 100:
                _give_selected_order("attack_move",dest)
            else:
                _give_selected_order("move",dest)
            last_click_time = Time.get_ticks_msec() / 1000.0
            last_click_world = dest
        elif event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
            _set_zoom_at_screen_point(camera_zoom + 0.1, event.position)
        elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
            _set_zoom_at_screen_point(camera_zoom - 0.1, event.position)
    elif event is InputEventScreenTouch:
        if event.pressed:
            touch_points[event.index] = event.position
            if touch_points.size() == 2:
                touch_drag_moved = true
                drag_selecting = false
                var points: Array = touch_points.values()
                pinch_start_distance = points[0].distance_to(points[1])
                pinch_start_zoom = camera_zoom
                pinch_start_midpoint = (points[0] + points[1]) * 0.5
                pinch_world_anchor = _screen_to_world(pinch_start_midpoint)
            elif touch_points.size() == 1:
                touch_start_screen = event.position
                touch_drag_moved = false
                drag_selecting = false
        else:
            touch_points.erase(event.index)
            if touch_points.is_empty():
                if touch_selection_mode and touch_drag_moved and drag_selecting:
                    drag_end = _screen_to_world(event.position)
                    _select_rect(drag_start,drag_end,false)
                    drag_selecting = false
                elif not touch_drag_moved:
                    var tap_world := _screen_to_world(event.position)
                    if not build_mode.is_empty():
                        _place_building(tap_world)
                    elif not pending_order.is_empty():
                        _give_selected_order(pending_order,tap_world)
                        pending_order = ""
                    else:
                        var node_index := _resource_at(tap_world)
                        if node_index >= 0:
                            _assign_gather_order(node_index)
                        else:
                            _select_rect(tap_world,tap_world,false)
                pinch_start_distance = 0.0
                pinch_start_midpoint = Vector2.ZERO
    elif event is InputEventScreenDrag:
        touch_points[event.index] = event.position
        if touch_points.size() >= 2:
            var points: Array = touch_points.values()
            var first_touch: Vector2 = points[0]
            var second_touch: Vector2 = points[1]
            var distance: float = first_touch.distance_to(second_touch)
            var midpoint := (first_touch + second_touch) * 0.5
            if pinch_start_distance > 0:
                camera_zoom = clampf(pinch_start_zoom * distance / pinch_start_distance, 0.6, 1.6)
                camera_pos = pinch_world_anchor - (midpoint - get_viewport_rect().size * 0.5) / camera_zoom
                _clamp_camera()
        elif touch_selection_mode:
            touch_drag_moved = true
            if not drag_selecting:
                drag_start = _screen_to_world(touch_start_screen)
                drag_selecting = true
            drag_end = _screen_to_world(event.position)
            queue_redraw()
        else:
            touch_drag_moved = true
            camera_pos -= event.relative / camera_zoom
    elif event is InputEventKey and event.pressed:
        if event.keycode == KEY_W: camera_pos.y -= 100
        elif event.keycode == KEY_S: camera_pos.y += 100
        elif event.keycode == KEY_A: camera_pos.x -= 100
        elif event.keycode == KEY_D: camera_pos.x += 100
        elif event.keycode == KEY_ESCAPE: get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")
        elif event.keycode >= KEY_1 and event.keycode <= KEY_9:
            var group: int = int(event.keycode - KEY_1 + 1)
            if event.ctrl_pressed:
                control_groups[group] = _selected_unit_ids()
            else:
                _select_group(group)

func _resource_at(point: Vector2) -> int:
    for i in range(resources_nodes.size()):
        if resources_nodes[i].amount > 0 and resources_nodes[i].pos.distance_to(point) < 70:
            return i
    return -1

func _assign_gather_order(node_index: int) -> void:
    var node: Dictionary = resources_nodes[node_index]
    var assigned := 0
    for idx in selected:
        if idx < units.size() and units[idx].kind == "peasant" and not units[idx].enemy and not bool(units[idx].get("neutral", false)):
            if float(units[idx].carry) > 0.0:
                if str(units[idx].get("carry_kind", "")).is_empty():
                    units[idx].carry_kind = str(units[idx].gather_kind)
                units[idx].gather_kind = str(node.kind)
                units[idx].order = "return_resource"
                _set_unit_path(units[idx], _get_building_pos(player_ail_id))
            else:
                units[idx].gather_kind = str(node.kind)
                units[idx].order = "gather"
                _set_unit_path(units[idx], node.pos)
            assigned += 1
    if assigned > 0:
        _say("Крестьяне отправлены: " + str(node.label))
    else:
        _say("Выбери крестьянина, чтобы добывать ресурс.")

func _select_rect(a: Vector2,b: Vector2,add: bool) -> void:
    if not add: selected.clear()
    var rect := Rect2(a,b-a).abs()
    for i in range(units.size()):
        if not units[i].enemy and not bool(units[i].get("neutral", false)) and rect.has_point(units[i].pos) and not selected.has(i):
            selected.append(i)
    if selected.is_empty() and not add:
        var best := -1
        var best_d := 60.0
        for i in range(units.size()):
            if units[i].enemy or bool(units[i].get("neutral", false)): continue
            var d: float = units[i].pos.distance_to(b)
            if d < best_d:
                best_d = d
                best = i
        if best >= 0: selected.append(best)
    _refresh_ui()

func _give_selected_order(order: String,destination: Vector2) -> void:
    var count := selected.size()
    for slot in range(count):
        var idx: int = selected[slot]
        if idx >= units.size() or units[idx].enemy or bool(units[idx].get("neutral", false)):
            continue
        var offset := Vector2.ZERO
        if formation == "line":
            offset = Vector2(0,(slot-(count-1)*0.5)*34)
        elif formation == "wedge":
            offset = Vector2(absf(slot-(count-1)*0.5)*28,(slot-(count-1)*0.5)*38)
        else:
            offset = Vector2((slot%3-1)*32,(int(slot/3)-1)*32)
        units[idx].target = destination + offset
        units[idx].order = order
        _set_unit_path(units[idx],units[idx].target)
    _say("Приказ отдан: " + order)

func _selected_unit_ids() -> Array[int]:
    var ids: Array[int] = []
    for idx in selected:
        if idx < units.size() and not units[idx].enemy and not bool(units[idx].get("neutral", false)):
            ids.append(int(units[idx].id))
    return ids

func _select_group(group: int) -> void:
    selected.clear()
    for id in control_groups.get(group,[]):
        var idx := _unit_index_by_id(int(id))
        if idx >= 0 and not units[idx].enemy and not bool(units[idx].get("neutral", false)):
            selected.append(idx)
    _refresh_ui()

func _unit_index_by_id(id: int) -> int:
    for i in range(units.size()):
        if int(units[i].id) == id: return i
    return -1

func _refresh_ui() -> void:
    if not is_instance_valid(top_label): return
    top_label.text = "Еда %d   Дерево %d   Золото %d     Население %d/%d     День %02d:%02d" % [
        player_resources.food,player_resources.wood,player_resources.gold,population,population_limit,
        int(game_clock/60),int(game_clock)%60
    ]
    selection_label.text = "Выбрано: %d   Строй: %s   %s" % [selected.size(),formation,game_state]
    var recent_events := PackedStringArray()
    for entry in event_log.slice(0,4):
        recent_events.append(str(entry))
    event_label.text = "События:\n" + "\n".join(recent_events)
    if is_instance_valid(minimap): minimap.queue_redraw()
    if game_state == "victory":
        message_label.text = "ПОБЕДА! Бухара покорена. Нажми «Заново»."
    elif game_state == "defeat":
        message_label.text = "ПОРАЖЕНИЕ. Аил разрушен. Нажми «Заново»."

func _say(text: String) -> void:
    if is_instance_valid(message_label): message_label.text = text

func _log(text: String) -> void:
    event_log.push_front(text)
    if event_log.size() > 8: event_log.pop_back()
    _say(text)

func _draw_minimap() -> void:
    var map_size := minimap.size
    if map_size.x <= 0.0 or map_size.y <= 0.0:
        return
    var scale := map_size / WORLD_SIZE
    minimap.draw_rect(Rect2(Vector2.ZERO,map_size),Color("#27382d"),true)
    minimap.draw_rect(Rect2(Vector2(1984.0 * scale.x,0),Vector2(128.0 * scale.x,map_size.y)),Color("#477f9b"),true)
    minimap.draw_rect(Rect2(Vector2(1880.0 * scale.x,1792.0 * scale.y),Vector2(336.0 * scale.x,512.0 * scale.y)),Color("#b6a276"),true)
    for b in buildings:
        var building_pos: Vector2 = b["pos"]
        var p: Vector2 = building_pos * scale
        var color := Color("#d5b65d") if b.kind=="palace" else (Color("#b34b3f") if b.enemy else Color("#5d9cbd"))
        minimap.draw_circle(p,maxf(1.5,map_size.x / 104.0),color)
    for u in units:
        var unit_pos: Vector2 = u["pos"]
        var p: Vector2 = unit_pos * scale
        var unit_color := Color("#858585") if bool(u.get("neutral", false)) else (Color("#df6255") if u.enemy else Color("#83c8ed"))
        minimap.draw_circle(p,maxf(1.0,map_size.x / 145.0),unit_color)
    var half := get_viewport_rect().size * 0.5 / camera_zoom
    var top_left := (camera_pos-half) * scale
    var view_size := get_viewport_rect().size / camera_zoom * scale
    minimap.draw_rect(Rect2(top_left,view_size),Color.WHITE,false,1.5)

func _draw() -> void:
    draw_set_transform(get_viewport_rect().size*0.5-camera_pos*camera_zoom,0.0,Vector2(camera_zoom,camera_zoom))
    draw_rect(Rect2(Vector2.ZERO,WORLD_SIZE),Color("#c6ae78"),true)
    # Земельные зоны.
    draw_rect(Rect2(Vector2(2600,1300),Vector2(1300,1500)),Color("#8f9e58"),true)
    draw_rect(Rect2(Vector2(250,1100),Vector2(1100,1800)),Color("#c7a86c"),true)
    draw_rect(Rect2(Vector2(0,0),Vector2(4096,300)),Color("#9c8b68"),true)
    draw_rect(Rect2(Vector2(0,3800),Vector2(4096,296)),Color("#9c8b68"),true)
    # Река с единственным бродом.
    draw_rect(Rect2(Vector2(1984,0),Vector2(128,4096)),Color("#477f9b"),true)
    draw_rect(Rect2(Vector2(1880,1792),Vector2(336,512)),Color("#b6a276"),true)
    # Дорожные ориентиры и ресурсные зоны.
    draw_rect(Rect2(Vector2(640,1960),Vector2(2688,80)),Color("#b79c6d"),true)
    for n in resources_nodes:
        var c := Color("#d5c95a") if n.kind=="food" else (Color("#3f7142") if n.kind=="wood" else Color("#a49d92"))
        draw_circle(n.pos,42,c)
        draw_string(ThemeDB.fallback_font,n.pos+Vector2(-45,-52),str(n.label),HORIZONTAL_ALIGNMENT_LEFT,-1,18,Color("#fff5d8"))
    # Строения.
    for b in buildings:
        var color := Color("#b34b3f") if b.enemy else Color("#3d7294")
        if b.kind=="wall": color = Color("#76685a")
        elif b.kind=="palace": color = Color("#d7b65f")
        elif b.kind=="ail": color = Color("#6f8b4e")
        var size := Vector2(58,58) if b.kind=="wall" else Vector2(100,82)
        draw_rect(Rect2(b.pos-size*0.5,size),color,true)
        draw_rect(Rect2(b.pos-size*0.5,size),Color("#ead9b8"),false,2)
        if not b.complete:
            draw_rect(Rect2(b.pos+Vector2(-30,48),Vector2(60,5)),Color("#30271d"),true)
            draw_rect(Rect2(b.pos+Vector2(-30,48),Vector2(60*b.progress,5)),Color("#d9b84e"),true)
        if b.hp < b.max_hp:
            draw_rect(Rect2(b.pos+Vector2(-32,-52),Vector2(64,5)),Color("#3c2824"),true)
            draw_rect(Rect2(b.pos+Vector2(-32,-52),Vector2(64*maxf(0,b.hp/b.max_hp),5)),Color("#68c65a"),true)
    # Юниты.
    for i in range(units.size()):
        var u: Dictionary = units[i]
        var color := Color("#858585") if bool(u.get("neutral", false)) else (Color("#a63e35") if u.enemy else Color("#286d9c"))
        var radius := 13.0 if u.kind!="peasant" else 10.0
        draw_circle(u.pos,radius,color)
        draw_circle(u.pos,4,Color("#ead9b8"))
        if u.hp < u.max_hp:
            draw_rect(Rect2(u.pos+Vector2(-15,-23),Vector2(30,4)),Color("#33251f"),true)
            draw_rect(Rect2(u.pos+Vector2(-15,-23),Vector2(30*maxf(0,u.hp/u.max_hp),4)),Color("#62c45b"),true)
        if selected.has(i): draw_arc(u.pos,21,0,TAU,24,Color.YELLOW,2)
    for p in projectiles:
        var t := 1.0 - float(p.life) / maxf(0.01,float(p.from.distance_to(p.to)/280.0))
        draw_line(p.from,p.from.lerp(p.to,t),Color("#f5e6a8"),3)
    if drag_selecting:
        var rect := Rect2(drag_start,drag_end-drag_start).abs()
        draw_rect(rect,Color(1,1,0,0.12),true)
        draw_rect(rect,Color.YELLOW,false,2)
    draw_set_transform(Vector2.ZERO,0.0,Vector2.ONE)
