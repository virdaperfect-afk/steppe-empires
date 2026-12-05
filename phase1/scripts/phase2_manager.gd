extends Node
## Phase 2 systems: siege engines, capitulation, city loyalty, governors and revolts.
## The battle scene remains the source of truth for units, buildings and resources.

const CITY_TICK := 1.0
const CITY_CENTER := Vector2(640, 2048)
const INITIAL_WALL_HP := 9700.0
const SIEGE_COST := {
    "ram": {"wood": 180, "gold": 40},
    "light_cannon": {"wood": 120, "gold": 180},
    "heavy_cannon": {"wood": 220, "gold": 320}
}
const GOVERNORS := ["Родственник", "Местный знатный", "Военный батыр", "Жёсткий", "Справедливый"]
const GOVERNOR_BONUS := [0.015, 0.03, 0.01, 0.005, 0.028]

var battle: Node
var city_loyalty := 100.0
var city_food := 900.0
var tax_level := 1
var governor_index := 1
var governor_fidelity := 55.0
var fear := 0.0
var respect := 0.0
var rebellion_active := false
var rebellion_wave := 0
var rebellion_timer := 0.0
var city_tick := 0.0
var siege_cooldowns: Dictionary = {}
var city_captured := false
var city_plundered := false
var consolidation_time := 0.0
const CONSOLIDATION_REQUIRED := 60.0
const CONSOLIDATION_LOYALTY_REQUIRED := 50.0
var authority := 0.0
var enemy_start_count := 12
var neutral_timers: Dictionary = {}
var status_label: Label
var governor_label: Label
var tax_label: Label

func _ready() -> void:
    battle = get_parent()
    _build_controls()
    _ensure_gate()
    _refresh()

func _process(delta: float) -> void:
    if battle == null or str(battle.get("game_state")) != "playing":
        return
    city_tick += delta
    _update_siege(delta)
    _update_neutral_retreats(delta)
    if city_tick >= CITY_TICK:
        city_tick = 0.0
        _update_city()
        _refresh()

func _build_controls() -> void:
    var hud = battle.get("hud") as CanvasLayer
    if hud == null:
        return
    var panel := PanelContainer.new()
    panel.name = "Phase2CityPanel"
    panel.position = Vector2(8, 155)
    panel.custom_minimum_size = Vector2(300, 180)
    var col := VBoxContainer.new()
    panel.add_child(col)
    status_label = Label.new()
    status_label.text = "Осада и управление городом"
    col.add_child(status_label)
    governor_label = Label.new()
    col.add_child(governor_label)
    tax_label = Label.new()
    col.add_child(tax_label)
    _add_button(col, "Таран (180 дерева, 40 золота)", func(): _recruit_siege("ram"))
    _add_button(col, "Лёгкая пушка (120 дерева, 180 золота)", func(): _recruit_siege("light_cannon"))
    _add_button(col, "Тяжёлая пушка (220 дерева, 320 золота)", func(): _recruit_siege("heavy_cannon"))
    _add_button(col, "Сменить наместника", _cycle_governor)
    _add_button(col, "Изменить налог", _cycle_tax)
    _add_button(col, "Предложить капитуляцию", _offer_surrender)
    _add_button(col, "Принять почётную сдачу", _accept_honorable)
    _add_button(col, "Принять безоговорочную сдачу", _accept_unconditional)
    _add_button(col, "Разграбить захваченный город", _plunder_city)
    hud.add_child(panel)

func _add_button(parent: VBoxContainer, caption: String, action: Callable) -> void:
    var button := Button.new()
    button.text = caption
    button.custom_minimum_size = Vector2(280, 34)
    button.pressed.connect(action)
    parent.add_child(button)

func _ensure_gate() -> void:
    var buildings: Array = battle.get("buildings")
    for building in buildings:
        if str(building.kind) == "gate":
            return
    battle.call("_add_building", "gate", CITY_CENTER + Vector2(134, -6), true, 500.0, 1.0)

func _recruit_siege(kind: String) -> void:
    if not SIEGE_COST.has(kind):
        return
    if int(battle.get("population")) >= int(battle.get("population_limit")):
        battle.call("_say", "Лимит населения достигнут. Построй дом.")
        return
    var resources: Dictionary = battle.get("player_resources")
    var cost: Dictionary = SIEGE_COST[kind]
    for key in cost:
        if int(resources.get(key, 0)) < int(cost[key]):
            battle.call("_say", "Недостаточно ресурсов для осадной машины.")
            return
    for key in cost:
        resources[key] = int(resources.get(key, 0)) - int(cost[key])
    battle.set("player_resources", resources)
    var base: Vector2 = battle.call("_get_building_pos", int(battle.get("player_ail_id")))
    battle.call("_spawn_unit", kind, base + Vector2(0, 90), false)
    battle.call("_log", "Подготовлена осадная машина: " + _siege_name(kind))

func _siege_name(kind: String) -> String:
    match kind:
        "ram": return "Таран"
        "light_cannon": return "Лёгкая пушка"
        "heavy_cannon": return "Тяжёлая пушка"
    return kind

func _nearest_live_enemy_building(unit: Dictionary, buildings: Array) -> int:
    var target_index := -1
    var best := INF
    for i in range(buildings.size()):
        var target: Dictionary = buildings[i]
        if not bool(target.enemy) or float(target.hp) <= 0.0:
            continue
        var distance: float = unit.pos.distance_to(target.pos)
        if distance < best:
            best = distance
            target_index = i
    return target_index

func _update_siege(delta: float) -> void:
    var units: Array = battle.get("units")
    var buildings: Array = battle.get("buildings")
    for unit in units:
        if bool(unit.enemy) or str(unit.kind) not in ["ram", "light_cannon", "heavy_cannon"]:
            continue
        var target_index := _nearest_live_enemy_building(unit, buildings)
        var best := INF
        if target_index >= 0:
            best = unit.pos.distance_to(buildings[target_index].pos)
        if target_index < 0:
            continue
        var reach := 80.0 if unit.kind == "ram" else 320.0
        if best > reach:
            var target_id := int(buildings[target_index].id)
            if str(unit.order) != "attack_move" or int(unit.get("siege_target_id", -1)) != target_id:
                unit.order = "attack_move"
                unit.siege_target_id = target_id
                var approach: Vector2 = buildings[target_index].pos + (unit.pos - buildings[target_index].pos).normalized() * 80.0
                unit.target = approach
                battle.call("_set_unit_path", unit, approach)
            continue
        unit.siege_target_id = int(buildings[target_index].id)
        var cd := float(siege_cooldowns.get(int(unit.id), 0.0))
        cd -= delta
        if cd <= 0.0:
            var damage := 40.0 if unit.kind == "ram" else (20.0 if unit.kind == "light_cannon" else 55.0)
            if str(unit.kind) == "ram" and best > 80.0:
                continue
            buildings[target_index].hp = maxf(0.0, float(buildings[target_index].hp) - damage)
            cd = 1.0 if unit.kind == "ram" else (3.0 if unit.kind == "light_cannon" else 5.0)
            if float(buildings[target_index].hp) <= 0.0:
                battle.call("_log", "Осадная машина разрушила: " + str(battle.call("_building_name", str(buildings[target_index].kind))))
        siege_cooldowns[int(unit.id)] = cd
    battle.set("units", units)
    battle.set("buildings", buildings)

func _update_city() -> void:
    var food_delta := (0.008 if city_food > 0 else -0.05) + 0.01 + authority / 5000.0
    city_food = maxf(0.0, city_food - 0.2)
    var tax_delta := -0.015 if tax_level == 2 else (-0.005 if tax_level == 1 else 0.0)
    var governor_delta: float = float(GOVERNOR_BONUS[governor_index])
    if governor_index == 1:
        governor_delta += 0.0
    var palace_hp := _palace_hp()
    var wall_ratio := _wall_integrity_ratio()
    var wall_delta := -0.01 if wall_ratio < 0.7 else 0.0
    var culture_delta := -0.006 if governor_index == 1 else (-0.012 if city_loyalty < 60 else 0.0)
    var garrison_delta := 0.02 if _defender_strength() >= 150.0 else (-0.01 if _defender_strength() < 60.0 else 0.0)
    city_loyalty = clampf(city_loyalty + food_delta + tax_delta + governor_delta + wall_delta + culture_delta + garrison_delta, 0.0, 100.0)
    if rebellion_active:
        rebellion_timer += 1.0
        if rebellion_timer >= 20.0:
            rebellion_timer = 0.0
            _spawn_rebellion_wave()
    elif city_loyalty < 30.0:
        rebellion_timer += 1.0
        if rebellion_timer >= 30.0:
            rebellion_timer = 0.0
            var chance := 0.4 if city_loyalty < 15 else (0.15 if city_loyalty < 30 else 0.02)
            if randf() < chance:
                _start_rebellion()
    else:
        rebellion_timer = 0.0
    if palace_hp <= 0.0 and _enemy_garrison_count() == 0:
        _capture_city()
    if city_captured:
        if city_loyalty >= CONSOLIDATION_LOYALTY_REQUIRED and not rebellion_active:
            consolidation_time += CITY_TICK
        else:
            consolidation_time = 0.0
        if consolidation_time >= CONSOLIDATION_REQUIRED and str(battle.get("game_state")) == "playing":
            battle.set("game_state", "victory")
            battle.call("_log", "ПОБЕДА! Бухара удержана и умиротворена.")
            battle.call("_refresh_ui")

func _enemy_garrison_count() -> int:
    var units: Array = battle.get("units")
    var count := 0
    for unit in units:
        if bool(unit.enemy) and str(unit.kind) != "peasant" and float(unit.hp) > 0.0:
            count += 1
    return count

func _palace_hp() -> float:
    var buildings: Array = battle.get("buildings")
    for building in buildings:
        if str(building.kind) == "palace" and bool(building.enemy):
            return float(building.hp)
    return 0.0

func _wall_integrity_ratio() -> float:
    var buildings: Array = battle.get("buildings")
    var current := 0.0
    for building in buildings:
        if bool(building.enemy) and str(building.kind) in ["wall", "gate"]:
            current += maxf(0.0, float(building.hp))
    # Destroyed walls are removed from the live building list, so the denominator must remain fixed.
    return clampf(current / INITIAL_WALL_HP, 0.0, 1.0)

func _start_rebellion() -> void:
    if rebellion_active:
        return
    rebellion_active = true
    rebellion_wave = 0
    rebellion_timer = 0.0
    battle.call("_log", "В Бухаре вспыхнуло восстание!")

func _spawn_rebellion_wave() -> void:
    if rebellion_wave >= 3:
        rebellion_active = false
        return
    rebellion_wave += 1
    var count := 6 if rebellion_wave == 1 else 4
    for i in range(count):
        battle.call("_spawn_unit", "spearman", CITY_CENTER + Vector2(randf_range(-100, 100), randf_range(-100, 100)), true)
    battle.call("_log", "Повстанцы выступили к дворцу. Волна " + str(rebellion_wave))

func _offer_surrender() -> void:
    if city_captured:
        battle.call("_say", "Бухара уже под контролем. Удерживай город.")
        return
    var garrison := _enemy_garrison_count()
    var conditions := _surrender_available()
    if conditions:
        battle.call("_say", "Бухара готова обсуждать капитуляцию. Выбери условия сдачи.")
    else:
        battle.call("_say", "Бухара отвергает предложение. Ослабь гарнизон, стены или мораль.")

func _accept_honorable() -> void:
    if city_captured:
        battle.call("_say", "Бухара уже под контролем.")
        return
    if not _surrender_available():
        battle.call("_say", "Условия капитуляции ещё не выполнены.")
        return
    var units: Array = battle.get("units")
    var survivors := 0
    for i in range(units.size() - 1, -1, -1):
        if not bool(units[i].enemy):
            continue
        if str(units[i].kind) == "peasant":
            units[i].enemy = false
            units[i].neutral = true
            units[i].order = "move"
            units[i].target = Vector2(-100.0, units[i].pos.y)
            battle.call("_set_unit_path", units[i], units[i].target)
            neutral_timers[int(units[i].id)] = 20.0
            continue
        if survivors % 2 == 0:
            units[i].enemy = false
            units[i].neutral = true
            units[i].order = "move"
            units[i].target = Vector2(-100.0, units[i].pos.y)
            battle.call("_set_unit_path", units[i], units[i].target)
            neutral_timers[int(units[i].id)] = 20.0
        else:
            units.remove_at(i)
        survivors += 1
    battle.set("units", units)
    var empty_selection: Array[int] = []
    battle.set("selected", empty_selection)
    city_loyalty = 65.0
    respect = minf(100.0, respect + 10.0)
    _capture_city()
    battle.call("_log", "Бухара приняла почётную сдачу. Гарнизон сложил оружие.")

func _accept_unconditional() -> void:
    if city_captured:
        battle.call("_say", "Бухара уже под контролем.")
        return
    if not _surrender_available():
        battle.call("_say", "Условия капитуляции ещё не выполнены.")
        return
    var units: Array = battle.get("units")
    for i in range(units.size() - 1, -1, -1):
        if bool(units[i].enemy):
            units.remove_at(i)
    battle.set("units", units)
    var empty_selection: Array[int] = []
    battle.set("selected", empty_selection)
    city_loyalty = 20.0
    authority -= 15.0
    fear = minf(100.0, fear + 15.0)
    _capture_city()
    battle.call("_log", "Бухара капитулировала безоговорочно. Гарнизон разоружён.")

func _surrender_available() -> bool:
    var garrison := _enemy_garrison_count()
    var weakened := garrison < float(enemy_start_count) * 0.25
    var morale_low := _average_enemy_morale() < 30.0
    var force_ratio := _attacker_strength() >= maxf(1.0, _defender_strength()) * 4.0
    return morale_low or _wall_integrity_ratio() < 0.4 or city_food <= 0.0 or weakened or force_ratio

func _average_enemy_morale() -> float:
    var units: Array = battle.get("units")
    var total := 0.0
    var count := 0
    for unit in units:
        if bool(unit.enemy) and str(unit.kind) != "peasant" and float(unit.hp) > 0.0:
            total += float(unit.morale)
            count += 1
    return total / count if count > 0 else 0.0

func _attacker_strength() -> float:
    var units: Array = battle.get("units")
    var strength := 0.0
    for unit in units:
        if not bool(unit.enemy) and not bool(unit.get("neutral", false)) and str(unit.kind) != "peasant" and float(unit.hp) > 0.0 and unit.pos.distance_to(CITY_CENTER) <= 500.0:
            strength += float(unit.hp) + float(unit.attack) * 5.0
    return strength

func _defender_strength() -> float:
    var units: Array = battle.get("units")
    var strength := 0.0
    for unit in units:
        if bool(unit.enemy) and str(unit.kind) != "peasant" and float(unit.hp) > 0.0:
            strength += float(unit.hp) + float(unit.attack) * 5.0
    return strength

func _update_neutral_retreats(delta: float) -> void:
    var units: Array = battle.get("units")
    for id in neutral_timers.keys():
        neutral_timers[id] = float(neutral_timers[id]) - delta
        if float(neutral_timers[id]) <= 0.0:
            for i in range(units.size() - 1, -1, -1):
                if int(units[i].id) == int(id):
                    units.remove_at(i)
                    break
            neutral_timers.erase(id)
    battle.set("units", units)

func _plunder_city() -> void:
    if not city_captured:
        battle.call("_say", "Сначала захвати город.")
        return
    if city_plundered:
        battle.call("_say", "Город уже разграблен. Повторно получить добычу нельзя.")
        return
    city_plundered = true
    var resources: Dictionary = battle.get("player_resources")
    resources.gold = int(resources.get("gold", 0)) + 300
    battle.set("player_resources", resources)
    city_loyalty = 10.0
    authority -= 25.0
    fear = minf(100.0, fear + 10.0)
    battle.call("_log", "Город разграблен: +300 золота, авторитет −25. Лояльность упала до 10.")

func _capture_city() -> void:
    if city_captured:
        return
    city_captured = true
    if city_loyalty >= 99.0:
        city_loyalty = 35.0
    # When the palace falls after a siege, surviving civilian peasants must not
    # remain marked as hostile. Evacuate them exactly as in honorable surrender.
    var units: Array = battle.get("units")
    for unit in units:
        if bool(unit.enemy) and str(unit.kind) == "peasant":
            unit.enemy = false
            unit.neutral = true
            unit.order = "move"
            unit.target = Vector2(-100.0, unit.pos.y)
            battle.call("_set_unit_path", unit, unit.target)
            neutral_timers[int(unit.id)] = 20.0
    battle.set("units", units)
    battle.call("_log", "Бухара перешла под контроль игрока. Назначь наместника и удерживай лояльность.")

func _cycle_governor() -> void:
    if not city_captured:
        battle.call("_say", "Сначала захвати Бухару, чтобы назначить наместника.")
        return
    governor_index = (governor_index + 1) % GOVERNORS.size()
    governor_fidelity = 70.0 if governor_index == 0 else (55.0 if governor_index == 1 else 60.0)
    city_loyalty = maxf(0.0, city_loyalty - 10.0)
    battle.call("_say", "Новый наместник: " + GOVERNORS[governor_index])

func _cycle_tax() -> void:
    if not city_captured:
        battle.call("_say", "Налоги можно менять только после захвата Бухары.")
        return
    tax_level = (tax_level + 1) % 3
    battle.call("_say", "Налог изменён: " + ["низкий", "обычный", "высокий"][tax_level])

func _refresh() -> void:
    if is_instance_valid(status_label):
        var hold_status := " • Удержание: %d/%d сек." % [roundi(consolidation_time), roundi(CONSOLIDATION_REQUIRED)] if city_captured else ""
        status_label.text = "Бухара • Лояльность: %d/100 • Еда: %d%s" % [roundi(city_loyalty), roundi(city_food), hold_status]
    if is_instance_valid(governor_label):
        governor_label.text = "Наместник: " + GOVERNORS[governor_index] + " • Верность: %d" % roundi(governor_fidelity)
    if is_instance_valid(tax_label):
        tax_label.text = "Налог: " + ["низкий", "обычный", "высокий"][tax_level] + " • Страх %d / Уважение %d" % [roundi(fear), roundi(respect)]
