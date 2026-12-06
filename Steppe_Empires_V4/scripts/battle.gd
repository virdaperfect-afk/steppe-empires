extends Node2D

const CityRules = preload("res://scripts/city_governance.gd")
const WorldRules = preload("res://scripts/world_systems.gd")
const DiplomacyRules = preload("res://scripts/diplomacy.gd")
const TradeRules = preload("res://scripts/trade_systems.gd")
const SteppeBuildingVisuals = preload("res://scripts/building_visuals.gd")
const WorldMapRules = preload("res://scripts/world_map.gd")
const CombatRules = preload("res://scripts/combat_rules.gd")
const StrategyRules = preload("res://scripts/strategy_tactics.gd")
const PrisonersRules = preload("res://scripts/prisoners.gd")
const FameRules = preload("res://scripts/fame.gd")
const SpiesRules = preload("res://scripts/spies.gd")
const NightRules = preload("res://scripts/night_cycle.gd")
const DiseaseRules = preload("res://scripts/disease.gd")
const AmbushRules = preload("res://scripts/ambush.gd")
const ExperienceRules = preload("res://scripts/experience.gd")
const InternalEvents = preload("res://scripts/internal_events.gd")
const FatigueRules = preload("res://scripts/fatigue.gd")
const CoalitionRules = preload("res://scripts/coalitions.gd")
const CoalitionsRules = preload("res://scripts/coalitions.gd")
const FertilityRules = preload("res://scripts/fertility.gd")
const SlavesRules = preload("res://scripts/slaves.gd")
const UnitAnimState = preload("res://scripts/presentation/unit_anim_state.gd")
const UnitDrawAnimation = preload("res://scripts/presentation/unit_draw_animation.gd")
const UnitVisualRegistry = preload("res://scripts/presentation/unit_visual_registry.gd")
const HorsesRules = preload("res://scripts/horses.gd")
const FogRules = preload("res://scripts/fog_of_war.gd")
const BuildingEconomy = preload("res://scripts/building_economy.gd")
const WORLD_SIZE := Vector2(6144.0, 6144.0)
const UNIT_DATA_PATH := "res://data/units.json"
const START_POSITION := Vector2(650.0, 3000.0)
const BATTLE_SAVE_PATH := "user://steppe_battle_save.dat"
const BATTLE_SAVE_VERSION := 1

var defs: Dictionary = {}
var building_defs: Dictionary = {}
var buildings: Array[Dictionary] = []
var next_building_id := 1
var palace_id := -1
var building_placement_kind := ""
var units: Array[Dictionary] = []
var selected: Array[int] = []
var control_groups: Dictionary = {}
var resource_nodes: Array[Dictionary] = []
var terrain_details: Array[Dictionary] = []
var navigation_grid: AStarGrid2D
var navigation_path_cache: Dictionary = {}
var projectiles: Array[Dictionary] = []
var next_unit_id := 1
var next_morale_event_id := 1
var game_time := 0.0
var campaign_truce_until := 0.0
var commander_unit_id := -1
var recent_casualties: Array[Dictionary] = []
var leader_death_events: Array[Dictionary] = []
var city_state: Dictionary = {}
var city_loyalty_timer := 0.0
var city_production_timer := 0.0
var city_production_remainders := {"food": 0.0, "wood": 0.0, "gold": 0.0}
var city_rebellion_timer := 0.0
var city_suppression_timer := 0.0
var city_surrender_available := false
var city_cruelty_timer := 0.0
var player_authority := 0.0
var player_prisoners := 0
var player_fame := 0.0
var field_victory_awarded := false
var _disease_check_timer := 0.0
var event_timer := 0.0
var pending_event: Dictionary = {}
var coalition_state := {"active": false, "members": [], "attack_in": 0.0}
var tribes_destroyed_count := 0
var event_choice_buttons: Array[Button] = []
var player_epithet := ""
var cavalry_wins := 0
var player_flanking_kills := 0
var player_has_spy := false
var night_elapsed := 0.0
var player_slaves := 0
var slaves_on_mine := 0
var region_fertility := 80.0
var irrigation_timer := 0.0
var battle_captures := 0
var player_fear := 0.0
var player_respect := 0.0
var world_features: Dictionary = {}
var tribes: Array[Dictionary] = []
var nations: Array[Dictionary] = []
var hostage_nation_id := ""
var season_state := {"index": 0, "year": 1, "elapsed": 0.0, "name": "Зима"}
var court_state := {"military": 50, "merchants": 50, "clergy": 50, "nomad_nobility": 50, "bureaucrats": 50}
var religion_state := {"islam": 60.0, "sufism": 60.0, "steppe": 50.0, "respect_bonus": 0.0}
var tribe_peace_seconds := 0.0
var tribe_ai_timer := 0.0
var world_hud_timer := 0.0
var blessing_timer := 0.0

var resources := {"food": 400, "wood": 300, "gold": 200, "stone": 50, "horses": 8}
var pasture_timer := 0.0
var fog_refresh_timer := 0.0
var fog_visibility_initialized := false
var _player_vision_observers: Array = []
var _visible_enemy_ids: Dictionary = {}
var _known_enemy_building_ids: Dictionary = {}
var explored_regions: Dictionary = {}
var current_region_name := "Родная степь"
var exploration_timer := 0.0
var enemy_resources := {"food": 360, "wood": 120, "gold": 120}
var recruitment_queue: Array[Dictionary] = []
var enemy_recruitment_queue: Array[Dictionary] = []
var player_upgrades := {"steel_tips": false}
var population := 0
var population_limit := 40

var ai_timer := 0.0

var camera_pos := Vector2(650.0, 3000.0)
var camera_zoom := 1.0
const CAMERA_MIN_ZOOM := 0.45
const CAMERA_MAX_ZOOM := 2.2
var camera_dragging := false
var pinch_start_midpoint := Vector2.ZERO
var mouse_dragging := false
var mouse_edge_scroll_enabled := false
var mouse_drag_start := Vector2.ZERO
var mouse_drag_screen_start := Vector2.ZERO
var touch_active := false
var touch_moved := false
var touch_selecting := false
var touch_screen_start := Vector2.ZERO
var touch_world_start := Vector2.ZERO
var touch_screen_current := Vector2.ZERO
var active_touch_index := -1
var touch_points: Dictionary = {}
var pinch_start_distance := 0.0
var pinch_start_zoom := 1.0

var pending_order := "move"
var current_formation := "line"
var player_stance := "aggressive"
var enemy_stance := "defensive"
var game_over := false

var hud: CanvasLayer
var resource_label: Label
var status_label: Label
var selected_label: Label
var event_log_label: Label
var event_log: Array[String] = []
var city_label: Label
var surrender_button: Button
var unconditional_surrender_button: Button
var governor_option: OptionButton
var governor_button: Button
var plunder_button: Button
var tribe_option: OptionButton
var tribe_info_label: Label
var world_info_label: Label
var tribe_gift_button: Button
var tribe_alliance_button: Button
var tribe_vassal_button: Button
var tribe_annex_button: Button
var tribe_quest_button: Button
var court_feast_button: Button
var religion_bless_button: Button
var trade_resource_option: OptionButton
var trade_send_button: Button
var trade_info_label: Label
var nation_option: OptionButton
var diplomacy_info_label: Label
var nation_war_button: Button
var nation_alliance_button: Button
var nation_tribute_button: Button
var nation_secret_button: Button
var nation_hostage_button: Button


func _ready() -> void:
    var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(UNIT_DATA_PATH))
    if not parsed is Dictionary:
        push_error("Не удалось загрузить data/units.json")
        return
    defs = parsed
    var parsed_buildings: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/buildings.json"))
    if not parsed_buildings is Dictionary:
        push_error("Не удалось загрузить data/buildings.json")
        return
    building_defs = parsed_buildings
    var parsed_features: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/features.json"))
    if not parsed_features is Dictionary:
        push_error("Не удалось загрузить data/features.json")
        return
    world_features = parsed_features
    var parsed_tribes: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/tribes.json"))
    if not parsed_tribes is Dictionary or not parsed_tribes.has("tribes"):
        push_error("Не удалось загрузить data/tribes.json")
        return
    tribes = WorldRules.initialize_tribes(parsed_tribes["tribes"])
    var parsed_nations: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/nations.json"))
    if not parsed_nations is Dictionary or not parsed_nations.has("nations"):
        push_error("Не удалось загрузить data/nations.json")
        return
    nations = DiplomacyRules.initialize_nations(parsed_nations["nations"])
    _generate_terrain_details()
    _build_navigation_grid()
    resource_nodes = WorldMapRules.resource_layout()
    resource_nodes.append({"type": "stone", "pos": Vector2(1050, 2250), "amount": 1600.0, "radius": 46.0, "region": "home_steppe"})
    resource_nodes.append({"type": "stone", "pos": Vector2(2450, 1450), "amount": 1800.0, "radius": 50.0, "region": "ridge_pass"})
    _create_initial_buildings()
    _refresh_siege_navigation()
    city_state = {"name":"Бухара","owner_enemy":true,"captured":false,"loyalty":50,"food":360.0,"initial_defenders":12.0,"initial_citadel_hp":1400.0,"citadel_hp":1400.0,"morale":100.0,"defenders":12.0,"attacker_strength":0.0,"garrison_strength":12.0,"recommended_garrison":150.0,"governor_type":"","governor_fidelity":0.0,"culture_penalty":0.012,"mosque_intact":true,"high_tax":false,"wall_integrity":1.0,"cruelty_penalty":0.0,"food_and_morale_below_threshold":false,"rebellion_wave":0,"rebellion_active":false,"held_timer":0.0,"plunder_allowed":false,"plundered":false,"honourable_surrender":false}
    _make_hud()

    _spawn("jigit", Vector2(650, 3000), false)
    _spawn("batyr", Vector2(710, 3060), false)
    for i in range(5):
        _spawn("peasant", Vector2(470 + i * 28, 3160), false)
    for i in range(8):
        _spawn("spear", Vector2(3450 + i * 22, 950 + (i % 3) * 35), true)
    var archer_garrison_positions := [
        Vector2(3320, 710), Vector2(3680, 710),
        Vector2(3270, 890), Vector2(3730, 890)
    ]
    for archer_position in archer_garrison_positions:
        _spawn("archer", archer_position, true)

    # Bukhara now funds its army through real workers instead of passive income.
    var enemy_worker_assignments := [
        [3, Vector2(2580, 1650)],
        [4, Vector2(3050, 2450)],
        [5, Vector2(3650, 1750)]
    ]
    for assignment in enemy_worker_assignments:
        _spawn("peasant", assignment[1], true)
        var worker_index := units.size() - 1
        units[worker_index]["order"] = "gather"
        units[worker_index]["gather_node"] = int(assignment[0])
        units[worker_index]["target"] = resource_nodes[int(assignment[0])]["pos"]

    _refresh_hud()
    _clamp_camera()
    queue_redraw()


func _generate_terrain_details() -> void:
    var rng := RandomNumberGenerator.new()
    rng.seed = 20261205
    for i in range(260):
        var position := Vector2(
            rng.randf_range(35.0, WORLD_SIZE.x - 35.0),
            rng.randf_range(35.0, WORLD_SIZE.y - 35.0)
        )
        if position.x > 950.0 and position.x < 1270.0:
            continue
        terrain_details.append({
            "pos": position,
            "kind": rng.randi_range(0, 2),
            "scale": rng.randf_range(0.7, 1.35)
        })


func _make_hud() -> void:
    hud = CanvasLayer.new()
    hud.name = "HUD"
    add_child(hud)

    var panel := PanelContainer.new()
    panel.position = Vector2(10, 10)
    panel.custom_minimum_size = Vector2(720, 120)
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
        ["Батыр", "batyr"],
        ["Таран", "ram"],
        ["Башня", "siege_tower"]
    ]
    for item in recruits:
        var button := Button.new()
        button.text = item[0]
        button.custom_minimum_size = Vector2(72, 48)
        button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        button.pressed.connect(_hire.bind(item[1]))
        recruit_row.add_child(button)

    var build_row := HBoxContainer.new()
    build_row.position = Vector2(10, 120)
    build_row.add_theme_constant_override("separation", 5)
    hud.add_child(build_row)
    var build_actions := [
        ["Дом · 80 дерева", "house"],
        ["Казарма · 150", "barracks"],
        ["Конюшня · 120+80", "stable"],
        ["Кузница · 100+60", "smithy"],
        ["Башня · 120+25", "watchtower"],
        ["Рынок · 100/160/80", "market"]
    ]
    for item in build_actions:
        var build_button := Button.new()
        build_button.text = item[0]
        build_button.custom_minimum_size = Vector2(98, 48)
        build_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        build_button.pressed.connect(_begin_build.bind(item[1]))
        build_row.add_child(build_button)

    var action_row := HBoxContainer.new()
    action_row.position = Vector2(10, 170)
    action_row.add_theme_constant_override("separation", 6)
    hud.add_child(action_row)

    var actions := [
        ["Движение", "move"],
        ["Атака-марш", "attack_move"],
        ["Собирать", "gather"],
        ["Армия", "select_all"],
        ["Стоп", "stop"],
        ["Сохранить", "save_game"],
        ["Загрузить", "load_game"],
        ["Заново", "restart"]
    ]
    for item in actions:
        var button := Button.new()
        button.text = item[0]
        button.custom_minimum_size = Vector2(84, 48)
        button.pressed.connect(_action.bind(item[1]))
        action_row.add_child(button)

    var formation_row := HBoxContainer.new()
    formation_row.position = Vector2(10, 222)
    formation_row.add_theme_constant_override("separation", 6)
    hud.add_child(formation_row)
    var formations := [
        ["Линия", "line"], ["Клин", "wedge"], ["Каре", "square"],
        ["Колонна", "column"], ["Рассыпной", "skirmish"], ["Полумесяц", "crescent"], ["Свободный", "loose"]
    ]
    for item in formations:
        var formation_button := Button.new()
        formation_button.text = item[0]
        formation_button.custom_minimum_size = Vector2(82, 44)
        formation_button.pressed.connect(_set_formation.bind(item[1]))
        formation_row.add_child(formation_button)
    var menu_button := Button.new()
    menu_button.text = "Меню"
    menu_button.custom_minimum_size = Vector2(64, 44)
    menu_button.pressed.connect(_action.bind("menu"))
    formation_row.add_child(menu_button)

    var stance_row := HBoxContainer.new()
    stance_row.position = Vector2(10, 270)
    stance_row.add_theme_constant_override("separation", 6)
    hud.add_child(stance_row)
    for item in [["Наступление", "aggressive"], ["Оборона", "defensive"], ["Налёт", "raid"], ["Удержание", "hold"]]:
        var stance_button := Button.new()
        stance_button.text = str(item[0])
        stance_button.custom_minimum_size = Vector2(120, 40)
        stance_button.pressed.connect(_set_player_stance.bind(str(item[1])))
        stance_row.add_child(stance_button)

    var utility_row := HBoxContainer.new()
    utility_row.position = Vector2(10, 318)
    utility_row.add_theme_constant_override("separation", 6)
    hud.add_child(utility_row)
    var repair_button := Button.new()
    repair_button.text = "Ремонт"
    repair_button.custom_minimum_size = Vector2(88, 44)
    repair_button.pressed.connect(_begin_repair_nearest)
    utility_row.add_child(repair_button)
    for prisoner_action in [["Казнь", "execute"], ["Отпустить", "release"], ["Рабы", "enslave"], ["Вербовать", "recruit"]]:
        var prisoner_button := Button.new()
        prisoner_button.text = str(prisoner_action[0])
        prisoner_button.custom_minimum_size = Vector2(88, 44)
        prisoner_button.pressed.connect(_resolve_prisoners.bind(str(prisoner_action[1])))
        utility_row.add_child(prisoner_button)
    var army_button := Button.new()
    army_button.text = "Армия"
    army_button.custom_minimum_size = Vector2(88, 44)
    army_button.pressed.connect(_action.bind("select_all"))
    utility_row.add_child(army_button)
    var workers_button := Button.new()
    workers_button.text = "Рабочие"
    workers_button.custom_minimum_size = Vector2(88, 44)
    workers_button.pressed.connect(_action.bind("select_workers"))
    utility_row.add_child(workers_button)

    var event_row := HBoxContainer.new()
    event_row.position = Vector2(10, 368)
    event_row.add_theme_constant_override("separation", 6)
    hud.add_child(event_row)
    for i in range(2):
        var event_button := Button.new()
        event_button.text = "Выбор %d" % (i + 1)
        event_button.custom_minimum_size = Vector2(170, 44)
        event_button.disabled = true
        event_button.pressed.connect(_event_choice.bind(i))
        event_row.add_child(event_button)
        event_choice_buttons.append(event_button)
    var spy_button := Button.new()
    spy_button.text = "Шпион"
    spy_button.custom_minimum_size = Vector2(70, 44)
    spy_button.pressed.connect(_hire_spy)
    event_row.add_child(spy_button)
    var irrigation_button := Button.new()
    irrigation_button.text = "Ирригация"
    irrigation_button.custom_minimum_size = Vector2(100, 44)
    irrigation_button.pressed.connect(_begin_irrigation)
    event_row.add_child(irrigation_button)

    city_label = Label.new()
    city_label.position = Vector2(10, 420)
    city_label.custom_minimum_size = Vector2(550, 28)
    city_label.add_theme_font_size_override("font_size", 14)
    hud.add_child(city_label)
    surrender_button = Button.new()
    surrender_button.text = "Принять почётную сдачу"
    surrender_button.position = Vector2(10, 450)
    surrender_button.custom_minimum_size = Vector2(250, 48)
    surrender_button.pressed.connect(_accept_honourable_surrender)
    hud.add_child(surrender_button)
    unconditional_surrender_button = Button.new()
    unconditional_surrender_button.text = "Принять безоговорочную сдачу"
    unconditional_surrender_button.position = Vector2(10, 504)
    unconditional_surrender_button.custom_minimum_size = Vector2(250, 48)
    unconditional_surrender_button.pressed.connect(_accept_unconditional_surrender)
    hud.add_child(unconditional_surrender_button)
    governor_option = OptionButton.new()
    governor_option.position = Vector2(270, 450)
    governor_option.custom_minimum_size = Vector2(170, 48)
    governor_option.add_item("Родственник", 0)
    governor_option.add_item("Местный знатный", 1)
    governor_option.add_item("Военный батыр", 2)
    governor_option.add_item("Жёсткий", 3)
    governor_option.add_item("Справедливый", 4)
    hud.add_child(governor_option)
    governor_button = Button.new()
    governor_button.text = "Назначить"
    governor_button.position = Vector2(445, 450)
    governor_button.custom_minimum_size = Vector2(110, 48)
    governor_button.pressed.connect(_assign_selected_governor)
    hud.add_child(governor_button)
    plunder_button = Button.new()
    plunder_button.text = "Разграбить город"
    plunder_button.position = Vector2(10, 558)
    plunder_button.custom_minimum_size = Vector2(250, 48)
    plunder_button.pressed.connect(_plunder_city)
    hud.add_child(plunder_button)

    selected_label = Label.new()
    selected_label.position = Vector2(10, 610)
    selected_label.custom_minimum_size = Vector2(550, 32)
    selected_label.add_theme_font_size_override("font_size", 14)
    hud.add_child(selected_label)

    var event_panel := PanelContainer.new()
    event_panel.name = "EventLogPanel"
    event_panel.position = Vector2(10, 820)
    event_panel.custom_minimum_size = Vector2(550, 235)
    hud.add_child(event_panel)
    var event_column := VBoxContainer.new()
    event_column.add_theme_constant_override("separation", 4)
    event_panel.add_child(event_column)
    var event_title := Label.new()
    event_title.text = "ЖУРНАЛ СОБЫТИЙ · ПОСЛЕДНИЕ 8"
    event_title.add_theme_font_size_override("font_size", 13)
    event_column.add_child(event_title)
    event_log_label = Label.new()
    event_log_label.name = "EventLog"
    event_log_label.custom_minimum_size = Vector2(520, 190)
    event_log_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    event_log_label.add_theme_font_size_override("font_size", 12)
    event_log_label.text = "События появятся здесь."
    event_column.add_child(event_log_label)

    var minimap := Control.new()
    minimap.name = "Minimap"
    minimap.set_script(load("res://scripts/minimap.gd"))
    minimap.anchor_left = 1.0
    minimap.anchor_right = 1.0
    minimap.anchor_top = 1.0
    minimap.anchor_bottom = 1.0
    minimap.offset_left = -245.0
    minimap.offset_right = -15.0
    minimap.offset_top = -245.0
    minimap.offset_bottom = -15.0
    minimap.mouse_filter = Control.MOUSE_FILTER_STOP
    hud.add_child(minimap)

    # Touch-friendly zoom and camera reset controls above the minimap.
    var camera_panel := PanelContainer.new()
    camera_panel.name = "CameraControls"
    camera_panel.anchor_left = 1.0
    camera_panel.anchor_right = 1.0
    camera_panel.anchor_top = 1.0
    camera_panel.anchor_bottom = 1.0
    camera_panel.offset_left = -245.0
    camera_panel.offset_right = -15.0
    camera_panel.offset_top = -310.0
    camera_panel.offset_bottom = -255.0
    camera_panel.mouse_filter = Control.MOUSE_FILTER_STOP
    hud.add_child(camera_panel)
    var camera_row := HBoxContainer.new()
    camera_row.add_theme_constant_override("separation", 6)
    camera_panel.add_child(camera_row)
    var zoom_out_button := Button.new()
    zoom_out_button.text = "−"
    zoom_out_button.tooltip_text = "Отдалить"
    zoom_out_button.custom_minimum_size = Vector2(56, 48)
    zoom_out_button.add_theme_font_size_override("font_size", 24)
    zoom_out_button.pressed.connect(_zoom_camera_step.bind(1.0 / 1.2))
    camera_row.add_child(zoom_out_button)
    var zoom_in_button := Button.new()
    zoom_in_button.text = "+"
    zoom_in_button.tooltip_text = "Приблизить"
    zoom_in_button.custom_minimum_size = Vector2(56, 48)
    zoom_in_button.add_theme_font_size_override("font_size", 24)
    zoom_in_button.pressed.connect(_zoom_camera_step.bind(1.2))
    camera_row.add_child(zoom_in_button)
    var camera_home_button := Button.new()
    camera_home_button.text = "⌖"
    camera_home_button.tooltip_text = "Вернуть камеру в начало"
    camera_home_button.custom_minimum_size = Vector2(56, 48)
    camera_home_button.add_theme_font_size_override("font_size", 22)
    camera_home_button.pressed.connect(_reset_camera)
    camera_row.add_child(camera_home_button)

    var world_panel := PanelContainer.new()
    world_panel.name = "WorldDiplomacyPanel"
    world_panel.position = Vector2(570, 10)
    world_panel.custom_minimum_size = Vector2(720, 132)
    hud.add_child(world_panel)
    var world_column := VBoxContainer.new()
    world_column.add_theme_constant_override("separation", 4)
    world_panel.add_child(world_column)
    world_info_label = Label.new()
    world_info_label.add_theme_font_size_override("font_size", 13)
    world_column.add_child(world_info_label)
    var tribe_row := HBoxContainer.new()
    tribe_row.add_theme_constant_override("separation", 4)
    world_column.add_child(tribe_row)
    tribe_option = OptionButton.new()
    tribe_option.custom_minimum_size = Vector2(150, 48)
    for tribe_index in range(tribes.size()):
        tribe_option.add_item(str(tribes[tribe_index].get("name", "Племя")), tribe_index)
    tribe_option.item_selected.connect(_on_tribe_selected)
    tribe_row.add_child(tribe_option)
    tribe_gift_button = _add_world_button(tribe_row, "Дар 100", _on_tribe_gift)
    tribe_alliance_button = _add_world_button(tribe_row, "Союз", _on_tribe_alliance)
    tribe_vassal_button = _add_world_button(tribe_row, "Вассал", _on_tribe_vassal)
    tribe_annex_button = _add_world_button(tribe_row, "Присоединить", _on_tribe_annex)
    tribe_quest_button = _add_world_button(tribe_row, "Квест", _on_tribe_quest)
    court_feast_button = _add_world_button(tribe_row, "Пир", _on_court_feast)
    religion_bless_button = _add_world_button(tribe_row, "Благословение", _on_religion_blessing)
    tribe_info_label = Label.new()
    tribe_info_label.add_theme_font_size_override("font_size", 12)
    world_column.add_child(tribe_info_label)

    var diplomacy_panel := PanelContainer.new()
    diplomacy_panel.name = "HanDiplomacyPanel"
    diplomacy_panel.position = Vector2(570, 150)
    diplomacy_panel.custom_minimum_size = Vector2(720, 105)
    hud.add_child(diplomacy_panel)
    var diplomacy_column := VBoxContainer.new()
    diplomacy_column.add_theme_constant_override("separation", 3)
    diplomacy_panel.add_child(diplomacy_column)
    diplomacy_info_label = Label.new()
    diplomacy_info_label.add_theme_font_size_override("font_size", 12)
    diplomacy_column.add_child(diplomacy_info_label)
    var diplomacy_row := HBoxContainer.new()
    diplomacy_row.add_theme_constant_override("separation", 4)
    diplomacy_column.add_child(diplomacy_row)
    nation_option = OptionButton.new()
    nation_option.custom_minimum_size = Vector2(145, 48)
    for nation_index in range(nations.size()):
        if str(nations[nation_index].get("id", "")) in ["kyrgyz", "bukhara"]:
            continue
        nation_option.add_item(str(nations[nation_index].get("name", "Ханство")), nation_index)
    nation_option.item_selected.connect(_on_nation_selected)
    diplomacy_row.add_child(nation_option)
    nation_war_button = _add_world_button(diplomacy_row, "Война / мир", _on_nation_war_or_peace)
    nation_alliance_button = _add_world_button(diplomacy_row, "Союз", _on_nation_alliance)
    nation_tribute_button = _add_world_button(diplomacy_row, "Дань", _on_nation_tribute)
    nation_secret_button = _add_world_button(diplomacy_row, "Тайный союз", _on_nation_secret_alliance)
    nation_hostage_button = _add_world_button(diplomacy_row, "Заложник", _on_nation_hostage)

    var trade_panel := PanelContainer.new()
    trade_panel.name = "CaravanTradePanel"
    trade_panel.position = Vector2(570, 260)
    trade_panel.custom_minimum_size = Vector2(720, 90)
    hud.add_child(trade_panel)
    var trade_column := VBoxContainer.new()
    trade_column.add_theme_constant_override("separation", 3)
    trade_panel.add_child(trade_column)
    trade_info_label = Label.new()
    trade_info_label.add_theme_font_size_override("font_size", 12)
    trade_column.add_child(trade_info_label)
    var trade_row := HBoxContainer.new()
    trade_row.add_theme_constant_override("separation", 5)
    trade_column.add_child(trade_row)
    trade_resource_option = OptionButton.new()
    trade_resource_option.custom_minimum_size = Vector2(150, 48)
    trade_resource_option.add_item("100 еды", 0)
    trade_resource_option.add_item("100 дерева", 1)
    trade_row.add_child(trade_resource_option)
    trade_send_button = _add_world_button(trade_row, "Отправить караван", _on_send_trade_caravan)


func _set_formation(formation: String) -> void:
    if formation not in StrategyRules.FORMATIONS:
        return
    current_formation = formation
    _set_status("Строй: %s · стойка: %s." % [StrategyRules.formation_label(formation), StrategyRules.stance_label(player_stance)])
    queue_redraw()


func _set_player_stance(stance: String) -> void:
    if stance not in StrategyRules.STANCES:
        return
    player_stance = stance
    var composition := StrategyRules.composition_ratios(units, false)
    current_formation = StrategyRules.recommended_formation(
        float(composition.get("cavalry_ratio", 0.0)),
        float(composition.get("spear_ratio", 0.0)),
        float(composition.get("archer_ratio", 0.0)),
        player_stance
    )
    _set_status("Стойка: %s · рекомендованный строй: %s" % [StrategyRules.stance_label(player_stance), StrategyRules.formation_label(current_formation)])
    queue_redraw()


func _refresh_hud() -> void:
    if is_instance_valid(selected_label):
        if selected.is_empty():
            selected_label.text = "Выбери отряд или выдели несколько юнитов рамкой."
        else:
            var selected_details: Array[String] = []
            for selected_index in selected.slice(0, 4):
                if selected_index < 0 or selected_index >= units.size():
                    continue
                var selected_unit: Dictionary = units[selected_index]
                selected_details.append("%s · %d/%d HP" % [str(defs.get(str(selected_unit["kind"]), {}).get("name", selected_unit["kind"])), int(selected_unit["hp"]), int(selected_unit["max_hp"])])
            selected_label.text = "Выбрано: " + "   ".join(selected_details)
    if is_instance_valid(event_log_label) and not event_log.is_empty():
        event_log_label.text = "\n".join(event_log)
    if is_instance_valid(city_label) and not city_state.is_empty():
        var owner_text := "под контролем Бухары" if bool(city_state.get("owner_enemy", true)) else "под вашим контролем"
        var siege := _city_siege_snapshot() if bool(city_state.get("owner_enemy", true)) else city_state
        var wall_text := "Стены: %d/%d проломов · Цитадель: %d%%" % [int(siege.get("breached_segments", 0)), int(siege.get("wall_segments_total", 12)), roundi(100.0 * float(siege.get("citadel_hp", 0.0)) / maxf(1.0, float(siege.get("initial_citadel_hp", 1.0))))]
        city_label.text = "БУХАРА · %s · Лояльность %d · %s · Наместник: %s" % [owner_text, int(city_state.get("loyalty", 50)), wall_text, str(city_state.get("governor_type", "нет"))]
    if is_instance_valid(surrender_button):
        surrender_button.disabled = bool(city_state.get("captured", false)) or not bool(city_state.get("owner_enemy", true)) or not city_surrender_available
    if is_instance_valid(unconditional_surrender_button):
        unconditional_surrender_button.disabled = bool(city_state.get("captured", false)) or not bool(city_state.get("owner_enemy", true)) or not city_surrender_available
    if is_instance_valid(governor_option):
        governor_option.disabled = not bool(city_state.get("captured", false))
    if is_instance_valid(governor_button):
        governor_button.disabled = not bool(city_state.get("captured", false))
    if is_instance_valid(plunder_button):
        plunder_button.disabled = not bool(city_state.get("plunder_allowed", false)) or bool(city_state.get("plundered", false))
    if is_instance_valid(resource_label):
        var training_status := ""
        if not recruitment_queue.is_empty():
            var queued_kind := str(recruitment_queue[0]["kind"])
            var queued_name := str(defs.get(queued_kind, {}).get("name", queued_kind))
            training_status = "   Обучение: %s %dс" % [queued_name, ceili(float(recruitment_queue[0]["remaining"]))]
        var night_tag := ""
        if NightRules.feature_enabled(world_features) and NightRules.is_night(night_elapsed):
            night_tag = " · НОЧЬ"
        resource_label.text = "Еда %d  Дерево %d  Золото %d  Камень %d  Кони %d  |  Войско %d/%d  |  Страх %d  Уважение %d  Авторитет %d  |  %s%s  |  %s  |  Плен %d%s" % [
            int(resources.get("food", 0)), int(resources.get("wood", 0)), int(resources.get("gold", 0)),
            int(resources.get("stone", 0)), int(resources.get("horses", 0)),
            population, population_limit, int(player_fear), int(player_respect), int(player_authority),
            str(season_state.get("name", "")), night_tag, current_region_name, player_prisoners, training_status
        ]
    _refresh_world_hud()
    _refresh_diplomacy_hud()
    _refresh_trade_hud()


func _add_world_button(parent: HBoxContainer, caption: String, callback: Callable) -> Button:
    var button := Button.new()
    button.text = caption
    button.custom_minimum_size = Vector2(72, 48)
    button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    button.pressed.connect(callback)
    parent.add_child(button)
    return button


func _selected_tribe_index() -> int:
    if not is_instance_valid(tribe_option) or tribes.is_empty():
        return -1
    return clampi(tribe_option.get_selected_id(), 0, tribes.size() - 1)


func _refresh_world_hud() -> void:
    if not is_instance_valid(world_info_label):
        return
    world_info_label.text = "%s · Год %d | Двор: военные %d · купцы %d · духовенство %d · знать %d · чиновники %d | Вера: ислам %.0f · суфизм %.0f · степь %.0f" % [
        str(season_state.get("name", "Зима")), int(season_state.get("year", 1)),
        int(court_state.get("military", 50)), int(court_state.get("merchants", 50)),
        int(court_state.get("clergy", 50)), int(court_state.get("nomad_nobility", 50)),
        int(court_state.get("bureaucrats", 50)), float(religion_state.get("islam", 0.0)),
        float(religion_state.get("sufism", 0.0)), float(religion_state.get("steppe", 0.0))
    ]
    var tribe_index := _selected_tribe_index()
    if tribe_index < 0:
        tribe_info_label.text = "Независимые племена не найдены."
        return
    var tribe: Dictionary = tribes[tribe_index]
    var quest_names := {"deliver_food": "Привезти 200 еды", "hold_pasture": "Удержать пастбище 90 секунд"}
    var status := "присоединено" if bool(tribe.get("joined", false)) else ("вассал" if bool(tribe.get("vassal", false)) else ("союзник" if bool(tribe.get("alliance", false)) else ("враждебное" if bool(tribe.get("at_war", false)) else "независимое")))
    var quest_status := "выполнен" if bool(tribe.get("quest_completed", false)) else str(quest_names.get(str(tribe.get("quest", "")), "нет задания"))
    if str(tribe.get("quest", "")) == "hold_pasture" and not bool(tribe.get("quest_completed", false)):
        quest_status += " · %.0f/90с" % float(tribe.get("quest_hold_progress", 0.0))
    tribe_info_label.text = "%s · вождь %s · отношение %d · %d всадников · %s · Задание: %s" % [
        str(tribe.get("name", "Племя")), str(tribe.get("leader", "Вождь")),
        int(tribe.get("relation", 0)), int(tribe.get("riders", 0)), status, quest_status
    ]
    tribe_gift_button.disabled = bool(tribe.get("joined", false)) or int(resources.get("gold", 0)) < 100
    tribe_alliance_button.disabled = not WorldRules.can_alliance(tribe) or bool(tribe.get("alliance", false))
    tribe_vassal_button.disabled = not WorldRules.can_vassalize(tribe) or bool(tribe.get("vassal", false))
    tribe_annex_button.disabled = not WorldRules.can_annex(tribe, player_authority, tribe_peace_seconds)
    tribe_quest_button.disabled = str(tribe.get("quest", "")) != "deliver_food" or bool(tribe.get("quest_completed", false)) or int(resources.get("food", 0)) < 200
    court_feast_button.disabled = int(resources.get("food", 0)) < 200 or int(resources.get("gold", 0)) < 100
    religion_bless_button.disabled = int(resources.get("gold", 0)) < 50


func _selected_nation_index() -> int:
    if not is_instance_valid(nation_option) or nations.is_empty():
        return -1
    var index := nation_option.get_selected_id()
    return index if index >= 0 and index < nations.size() else -1


func _refresh_diplomacy_hud() -> void:
    if not is_instance_valid(diplomacy_info_label):
        return
    var index := _selected_nation_index()
    if index < 0:
        diplomacy_info_label.text = "Дипломатические отношения не загружены."
        return
    var nation: Dictionary = nations[index]
    var status_names := {"war":"война", "peace":"мир", "alliance":"союз", "tributary":"данник", "puppet":"марионетка"}
    var hostage_text := "Заложник: нет" if hostage_nation_id == "" else "Заложник: " + hostage_nation_id
    var secret_text := " · тайный союз" if bool(nation.get("secret_alliance", false)) else ""
    diplomacy_info_label.text = "%s · отношение %d · статус: %s%s · %s" % [
        str(nation.get("name", "Ханство")), int(nation.get("relation", 0)),
        str(status_names.get(str(nation.get("status", "peace")), "мир")), secret_text, hostage_text
    ]
    nation_war_button.disabled = str(nation.get("status", "")) == "puppet"
    nation_alliance_button.disabled = int(nation.get("relation", -100)) < 40 or str(nation.get("status", "")) != "peace"
    nation_tribute_button.disabled = int(nation.get("relation", -100)) < 60 or str(nation.get("status", "")) not in ["peace", "alliance"]
    nation_secret_button.disabled = int(nation.get("relation", -100)) < 40 or str(nation.get("status", "")) != "peace" or bool(nation.get("secret_alliance", false))
    nation_hostage_button.disabled = hostage_nation_id != "" and hostage_nation_id != str(nation.get("id", ""))


func _on_nation_selected(_index: int) -> void:
    _refresh_diplomacy_hud()


func _on_nation_war_or_peace() -> void:
    var index := _selected_nation_index()
    if index < 0:
        return
    var nation: Dictionary = nations[index]
    if str(nation.get("status", "")) == "war":
        nations[index] = DiplomacyRules.make_peace(nation)
        _set_status("Мир заключён с ханством %s." % str(nation.get("name", "")))
    else:
        var result: Dictionary = DiplomacyRules.declare_war(nation, player_respect, hostage_nation_id != "")
        nations[index] = result["nation"]
        player_respect = float(result["respect"])
        _set_status("Объявлена война ханству %s. Отношение −30." % str(nation.get("name", "")))
    _refresh_hud()


func _on_nation_alliance() -> void:
    var index := _selected_nation_index()
    if index < 0:
        return
    var updated: Dictionary = DiplomacyRules.form_alliance(nations[index])
    if str(updated.get("status", "")) != "alliance":
        _set_status("Для союза требуется отношение не ниже 40 и мир.")
        return
    nations[index] = updated
    _set_status("Заключён открытый союз с ханством %s." % str(updated.get("name", "")))
    _refresh_hud()


func _on_nation_tribute() -> void:
    var index := _selected_nation_index()
    if index < 0:
        return
    var updated: Dictionary = DiplomacyRules.demand_tribute(nations[index])
    if str(updated.get("status", "")) != "tributary":
        _set_status("Дань можно потребовать при отношении 60 и выше в мирное время.")
        return
    nations[index] = updated
    _set_status("Ханство %s согласилось платить дань." % str(updated.get("name", "")))
    _refresh_hud()


func _on_nation_secret_alliance() -> void:
    var index := _selected_nation_index()
    if index < 0:
        return
    var updated: Dictionary = DiplomacyRules.make_secret_alliance(nations[index])
    if not bool(updated.get("secret_alliance", false)):
        _set_status("Тайный союз требует отношения 40 и мирного статуса.")
        return
    nations[index] = updated
    _set_status("Заключён тайный союз с ханством %s. Он не отображается другим державам." % str(updated.get("name", "")))
    _refresh_hud()


func _on_nation_hostage() -> void:
    var index := _selected_nation_index()
    if index < 0:
        return
    var nation_id := str(nations[index].get("id", ""))
    var result: Dictionary = DiplomacyRules.hostage_action(hostage_nation_id, nation_id)
    if not bool(result["accepted"]):
        _set_status("В дипломатии можно удерживать только одного заложника.")
        return
    hostage_nation_id = str(result["hostage_id"])
    _set_status("Заложник отпущен." if hostage_nation_id == "" else "В ханстве %s принят заложник." % str(nations[index].get("name", "")))
    _refresh_hud()


func _has_player_market() -> bool:
    for building in buildings:
        if str(building.get("kind", "")) == "market" and not bool(building.get("enemy", true)) and bool(building.get("completed", false)) and float(building.get("hp", 0.0)) > 0.0:
            return true
    return false


func _player_market_position() -> Vector2:
    for building in buildings:
        if str(building.get("kind", "")) == "market" and not bool(building.get("enemy", true)) and bool(building.get("completed", false)) and float(building.get("hp", 0.0)) > 0.0:
            return Vector2(building.get("pos", START_POSITION))
    return START_POSITION


func _refresh_trade_hud() -> void:
    if not is_instance_valid(trade_info_label):
        return
    var index := _selected_tribe_index()
    if index < 0:
        trade_info_label.text = "Торговля: выбери племенной стан."
        trade_send_button.disabled = true
        return
    var tribe: Dictionary = tribes[index]
    var market_built := _has_player_market()
    var open := TradeRules.can_trade(tribe, market_built)
    trade_info_label.text = "Караваны: %s · маршрут к %s · 100 единиц груза · выручка зависит от отношения." % [
        "рынок построен" if market_built else "сначала построй рынок",
        str(tribe.get("name", "племя"))
    ]
    var resource_type := "food" if trade_resource_option.get_selected_id() == 0 else "wood"
    trade_send_button.disabled = not open or int(resources.get(resource_type, 0)) < 100


func _on_send_trade_caravan() -> void:
    var index := _selected_tribe_index()
    if index < 0:
        return
    var tribe: Dictionary = tribes[index]
    if not _has_player_market():
        _set_status("Для торговли сначала построй и заверши Торговый двор.")
        return
    if not TradeRules.can_trade(tribe, true):
        _set_status("Торговый путь закрыт: нужны мирные отношения не ниже 0.")
        return
    var resource_type := "food" if trade_resource_option.get_selected_id() == 0 else "wood"
    if int(resources.get(resource_type, 0)) < 100:
        _set_status("Для каравана требуется 100 единиц выбранного ресурса.")
        return
    var quote: Dictionary = TradeRules.quote(resource_type, 100, int(tribe.get("relation", 0)))
    if not bool(quote.get("accepted", false)):
        return
    resources[resource_type] = int(resources[resource_type]) - 100
    var origin := _player_market_position()
    var position_data: Array = tribe.get("position", [0.0, 0.0])
    var destination := Vector2(float(position_data[0]), float(position_data[1]))
    _spawn("caravan", origin + Vector2(0.0, 55.0), false)
    var caravan_index := units.size() - 1
    units[caravan_index]["order"] = "move"
    units[caravan_index]["target"] = destination
    units[caravan_index]["caravan_active"] = true
    units[caravan_index]["caravan_stage"] = "outbound"
    units[caravan_index]["caravan_origin"] = origin
    units[caravan_index]["caravan_destination"] = destination
    units[caravan_index]["caravan_destination_id"] = str(tribe.get("id", ""))
    units[caravan_index]["caravan_cargo_type"] = resource_type
    units[caravan_index]["caravan_cargo_amount"] = 100
    units[caravan_index]["caravan_payout"] = int(quote["gold"])
    _set_status("Караван отправлен к %s. Прибыль %d золота будет получена только после возвращения." % [str(tribe.get("name", "племя")), int(quote["gold"])])
    _refresh_hud()


func _update_caravans() -> void:
    for unit_index in range(units.size()):
        if str(units[unit_index].get("kind", "")) != "caravan" or not bool(units[unit_index].get("caravan_active", false)):
            continue
        if float(units[unit_index].get("hp", 0.0)) <= 0.0:
            units[unit_index]["caravan_active"] = false
            _set_status("Караван уничтожен в пути. Груз потерян.")
            continue
        var stage := str(units[unit_index].get("caravan_stage", "outbound"))
        var target := Vector2(units[unit_index].get("target", Vector2.ZERO))
        var position := Vector2(units[unit_index].get("pos", Vector2.ZERO))
        if position.distance_to(target) > 85.0:
            continue
        if stage == "outbound":
            units[unit_index]["caravan_stage"] = "return"
            units[unit_index]["target"] = Vector2(units[unit_index].get("caravan_origin", START_POSITION))
            units[unit_index]["order"] = "move"
            _set_status("Караван достиг стана и продал груз. Теперь возвращается домой.")
        else:
            var settlement: Dictionary = TradeRules.settle_caravan(
                resources,
                str(units[unit_index].get("caravan_cargo_type", "food")),
                int(units[unit_index].get("caravan_cargo_amount", 0)),
                int(units[unit_index].get("caravan_payout", 0))
            )
            if bool(settlement.get("accepted", false)):
                resources = settlement["resources"]
                _set_status("Караван вернулся. Торговая выручка: +%d золота." % int(units[unit_index].get("caravan_payout", 0)))
            units[unit_index]["caravan_active"] = false
            units[unit_index]["caravan_completed"] = true
            units[unit_index]["order"] = "idle"
            _refresh_hud()


func _on_tribe_selected(_index: int) -> void:
    _refresh_hud()


func _on_tribe_gift() -> void:
    var index := _selected_tribe_index()
    if index < 0:
        return
    var result: Dictionary = WorldRules.gift(tribes[index], int(resources.get("gold", 0)))
    if not bool(result["accepted"]):
        _set_status("Для дара нужно 100 золота.")
        return
    tribes[index] = result["tribe"]
    resources["gold"] = result["gold"]
    _set_status("Дар принят племенем %s. Отношение +15." % str(tribes[index]["name"]))
    _refresh_hud()


func _on_tribe_alliance() -> void:
    var index := _selected_tribe_index()
    if index < 0:
        return
    if not WorldRules.can_alliance(tribes[index]):
        _set_status("Для союза нужно отношение не ниже 40.")
        return
    tribes[index] = WorldRules.form_alliance(tribes[index])
    _set_status("%s заключили с вами союз." % str(tribes[index]["name"]))
    _refresh_hud()


func _on_tribe_vassal() -> void:
    var index := _selected_tribe_index()
    if index < 0:
        return
    if not WorldRules.can_vassalize(tribes[index]):
        _set_status("Для вассалитета нужно отношение 60 и выполненное задание.")
        return
    tribes[index] = WorldRules.make_vassal(tribes[index])
    _set_status("%s признали вашу власть и будут присылать три всадника каждые три минуты." % str(tribes[index]["name"]))
    _refresh_hud()


func _on_tribe_annex() -> void:
    var index := _selected_tribe_index()
    if index < 0:
        return
    var result: Dictionary = WorldRules.annex(tribes[index], player_authority, tribe_peace_seconds)
    if not bool(result["accepted"]):
        _set_status("Присоединение требует отношения 80, живого вождя, выполненного задания, авторитета 30 и трёх минут мира.")
        return
    tribes[index] = result["tribe"]
    player_authority = float(result["authority"])
    var position_data: Array = tribes[index].get("position", [650.0, 3000.0])
    var camp_position := Vector2(float(position_data[0]), float(position_data[1]))
    _spawn("tribal_rider", camp_position + Vector2(28.0, 35.0), false)
    _set_status("%s присоединены к ханству. Авторитет +15, получен уникальный всадник племени." % str(tribes[index]["name"]))
    _refresh_hud()


func _on_tribe_quest() -> void:
    var index := _selected_tribe_index()
    if index < 0:
        return
    var result: Dictionary = WorldRules.complete_food_quest(tribes[index], int(resources.get("food", 0)))
    if not bool(result["completed"]):
        _set_status("Для выполнения этого задания требуется 200 еды и подходящее племенное поручение.")
        return
    tribes[index] = result["tribe"]
    resources["food"] = result["food"]
    _set_status("Задание племени %s выполнено. Отношение +20." % str(tribes[index]["name"]))
    _refresh_hud()


func _on_court_feast() -> void:
    var result: Dictionary = WorldRules.court_feast(court_state, resources, player_respect)
    if not bool(result["accepted"]):
        _set_status("Для пира требуется 200 еды и 100 золота.")
        return
    court_state = result["court"]
    resources = result["resources"]
    player_respect = float(result["respect"])
    _set_status("Пир состоялся: влияние пяти групп двора +8, уважение +3.")
    _refresh_hud()


func _on_religion_blessing() -> void:
    var result: Dictionary = WorldRules.blessing(resources, 0.0)
    if not bool(result["accepted"]):
        _set_status("Для благословения требуется 50 золота.")
        return
    resources = result["resources"]
    for index in range(units.size()):
        if not bool(units[index].get("enemy", true)) and float(units[index].get("hp", 0.0)) > 0.0:
            units[index]["morale"] = minf(100.0, float(units[index].get("morale", 100.0)) + 10.0)
    blessing_timer = 40.0
    _set_status("Благословение: мораль всех ваших отрядов повышена на 10. Потрачено 50 золота.")
    _refresh_hud()


func _set_status(message: String) -> void:
    if is_instance_valid(status_label):
        status_label.text = message
    event_log.append(message)
    while event_log.size() > 8:
        event_log.pop_front()
    if is_instance_valid(event_log_label):
        event_log_label.text = "\n".join(event_log)


func _spawn(kind: String, position: Vector2, enemy: bool) -> void:
    if not defs.has(kind):
        push_warning("Неизвестный тип юнита: " + kind)
        return
    var data: Dictionary = defs[kind]
    var unit_id := next_unit_id
    next_unit_id += 1
    var is_commander := not enemy and kind == "jigit" and commander_unit_id < 0
    if is_commander:
        commander_unit_id = unit_id
    units.append({
        "id": unit_id,
        "kind": kind,
        "unit_name": str(data.get("name", kind)),
        "pos": _world_clamp(position),
        "hp": float(data.get("hp", 50)),
        "max_hp": float(data.get("hp", 50)),
        "base_max_hp": float(data.get("hp", 50)),
        "attack": float(data.get("ranged_attack", data.get("attack", 5))) if kind == "archer" else float(data.get("attack", 5)),
        "speed": float(data.get("speed", 80)),
        "armor": float(data.get("armor", 0)),
        "morale": 100.0,
        "morale_update_timer": 0.0,
        "commander": is_commander,
        "morale_seen_events": [],
        "morale_seen_leader_events": [],
        "morale_fleeing": false,
        "morale_flee_timer": 0.0,
        "range": float(data.get("range", 30)),
        "enemy": enemy,
        "cooldown": randf_range(0.0, 0.5),
        "order": "idle",
        "target": Vector2.ZERO,
        "gather_node": -1,
        "gather_timer": 0.0,
        "last_move_pos": position,
        "stuck_timer": 0.0,
        "charge_meter": 0.0,
        "charge_cooldown": 0.0,
        "reserve": false,
        "combat_target_index": -1,
        "target_scan_timer": 0.0,
        "target_scan_ready": false,
        "ambush_timer": 0.0,
        "sick": false,
        "sick_timer": 0.0,
        "disease_exposure_timer": 0.0,
        "night_march": kind in ["jigit", "batyr", "tribal_rider", "horse_archer", "camel_rider"],
        "fatigue": 0.0,
        "kills": 0,
        "xp_level": 0,
        "anim_state": "idle",
        "hit_flash": 0.0,
        "attack_anim_timer": 0.0
    })
    if FogRules.feature_enabled(world_features):
        _refresh_fog_visibility()
    if not enemy:
        population += 1


func _can_train_unit(kind: String) -> bool:
    if not bool(world_features.get("horses", false)):
        return true
    if not HorsesRules.can_recruit_cavalry(kind, int(resources.get("horses", 0))):
        _set_status("Нужна лошадь для конницы.")
        return false
    return true


func _spend_unit_horses(kind: String) -> bool:
    if not bool(world_features.get("horses", false)):
        return true
    var result: Dictionary = HorsesRules.spend_on_recruit(kind, int(resources.get("horses", 0)))
    if not bool(result.get("accepted", false)):
        return false
    resources["horses"] = int(result["horses"])
    return true


func _update_pastures(delta: float) -> void:
    if not bool(world_features.get("horses", false)):
        return
    # The starting Kyrgyz steppe contains usable pasture.
    var tick: Dictionary = HorsesRules.pasture_tick(pasture_timer, delta, true)
    pasture_timer = float(tick["timer"])
    if int(tick.get("produced", 0)) > 0:
        resources["horses"] = int(resources.get("horses", 0)) + int(tick["produced"])
        _refresh_hud()


func _refresh_fog_visibility() -> void:
    fog_visibility_initialized = true
    _player_vision_observers.clear()
    _visible_enemy_ids.clear()
    for unit in units:
        if not bool(unit.get("enemy", false)) and float(unit.get("hp", 0.0)) > 0.0:
            _player_vision_observers.append(unit)
    if not FogRules.feature_enabled(world_features):
        for unit in units:
            if bool(unit.get("enemy", false)) and float(unit.get("hp", 0.0)) > 0.0:
                _visible_enemy_ids[int(unit.get("id", -1))] = true
        for building in buildings:
            if bool(building.get("enemy", false)):
                _known_enemy_building_ids[int(building.get("id", -1))] = true
        return
    for unit in units:
        if not bool(unit.get("enemy", false)) or float(unit.get("hp", 0.0)) <= 0.0:
            continue
        if FogRules.any_observer_sees(_player_vision_observers, Vector2(unit.get("pos", Vector2.ZERO))):
            _visible_enemy_ids[int(unit.get("id", -1))] = true
    for building in buildings:
        if bool(building.get("enemy", false)) and _is_position_visible_to_player(Vector2(building.get("pos", Vector2.ZERO))):
            _known_enemy_building_ids[int(building.get("id", -1))] = true


func _is_position_visible_to_player(position: Vector2) -> bool:
    if not FogRules.feature_enabled(world_features):
        return true
    return FogRules.any_observer_sees(_player_vision_observers, position)


func _hire(kind: String) -> void:
    if game_over or not defs.has(kind):
        return
    var data: Dictionary = defs[kind]
    var cost: Array = data.get("cost", [0, 0, 0])
    if population + recruitment_queue.size() >= population_limit:
        _set_status("Достигнут предел населения. Построй дом.")
        return
    if kind == "peasant" and not _has_building("aul"):
        _set_status("Для найма крестьян нужен действующий аил.")
        return
    if kind in ["spear", "archer"] and not _has_building("barracks"):
        _set_status("Для копейщиков и лучников сначала построй казарму.")
        return
    if kind in ["jigit", "batyr"] and not _has_building("stable"):
        _set_status("Для конницы сначала построй конюшню.")
        return
    if kind == "ram" and not _has_building("barracks"):
        _set_status("Для осадного тарана сначала построй казарму.")
        return
    if not _can_train_unit(kind):
        return
    if resources["food"] < cost[0] or resources["wood"] < cost[1] or resources["gold"] < cost[2]:
        _set_status("Не хватает ресурсов для найма: " + str(data.get("name", kind)))
        return

    resources["food"] -= cost[0]
    resources["wood"] -= cost[1]
    resources["gold"] -= cost[2]
    if not _spend_unit_horses(kind):
        resources["food"] += cost[0]
        resources["wood"] += cost[1]
        resources["gold"] += cost[2]
        _set_status("Нужна лошадь для конницы.")
        return
    var training_time := float(data.get("train_time", 8.0))
    recruitment_queue.append({"kind": kind, "remaining": training_time})
    _set_status("Начато обучение: %s (%d сек.)" % [str(data.get("name", kind)), int(training_time)])
    _refresh_hud()
    queue_redraw()


func _process_recruitment(delta: float) -> void:
    if recruitment_queue.is_empty():
        return
    var recruitment_speed := WorldRules.court_recruitment_multiplier(court_state)
    recruitment_queue[0]["remaining"] = maxf(0.0, float(recruitment_queue[0]["remaining"]) - maxf(0.0, delta) * recruitment_speed)
    if float(recruitment_queue[0]["remaining"]) > 0.0:
        return
    var kind := str(recruitment_queue[0]["kind"])
    recruitment_queue.pop_front()
    var data: Dictionary = defs.get(kind, {})
    _spawn(kind, Vector2(560 + randf_range(-45, 45), 3000 + randf_range(-45, 45)), false)
    _set_status("Готов: " + str(data.get("name", kind)))


func _process_enemy_recruitment(delta: float) -> void:
    if enemy_recruitment_queue.is_empty() or not _has_completed_enemy_building("barracks"):
        return
    enemy_recruitment_queue[0]["remaining"] = maxf(0.0, float(enemy_recruitment_queue[0]["remaining"]) - maxf(0.0, delta))
    if float(enemy_recruitment_queue[0]["remaining"]) > 0.0:
        return
    var kind := str(enemy_recruitment_queue[0]["kind"])
    enemy_recruitment_queue.pop_front()
    _spawn(kind, Vector2(3500 + randf_range(-50, 50), 1000 + randf_range(-70, 70)), true)
    if kind != "spear" and _enemy_frontline_count() >= _enemy_reserve_deploy_threshold():
        units[units.size() - 1]["reserve"] = true


func _begin_repair_nearest() -> void:
    # Assign selected peasants to repair the nearest damaged friendly building.
    if game_over or selected.is_empty():
        _set_status("Выбери крестьянина для ремонта.")
        return
    var target_index := -1
    var best_dist := INF
    var ref_pos := Vector2(units[selected[0]]["pos"]) if selected[0] < units.size() else START_POSITION
    for i in range(buildings.size()):
        var b: Dictionary = buildings[i]
        if bool(b.get("enemy", true)):
            continue
        if not BuildingEconomy.can_repair(b):
            continue
        var d := Vector2(b["pos"]).distance_to(ref_pos)
        if d < best_dist:
            best_dist = d
            target_index = i
    if target_index < 0:
        _set_status("Нет повреждённых зданий для ремонта.")
        return
    var building: Dictionary = buildings[target_index]
    var cost := BuildingEconomy.repair_wood_cost(building, building_defs)
    if int(resources.get("wood", 0)) < cost:
        _set_status("Нужно %d дерева для ремонта." % cost)
        return
    resources["wood"] = int(resources.get("wood", 0)) - cost
    var assigned := 0
    for index in selected:
        if index < 0 or index >= units.size():
            continue
        if bool(units[index]["enemy"]) or str(units[index]["kind"]) != "peasant":
            continue
        units[index]["order"] = "repair"
        units[index]["target"] = building["pos"]
        units[index]["repair_id"] = int(building["id"])
        assigned += 1
    if assigned == 0:
        resources["wood"] = int(resources.get("wood", 0)) + cost
        _set_status("Строить и чинить могут только крестьяне.")
        return
    _set_status("Крестьяне чинят: %s (−%d дерева)" % [str(building.get("name", "здание")), cost])
    _refresh_hud()
    queue_redraw()


func _begin_build(kind: String) -> void:
    if game_over or selected.is_empty():
        _set_status("Выбери крестьянина, затем здание.")
        return
    var has_builder := false
    for index in selected:
        if index >= 0 and index < units.size() and not bool(units[index]["enemy"]) and str(units[index]["kind"]) == "peasant":
            has_builder = true
            break
    if not has_builder:
        _set_status("Строить могут только крестьяне.")
        return
    building_placement_kind = kind
    pending_order = "build"
    _set_status("Выбрано здание: %s. Нажми на свободное место рядом с аилом." % str(building_defs.get(kind, {}).get("name", kind)))
    queue_redraw()


func _create_initial_buildings() -> void:
    buildings.clear()
    _add_building("aul", Vector2(560, 2920), false, true)
    _add_building("barracks", Vector2(3370, 900), true, true)
    _add_building("palace", Vector2(3500, 900), true, true)

    # Bukhara's defensive ring: four northern sections, three on each flank,
    # and two southern sections leaving a deliberate central gate passage.
    for wall_x in [3320.0, 3440.0, 3560.0, 3680.0]:
        _add_building("wall", Vector2(wall_x, 650.0), true, true)
    for wall_y in [770.0, 890.0, 1010.0]:
        _add_building("wall", Vector2(3200.0, wall_y), true, true, PI * 0.5)
        _add_building("wall", Vector2(3800.0, wall_y), true, true, PI * 0.5)
    for wall_x in [3320.0, 3680.0]:
        _add_building("wall", Vector2(wall_x, 1150.0), true, true)


func _add_building(kind: String, position: Vector2, enemy: bool, completed: bool = false, rotation: float = 0.0) -> int:
    var data: Dictionary = building_defs.get(kind, {})
    if data.is_empty():
        return -1
    var building_id := next_building_id
    next_building_id += 1
    var hp := float(data.get("hp", 300))
    buildings.append({
        "id": building_id, "kind": kind, "name": str(data.get("name", kind)),
        "pos": _world_clamp(position), "hp": hp, "max_hp": hp,
        "enemy": enemy, "completed": completed,
        "progress": 1.0 if completed else 0.0,
        "build_time": float(data.get("build_time", 18.0)), "builder_id": -1,
        "defense_cooldown": 0.0, "rotation": rotation
    })
    if kind == "palace":
        palace_id = building_id
    return building_id


func _has_building(kind: String) -> bool:
    for building in buildings:
        if str(building["kind"]) == kind and bool(building["completed"]) and not bool(building["enemy"]) and float(building["hp"]) > 0.0:
            return true
    return false


func _building_at(position: Vector2, radius: float = 58.0) -> int:
    var best_index := -1
    var best_distance := radius
    for i in range(buildings.size()):
        var distance := Vector2(buildings[i]["pos"]).distance_to(position)
        if distance <= best_distance:
            best_distance = distance
            best_index = i
    return best_index


func _place_building(position: Vector2) -> void:
    if building_placement_kind == "" or selected.is_empty():
        return
    var kind := building_placement_kind
    var data: Dictionary = building_defs.get(kind, {})
    var cost: Array = data.get("cost", [0, 0, 0])
    var building_cost_multiplier := WorldRules.court_building_cost_multiplier(court_state)
    cost = [ceili(float(cost[0]) * building_cost_multiplier), ceili(float(cost[1]) * building_cost_multiplier), ceili(float(cost[2]) * building_cost_multiplier)]
    if resources["food"] < int(cost[0]) or resources["wood"] < int(cost[1]) or resources["gold"] < int(cost[2]):
        _set_status("Недостаточно ресурсов для строительства.")
        return
    if position.x > 1650.0 or position.distance_to(Vector2(560, 2920)) > 1050.0:
        _set_status("Строить можно только на своей территории рядом с аилом.")
        return
    for building in buildings:
        if Vector2(building["pos"]).distance_to(position) < 115.0:
            _set_status("Это место занято другим зданием.")
            return
    var builder_index := -1
    var nearest := INF
    for index in selected:
        if index < 0 or index >= units.size() or bool(units[index]["enemy"]) or str(units[index]["kind"]) != "peasant":
            continue
        var distance := Vector2(units[index]["pos"]).distance_to(position)
        if distance < nearest:
            nearest = distance
            builder_index = index
    if builder_index < 0:
        _set_status("Выбранный крестьянин не найден.")
        return
    resources["food"] -= int(cost[0])
    resources["wood"] -= int(cost[1])
    resources["gold"] -= int(cost[2])
    var id := _add_building(kind, position, false, false)
    units[builder_index]["order"] = "build"
    units[builder_index]["target"] = position
    units[builder_index]["build_id"] = id
    building_placement_kind = ""
    pending_order = "move"
    _set_status("Крестьянин строит: " + str(data.get("name", kind)))
    _refresh_hud()
    queue_redraw()


func _update_construction(delta: float) -> void:
    for i in range(buildings.size()):
        var building: Dictionary = buildings[i]
        if bool(building["completed"]):
            continue
        if float(building["hp"]) <= 0.0:
            for dead_builder_index in range(units.size()):
                if int(units[dead_builder_index].get("build_id", -1)) == int(building["id"]):
                    units[dead_builder_index]["order"] = "idle"
                    units[dead_builder_index].erase("build_id")
            continue
        var builder_index := -1
        for j in range(units.size()):
            if int(units[j].get("build_id", -1)) == int(building["id"]) and float(units[j]["hp"]) > 0.0:
                builder_index = j
                break
        if builder_index < 0:
            continue
        var builder: Dictionary = units[builder_index]
        if Vector2(builder["pos"]).distance_to(Vector2(building["pos"])) > 42.0:
            builder["pos"] = _move_with_terrain(Vector2(builder["pos"]), Vector2(building["pos"]), float(builder["speed"]), delta, str(builder["kind"]), bool(builder["enemy"]))
            units[builder_index] = builder
        else:
            var construction_time := maxf(1.0, float(building.get("build_time", 18.0)))
            building["progress"] = minf(1.0, float(building["progress"]) + delta / construction_time)
            building["hp"] = maxf(1.0, float(building["max_hp"]) * float(building["progress"]))
            if float(building["progress"]) >= 1.0:
                building["completed"] = true
                builder["order"] = "idle"
                builder.erase("build_id")
                units[builder_index] = builder
                if str(building["kind"]) == "house" and not bool(building["enemy"]):
                    population_limit += 10
                if str(building["kind"]) == "smithy" and not bool(building["enemy"]):
                    player_upgrades["steel_tips"] = true
                if not bool(building["enemy"]):
                    _set_status("Построено: " + str(building["name"]))
        buildings[i] = building
    _update_building_repairs(delta)


func _update_building_repairs(delta: float) -> void:
    # Peasants with order "repair" restore HP on damaged completed friendly buildings.
    for i in range(buildings.size()):
        var building: Dictionary = buildings[i]
        if not BuildingEconomy.can_repair(building):
            continue
        if bool(building.get("enemy", true)):
            continue
        var worker_index := -1
        for j in range(units.size()):
            var u: Dictionary = units[j]
            if bool(u.get("enemy", false)) or str(u.get("kind", "")) != "peasant":
                continue
            if str(u.get("order", "")) != "repair":
                continue
            if int(u.get("repair_id", -1)) != int(building.get("id", -1)):
                continue
            if float(u.get("hp", 0.0)) <= 0.0:
                continue
            worker_index = j
            break
        if worker_index < 0:
            continue
        var worker: Dictionary = units[worker_index]
        if Vector2(worker["pos"]).distance_to(Vector2(building["pos"])) > 48.0:
            worker["pos"] = _move_with_terrain(Vector2(worker["pos"]), Vector2(building["pos"]), float(worker["speed"]), delta, str(worker["kind"]), false)
            units[worker_index] = worker
            continue
        var before_hp := float(building.get("hp", 0.0))
        building = BuildingEconomy.apply_repair(building, delta, true)
        buildings[i] = building
        if float(building["hp"]) >= float(building["max_hp"]) - 0.01:
            worker["order"] = "idle"
            worker.erase("repair_id")
            units[worker_index] = worker
            _set_status("Отремонтировано: " + str(building.get("name", "здание")))


func _save_game() -> void:
    if game_over:
        _set_status("Нельзя сохранять завершённое сражение.")
        return
    var snapshot: Dictionary = {
        "version": BATTLE_SAVE_VERSION,
        "game_time": game_time,
        "units": units.duplicate(true),
        "buildings": buildings.duplicate(true),
        "resource_nodes": resource_nodes.duplicate(true),
        "projectiles": projectiles.duplicate(true),
        "resources": resources.duplicate(true),
        "enemy_resources": enemy_resources.duplicate(true),
        "recruitment_queue": recruitment_queue.duplicate(true),
        "enemy_recruitment_queue": enemy_recruitment_queue.duplicate(true),
        "population": population,
        "population_limit": population_limit,
        "next_unit_id": next_unit_id,
        "next_building_id": next_building_id,
        "palace_id": palace_id,
        "commander_unit_id": commander_unit_id,
        "city_state": city_state.duplicate(true),
        "tribes": tribes.duplicate(true),
        "nations": nations.duplicate(true),
        "season_state": season_state.duplicate(true),
        "court_state": court_state.duplicate(true),
        "religion_state": religion_state.duplicate(true),
        "coalition_state": coalition_state.duplicate(true),
        "player_upgrades": player_upgrades.duplicate(true),
        "world_features": world_features.duplicate(true),
        "player_authority": player_authority,
        "player_prisoners": player_prisoners,
        "player_fame": player_fame,
        "player_epithet": player_epithet,
        "player_fear": player_fear,
        "player_respect": player_respect,
        "player_flanking_kills": player_flanking_kills,
        "campaign_truce_until": campaign_truce_until,
        "player_slaves": player_slaves,
        "slaves_on_mine": slaves_on_mine,
        "region_fertility": region_fertility,
        "irrigation_timer": irrigation_timer,
        "battle_captures": battle_captures,
        "cavalry_wins": cavalry_wins,
        "player_has_spy": player_has_spy,
        "hostage_nation_id": hostage_nation_id,
        "tribe_peace_seconds": tribe_peace_seconds,
        "tribes_destroyed_count": tribes_destroyed_count,
        "night_elapsed": night_elapsed,
        "pasture_timer": pasture_timer,
        "explored_regions": explored_regions.duplicate(true),
        "current_region_name": current_region_name,
        "camera_pos": camera_pos,
        "camera_zoom": camera_zoom,
        "city_loyalty_timer": city_loyalty_timer,
        "city_production_timer": city_production_timer,
        "city_production_remainders": city_production_remainders.duplicate(true),
        "city_rebellion_timer": city_rebellion_timer,
        "city_suppression_timer": city_suppression_timer,
        "city_cruelty_timer": city_cruelty_timer,
        "city_surrender_available": city_surrender_available,
        "field_victory_awarded": field_victory_awarded,
        "event_timer": event_timer,
        "pending_event": pending_event.duplicate(true),
        "recent_casualties": recent_casualties.duplicate(true),
        "leader_death_events": leader_death_events.duplicate(true),
        "next_morale_event_id": next_morale_event_id,
        "player_stance": player_stance,
        "enemy_stance": enemy_stance,
        "current_formation": current_formation,
        "control_groups": control_groups.duplicate(true),
        "event_log": event_log.duplicate(),
        "campaign_runtime": _campaign_runtime_snapshot()
    }
    var file := FileAccess.open(BATTLE_SAVE_PATH, FileAccess.WRITE)
    if file == null:
        _set_status("Не удалось открыть файл сохранения: %s" % error_string(FileAccess.get_open_error()))
        return
    file.store_var(snapshot)
    file.close()
    _set_status("Сохранение записано на устройство.")
    _refresh_hud()


func _campaign_runtime_snapshot() -> Dictionary:
    var runtime := get_node_or_null("CampaignRuntime")
    if runtime == null:
        return {}
    return {
        "state": runtime.get("state"),
        "progression": runtime.get("progression"),
        "seen_enemies": runtime.get("seen_enemies"),
        "defeated_enemies": runtime.get("defeated_enemies"),
        "completed_caravans": runtime.get("completed_caravans"),
        "max_stockpile": runtime.get("max_stockpile"),
        "finale_wave_timer": runtime.get("finale_wave_timer"),
        "finale_wave_index": runtime.get("finale_wave_index"),
        "timer": runtime.get("timer"),
        "finished": runtime.get("finished")
    }


func _load_game() -> void:
    if not FileAccess.file_exists(BATTLE_SAVE_PATH):
        _set_status("Сохранение не найдено. Сначала сохрани игру.")
        return
    var file := FileAccess.open(BATTLE_SAVE_PATH, FileAccess.READ)
    if file == null:
        _set_status("Не удалось открыть сохранение.")
        return
    var loaded: Variant = file.get_var()
    file.close()
    if not loaded is Dictionary or int(loaded.get("version", -1)) != BATTLE_SAVE_VERSION:
        _set_status("Файл сохранения повреждён или имеет неподдерживаемую версию.")
        return
    var saved: Dictionary = loaded
    for property_name in [
        "units", "buildings", "resource_nodes", "projectiles",
        "recruitment_queue", "enemy_recruitment_queue", "tribes", "nations",
        "recent_casualties", "leader_death_events"
    ]:
        var value: Variant = saved.get(property_name, [])
        if not value is Array:
            _set_status("Сохранение повреждено: неверный массив %s." % property_name)
            return
        var restored: Array[Dictionary] = []
        for entry in value:
            if not entry is Dictionary:
                _set_status("Сохранение повреждено: неверная запись в %s." % property_name)
                return
            restored.append(entry)
        set(property_name, restored)
    for property_name in [
        "resources", "enemy_resources", "city_state", "season_state", "court_state",
        "religion_state", "coalition_state", "player_upgrades", "world_features",
        "explored_regions", "city_production_remainders", "pending_event", "control_groups"
    ]:
        var value: Variant = saved.get(property_name, {})
        if not value is Dictionary:
            _set_status("Сохранение повреждено: неверный словарь %s." % property_name)
            return
        set(property_name, value.duplicate(true))
    for property_name in [
        "game_time", "population", "population_limit", "next_unit_id", "next_building_id",
        "palace_id", "commander_unit_id", "player_authority", "player_prisoners",
        "player_fame", "player_fear", "player_respect", "player_flanking_kills", "campaign_truce_until", "player_slaves", "slaves_on_mine",
        "region_fertility", "irrigation_timer", "battle_captures", "cavalry_wins",
        "tribe_peace_seconds", "tribes_destroyed_count", "night_elapsed", "pasture_timer",
        "city_loyalty_timer", "city_production_timer", "city_rebellion_timer",
        "city_suppression_timer", "city_cruelty_timer", "event_timer",
        "next_morale_event_id", "camera_zoom"
    ]:
        if saved.has(property_name):
            set(property_name, saved[property_name])
    for property_name in [
        "player_epithet", "hostage_nation_id", "current_region_name",
        "player_stance", "enemy_stance", "current_formation"
    ]:
        if saved.has(property_name):
            set(property_name, str(saved[property_name]))
    for property_name in ["player_has_spy", "city_surrender_available", "field_victory_awarded"]:
        if saved.has(property_name):
            set(property_name, bool(saved[property_name]))
    if saved.get("camera_pos") is Vector2:
        camera_pos = saved["camera_pos"]
    event_log.clear()
    var saved_log: Variant = saved.get("event_log", [])
    if saved_log is Array:
        for line in saved_log:
            event_log.append(str(line))
    selected.clear()
    navigation_path_cache.clear()
    ai_timer = 0.0
    fog_refresh_timer = 0.0
    _refresh_siege_navigation()
    _refresh_fog_visibility()
    var runtime_data: Variant = saved.get("campaign_runtime", {})
    var runtime := get_node_or_null("CampaignRuntime")
    if runtime != null and runtime_data is Dictionary and not runtime_data.is_empty():
        for key in ["state", "progression", "seen_enemies", "defeated_enemies", "completed_caravans"]:
            if runtime_data.has(key):
                runtime.set(key, runtime_data[key].duplicate(true) if runtime_data[key] is Dictionary else runtime_data[key])
        if runtime_data.has("max_stockpile"):
            runtime.set("max_stockpile", int(runtime_data["max_stockpile"]))
        if runtime_data.has("finale_wave_timer"):
            runtime.set("finale_wave_timer", float(runtime_data["finale_wave_timer"]))
        if runtime_data.has("finale_wave_index"):
            runtime.set("finale_wave_index", int(runtime_data["finale_wave_index"]))
        if runtime_data.has("timer"):
            runtime.set("timer", float(runtime_data["timer"]))
        if runtime_data.has("finished"):
            runtime.set("finished", bool(runtime_data["finished"]))
        if runtime.has_method("_refresh_hud"):
            runtime.call("_refresh_hud")
    _clamp_camera()
    _refresh_hud()
    queue_redraw()
    _set_status("Сохранение загружено. Сражение восстановлено.")


func _action(action: String) -> void:
    if action == "save_game":
        _save_game()
        return
    if action == "load_game":
        _load_game()
        return
    if action == "restart":
        get_tree().reload_current_scene()
        return
    if action == "menu":
        get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")
        return
    if action == "select_all":
        selected.clear()
        for i in range(units.size()):
            if not bool(units[i]["enemy"]) and not bool(units[i].get("neutral", false)) and float(units[i]["hp"]) > 0.0 and str(units[i]["kind"]) != "peasant":
                selected.append(i)
        _set_status("Выбрана армия: %d боевых отрядов." % selected.size())
        _refresh_hud()
        queue_redraw()
        return
    if action == "select_workers":
        selected.clear()
        for i in range(units.size()):
            if not bool(units[i]["enemy"]) and float(units[i]["hp"]) > 0.0 and str(units[i]["kind"]) == "peasant":
                selected.append(i)
        _set_status("Выбраны крестьяне: %d. ПКМ по месторождению — добыча." % selected.size())
        _refresh_hud()
        queue_redraw()
        return
    if selected.is_empty():
        _set_status("Сначала выбери один или несколько своих отрядов.")
        return
    if action == "stop":
        for index in selected:
            if index >= 0 and index < units.size() and not bool(units[index].get("morale_fleeing", false)):
                units[index]["order"] = "idle"
                units[index]["target"] = units[index]["pos"]
                units[index]["combat_target_index"] = -1
                units[index]["target_scan_ready"] = false
                units[index]["target_scan_timer"] = 0.0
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


func _nearest_enemy_unit(world_position: Vector2, radius: float = 56.0) -> int:
    var best := -1
    var best_distance := radius
    for i in range(units.size()):
        var enemy_unit: Dictionary = units[i]
        if not bool(enemy_unit.get("enemy", false)) or bool(enemy_unit.get("neutral", false)):
            continue
        if float(enemy_unit.get("hp", 0.0)) <= 0.0:
            continue
        if FogRules.feature_enabled(world_features) and not _visible_enemy_ids.has(int(enemy_unit.get("id", -1))):
            if not _is_position_visible_to_player(Vector2(enemy_unit.get("pos", Vector2.ZERO))):
                continue
        var distance := Vector2(enemy_unit.get("pos", Vector2.ZERO)).distance_to(world_position)
        if distance < best_distance:
            best_distance = distance
            best = i
    return best


func _selection_is_mostly_peasants() -> bool:
    if selected.is_empty():
        return false
    var peasants := 0
    for index in selected:
        if index >= 0 and index < units.size() and str(units[index].get("kind", "")) == "peasant":
            peasants += 1
    return peasants * 2 >= selected.size()


func _order_mode_label() -> String:
    match pending_order:
        "attack_move": return "АТАКА-МАРШ"
        "gather": return "СБОР"
        "build": return "СТРОЙКА"
        _: return "ДВИЖЕНИЕ"


func _issue_order_at(world_position: Vector2) -> void:
    if selected.is_empty():
        return
    var destination := _world_clamp(world_position)
    var clicked_building := _building_at(destination, 90.0)
    if clicked_building >= 0 and bool(buildings[clicked_building]["enemy"]) and float(buildings[clicked_building]["hp"]) > 0.0:
        var target_id := int(buildings[clicked_building]["id"])
        var attackers := 0
        for index in selected:
            if index < 0 or index >= units.size() or bool(units[index]["enemy"]) or str(units[index]["kind"]) == "peasant":
                continue
            units[index]["order"] = "attack_building"
            units[index]["target_building_id"] = target_id
            units[index]["combat_target_index"] = -1
            units[index]["target_scan_ready"] = false
            units[index]["target_scan_timer"] = 0.0
            attackers += 1
        if attackers > 0:
            _set_status("Приказ: атаковать " + str(buildings[clicked_building]["name"]))
        else:
            _set_status("Здание атакуют только боевые отряды.")
        _refresh_hud()
        queue_redraw()
        return
    var enemy_index := _nearest_enemy_unit(destination, 64.0)
    if enemy_index >= 0 and pending_order in ["move", "attack_move"]:
        var focused := 0
        for index in selected:
            if index < 0 or index >= units.size() or bool(units[index].get("enemy", false)) or str(units[index].get("kind", "")) == "peasant":
                continue
            if bool(units[index].get("morale_fleeing", false)):
                continue
            units[index]["order"] = "attack_move"
            units[index]["combat_target_index"] = enemy_index
            units[index]["target_scan_ready"] = true
            units[index]["target_scan_timer"] = 0.0
            units[index]["target"] = units[enemy_index]["pos"]
            units[index].erase("target_building_id")
            focused += 1
        if focused > 0:
            _set_status("Приказ: сосредоточить огонь на %s (%d отр.)." % [str(units[enemy_index].get("unit_name", "враг")), focused])
            _refresh_hud()
            queue_redraw()
            return

    if pending_order == "build":
        _place_building(destination)
        return
    if pending_order == "gather" or _selection_is_mostly_peasants():
        var node_index := _nearest_resource_node(destination, 120.0)
        if node_index >= 0:
            var assigned := 0
            for index in selected:
                if index < 0 or index >= units.size():
                    continue
                if bool(units[index].get("enemy", false)) or str(units[index].get("kind", "")) != "peasant":
                    continue
                units[index]["order"] = "gather"
                units[index]["combat_target_index"] = -1
                units[index]["target_scan_ready"] = false
                units[index]["target_scan_timer"] = 0.0
                units[index]["gather_node"] = node_index
                units[index]["gather_timer"] = 0.0
                units[index]["target"] = resource_nodes[node_index]["pos"]
                assigned += 1
            if assigned > 0:
                _set_status("Добыча: %s (%d крест.)." % [_resource_name(str(resource_nodes[node_index]["type"])), assigned])
                _refresh_hud()
                queue_redraw()
                return
            if pending_order == "gather":
                _set_status("Добывать могут только крестьяне. Нажми «Рабочие».")
                return
        elif pending_order == "gather":
            _set_status("Рядом нет месторождения. Укажи еду, дерево или золото на карте.")
            return
    if pending_order == "gather":
        _set_status("Рядом нет месторождения. Укажи ресурс или сбрось режим через Esc.")
        return
    var order_name := pending_order if pending_order in ["move", "attack_move"] else "move"
    var count := selected.size()
    for slot in range(count):
        var index := selected[slot]
        if index < 0 or index >= units.size() or bool(units[index].get("morale_fleeing", false)):
            continue
        var unit_formation := current_formation
        var unit_kind := str(units[index]["kind"])
        if unit_formation == "wedge" and not _is_cavalry(unit_kind):
            unit_formation = "line"
        elif unit_formation == "square" and unit_kind != "spear":
            unit_formation = "line"
        var offset := _formation_offset(slot, count, 42.0, unit_formation)
        units[index]["target"] = _world_clamp(destination + offset)
        units[index]["order"] = order_name
        units[index]["combat_target_index"] = -1
        units[index]["target_scan_ready"] = false
        units[index]["target_scan_timer"] = 0.0
        units[index].erase("target_building_id")
    _set_status("Приказ «%s» (%d отр.) · режим: %s" % [("атака-марш" if order_name == "attack_move" else "движение"), count, _order_mode_label()])
    _refresh_hud()
    queue_redraw()


func _formation_offset(slot: int, count: int, spacing: float = 42.0, formation: String = "") -> Vector2:
    if count <= 1:
        return Vector2.ZERO
    var selected_formation := current_formation if formation.is_empty() else formation
    return CombatRules.formation_slot_offset(selected_formation, slot, count, spacing)


func _friendly_unit_near(position: Vector2, radius: float) -> bool:
    for unit in units:
        if bool(unit["enemy"]) or float(unit["hp"]) <= 0.0:
            continue
        if Vector2(unit["pos"]).distance_to(position) <= radius:
            return true
    return false


func _handle_tap(world_position: Vector2, add_to_selection: bool = false) -> void:
    var nearest := -1
    var nearest_distance := 46.0
    for i in range(units.size()):
        if units[i]["enemy"] or bool(units[i].get("neutral", false)) or units[i]["hp"] <= 0:
            continue
        var distance: float = units[i]["pos"].distance_to(world_position)
        if distance < nearest_distance:
            nearest_distance = distance
            nearest = i

    if nearest >= 0:
        if not add_to_selection:
            selected.clear()
        if not selected.has(nearest):
            selected.append(nearest)
        _set_status("Выбран: " + str(units[nearest]["unit_name"]) + ". Выбери приказ.")
        _refresh_hud()
        queue_redraw()
    elif not selected.is_empty():
        _issue_order_at(world_position)


func _select_rectangle(start: Vector2, finish: Vector2, add_to_selection: bool = false) -> void:
    if not add_to_selection:
        selected.clear()
    var area := Rect2(start, finish - start).abs()
    for i in range(units.size()):
        if units[i]["enemy"] or bool(units[i].get("neutral", false)) or units[i]["hp"] <= 0:
            continue
        if area.has_point(units[i]["pos"]) and not selected.has(i):
            selected.append(i)
    _set_status("Выбрано отрядов: %d" % selected.size())
    _refresh_hud()
    queue_redraw()


func _handle_control_group_key(keycode: int, save_group: bool) -> void:
    if keycode < KEY_1 or keycode > KEY_9:
        return
    var group_number := keycode - KEY_1 + 1
    if save_group:
        var unit_ids: Array[int] = []
        for index in selected:
            if index >= 0 and index < units.size() and not bool(units[index]["enemy"]) and float(units[index]["hp"]) > 0.0:
                unit_ids.append(int(units[index]["id"]))
        if unit_ids.is_empty():
            _set_status("Выбери свои отряды перед сохранением группы %d." % group_number)
            return
        control_groups[group_number] = unit_ids
        _set_status("Группа %d сохранена: %d отрядов." % [group_number, unit_ids.size()])
    else:
        var saved_ids: Array = control_groups.get(group_number, [])
        selected.clear()
        for i in range(units.size()):
            if not bool(units[i]["enemy"]) and float(units[i]["hp"]) > 0.0 and saved_ids.has(int(units[i]["id"])):
                selected.append(i)
        _set_status("Выбрана группа %d: %d отрядов." % [group_number, selected.size()])
    _refresh_hud()
    queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
    if game_over:
        return
    if event is InputEventMouseMotion:
        mouse_edge_scroll_enabled = true
        if camera_dragging:
            camera_pos -= event.relative / camera_zoom
            _clamp_camera()
            queue_redraw()

    if event is InputEventMouseButton:
        if event.button_index == MOUSE_BUTTON_MIDDLE and event.pressed:
            camera_dragging = true
        elif event.button_index == MOUSE_BUTTON_MIDDLE and not event.pressed:
            camera_dragging = false
        elif event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
            mouse_dragging = true
            mouse_drag_screen_start = event.position
            mouse_drag_start = _screen_to_world(event.position)
        elif event.button_index == MOUSE_BUTTON_LEFT and not event.pressed and mouse_dragging:
            var finish := _screen_to_world(event.position)
            if mouse_drag_screen_start.distance_to(event.position) > 14.0:
                _select_rectangle(mouse_drag_start, finish, event.shift_pressed)
            else:
                _handle_tap(finish, event.shift_pressed)
            mouse_dragging = false
        elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
            if event.double_click:
                pending_order = "attack_move"
                _issue_order_at(_screen_to_world(event.position))
                pending_order = "move"
            else:
                _issue_order_at(_screen_to_world(event.position))
        elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
            _set_camera_zoom(camera_zoom * 1.12, event.position)
        elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
            _set_camera_zoom(camera_zoom / 1.12, event.position)

    elif event is InputEventScreenTouch:
        if event.pressed:
            touch_points[event.index] = event.position
            if touch_points.size() >= 2:
                var touch_ids: Array = touch_points.keys()
                var first_touch: Vector2 = touch_points[touch_ids[0]]
                var second_touch: Vector2 = touch_points[touch_ids[1]]
                pinch_start_distance = maxf(1.0, first_touch.distance_to(second_touch))
                pinch_start_zoom = camera_zoom
                pinch_start_midpoint = (first_touch + second_touch) * 0.5
                touch_active = false
                touch_selecting = false
                touch_moved = true
            else:
                active_touch_index = event.index
                touch_active = true
                touch_moved = false
                touch_screen_start = event.position
                touch_screen_current = event.position
                touch_world_start = _screen_to_world(event.position)
                touch_selecting = _friendly_unit_near(touch_world_start, 46.0)
        else:
            var was_pinching := pinch_start_distance > 0.0
            touch_points.erase(event.index)
            if was_pinching:
                if touch_points.size() < 2:
                    pinch_start_distance = 0.0
                touch_active = false
                touch_selecting = false
            elif touch_active and event.index == active_touch_index:
                var finish := _screen_to_world(event.position)
                if touch_selecting and touch_moved:
                    _select_rectangle(touch_world_start, finish)
                elif not touch_moved:
                    _handle_tap(finish)
                touch_active = false
                touch_selecting = false
            queue_redraw()

    elif event is InputEventScreenDrag:
        touch_points[event.index] = event.position
        if touch_points.size() >= 2:
            var touch_ids: Array = touch_points.keys()
            var first_touch: Vector2 = touch_points[touch_ids[0]]
            var second_touch: Vector2 = touch_points[touch_ids[1]]
            var current_distance := first_touch.distance_to(second_touch)
            var current_midpoint := (first_touch + second_touch) * 0.5
            if pinch_start_distance > 0.0:
                var pinch_zoom := pinch_start_zoom * current_distance / pinch_start_distance
                var world_anchor := _screen_to_world(pinch_start_midpoint)
                camera_zoom = clampf(pinch_zoom, CAMERA_MIN_ZOOM, CAMERA_MAX_ZOOM)
                camera_pos = world_anchor - (current_midpoint - get_viewport_rect().size * 0.5) / camera_zoom
                _clamp_camera()
                queue_redraw()
        elif touch_active and event.index == active_touch_index:
            touch_screen_current = event.position
            if event.position.distance_to(touch_screen_start) > 10.0:
                touch_moved = true
            if touch_selecting:
                queue_redraw()
            else:
                camera_pos -= event.relative / camera_zoom
                _clamp_camera()
                queue_redraw()

    elif event is InputEventKey and event.pressed and not event.echo:
        if event.keycode >= KEY_1 and event.keycode <= KEY_9:
            _handle_control_group_key(event.keycode, event.ctrl_pressed)
            return
        if event.keycode == KEY_A:
            if not selected.is_empty():
                pending_order = "attack_move"
                _set_status("Атака-марш: укажи точку или врага.")
                _refresh_hud()
            return
        if event.keycode == KEY_G:
            pending_order = "gather"
            _set_status("Сбор: выбери рабочих и укажи ресурс.")
            _refresh_hud()
            return
        if event.keycode == KEY_H:
            _action("select_workers")
            return
        if event.keycode == KEY_SPACE or event.keycode == KEY_F:
            if selected.is_empty():
                _set_status("Нет выбранных отрядов для остановки.")
            else:
                _action("stop")
            return
        if event.keycode == KEY_HOME:
            _reset_camera()
            return
        if event.keycode == KEY_ESCAPE:
            if pending_order != "move":
                pending_order = "move"
                _set_status("Режим приказа сброшен.")
            else:
                selected.clear()
                _set_status("Выбор снят.")
            _refresh_hud()
            queue_redraw()
            return
        _clamp_camera()
        queue_redraw()


func _process_mouse_edge_scroll(delta: float) -> void:
    var direction := Vector2.ZERO
    # Keyboard camera movement works on desktop and Android keyboards.
    if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
        direction.y -= 1.0
    if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
        direction.y += 1.0
    if Input.is_key_pressed(KEY_LEFT) or (Input.is_key_pressed(KEY_A) and selected.is_empty()):
        direction.x -= 1.0
    if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
        direction.x += 1.0
    var display_name := DisplayServer.get_name()
    if mouse_edge_scroll_enabled and display_name in ["windows", "macos", "x11", "wayland"]:
        var mouse_position := get_viewport().get_mouse_position()
        var viewport_size := get_viewport_rect().size
        var edge_margin := 18.0
        if mouse_position.x <= edge_margin:
            direction.x -= 1.0
        elif mouse_position.x >= viewport_size.x - edge_margin:
            direction.x += 1.0
        if mouse_position.y <= edge_margin:
            direction.y -= 1.0
        elif mouse_position.y >= viewport_size.y - edge_margin:
            direction.y += 1.0
    if direction.length_squared() > 0.0:
        camera_pos += direction.normalized() * (560.0 / camera_zoom) * delta
        _clamp_camera()
        queue_redraw()


func _update_ambush_and_disease(delta: float) -> void:
    var ambush_on := AmbushRules.feature_enabled(world_features)
    var disease_on := DiseaseRules.feature_enabled(world_features)
    if not ambush_on and not disease_on:
        return

    var do_disease_check := false
    if disease_on:
        _disease_check_timer += delta
        if _disease_check_timer >= DiseaseRules.CHECK_INTERVAL:
            _disease_check_timer = 0.0
            do_disease_check = true

    var food_low := int(resources.get("food", 0)) < 80
    for i in range(units.size()):
        var unit: Dictionary = units[i]
        if float(unit.get("hp", 0.0)) <= 0.0:
            continue

        if disease_on and bool(unit.get("sick", false)):
            unit = DiseaseRules.tick_sickness(unit, delta)

        if ambush_on:
            var order := str(unit.get("order", "idle"))
            var moving := order in ["move", "attack_move", "retreat", "gather", "build", "repair", "attack_building"]
            var pos: Vector2 = unit.get("pos", Vector2.ZERO)
            var on_ambush_terrain := _is_mountain(pos) or (pos.x >= 1800.0 and pos.x <= 2100.0)
            unit["ambush_timer"] = AmbushRules.update_hidden_timer(float(unit.get("ambush_timer", 0.0)), moving, on_ambush_terrain, delta)

        if disease_on and do_disease_check and food_low and not bool(unit.get("sick", false)):
            var disease_pos: Vector2 = unit.get("pos", Vector2.ZERO)
            var nearby := 0
            for other in units:
                if float(other.get("hp", 0.0)) <= 0.0:
                    continue
                if Vector2(other.get("pos", Vector2.ZERO)).distance_to(disease_pos) <= DiseaseRules.CLUSTER_RADIUS:
                    nearby += 1
            if nearby >= DiseaseRules.CLUSTER_UNITS:
                var exposure := float(unit.get("disease_exposure_timer", 0.0)) + DiseaseRules.CHECK_INTERVAL
                unit["disease_exposure_timer"] = exposure
                if DiseaseRules.cluster_risk(nearby, exposure, true) and DiseaseRules.infection_roll(randf()):
                    unit = DiseaseRules.apply_sickness(unit)
                    unit["disease_exposure_timer"] = 0.0
            else:
                unit["disease_exposure_timer"] = 0.0

        units[i] = unit


func _update_coalition_ai(delta: float) -> void:
    if not CoalitionRules.feature_enabled(world_features):
        return
    coalition_state = CoalitionRules.tick(coalition_state, delta)
    if bool(coalition_state.get("active", false)):
        if CoalitionRules.is_attack_due(coalition_state):
            var member_names := ", ".join(coalition_state.get("members", []))
            _set_status("Коалиция начинает совместный поход: %s" % member_names)
            for i in range(4):
                _spawn("tribal_rider", Vector2(3450.0 + float(i) * 28.0, 1000.0 + float(i % 2) * 35.0), true)
                var raider_index := units.size() - 1
                units[raider_index]["order"] = "attack_move"
                units[raider_index]["target"] = START_POSITION
                units[raider_index]["tribe_raider"] = true
                units[raider_index]["coalition_raider"] = true
            coalition_state["attack_in"] = 90.0
        return

    tribes_destroyed_count = 0
    for tribe in tribes:
        if bool(tribe.get("destroyed", false)):
            tribes_destroyed_count += 1
    var player_settlements := 1
    for building in buildings:
        if not bool(building.get("enemy", true)) and bool(building.get("completed", false)) and str(building.get("kind", "")) in ["aul", "palace", "house"]:
            player_settlements += 1
    if not CoalitionRules.should_consider(player_settlements, player_fear, tribes_destroyed_count):
        return
    var members: Array = []
    for nation in nations:
        if CoalitionRules.nation_joins(float(nation.get("relation", 0.0)), randf()):
            members.append(str(nation.get("id", nation.get("name", "khan"))))
    if members.size() >= 2:
        coalition_state = CoalitionRules.form_coalition(members)
        _set_status("Против вас сложилась коалиция: %s" % ", ".join(members))


func _update_fatigue(delta: float) -> void:
    for i in range(units.size()):
        var unit: Dictionary = units[i]
        if float(unit.get("hp", 0.0)) <= 0.0:
            continue
        var order := str(unit.get("order", "idle"))
        if order in ["move", "attack_move", "retreat", "attack_building"]:
            unit["fatigue"] = FatigueRules.on_march(float(unit.get("fatigue", 0.0)), delta)
        for building in buildings:
            if bool(building.get("enemy", true)) or str(building.get("kind", "")) != "aul":
                continue
            if Vector2(unit.get("pos", Vector2.ZERO)).distance_to(Vector2(building.get("pos", Vector2.ZERO))) < 160.0:
                unit["fatigue"] = FatigueRules.rest_in_city(float(unit.get("fatigue", 0.0)), delta)
                break
        units[i] = unit


func _event_choice(choice_index: int) -> void:
    if pending_event.is_empty():
        _set_status("Нет активного события.")
        return
    var choices: Array = pending_event.get("choices", [])
    if choice_index < 0 or choice_index >= choices.size():
        return
    _resolve_pending_event(str(choices[choice_index]))


func _event_choice_label(choice: String) -> String:
    match choice:
        "spend_food": return "Заплатить 150 еды"
        "lose_food": return "Потерять урожай"
        "burn_fields": return "Сжечь поля (50 дерева)"
        "lose_half_food": return "Потерять половину еды"
        "accept_sufism": return "Принять суфизм"
        "refuse": return "Отказаться"
        "pay": return "Уплатить 200 золота"
        "war": return "Отказать — война"
        "accept_quest": return "Принять защиту"
        "refuse_relation": return "Отказать племени"
        "give_riders": return "Дать 4 всадника"
        "military_anger": return "Отказать военным"
        _: return choice


func _update_internal_events(delta: float) -> void:
    var phase3_enabled := bool(world_features.get("court", false)) or bool(world_features.get("tribes", false))
    event_timer += delta
    if not pending_event.is_empty():
        return
    if not InternalEvents.should_roll(event_timer, phase3_enabled):
        return
    event_timer = 0.0
    pending_event = InternalEvents.pick(randi())
    _set_status("Событие: %s" % str(pending_event.get("title", pending_event.get("id", ""))))
    var choices: Array = pending_event.get("choices", [])
    for i in range(event_choice_buttons.size()):
        var event_button: Button = event_choice_buttons[i]
        if i < choices.size():
            event_button.text = _event_choice_label(str(choices[i]))
            event_button.disabled = false
        else:
            event_button.text = "—"
            event_button.disabled = true
    _refresh_hud()


func _resolve_pending_event(choice: String) -> void:
    if pending_event.is_empty():
        return
    var state := {
        "food": int(resources.get("food", 0)),
        "wood": int(resources.get("wood", 0)),
        "gold": int(resources.get("gold", 0)),
        "sufism": float(religion_state.get("sufism", 0.0)),
        "military_influence": float(court_state.get("military", 50.0)),
        "relation_delta": 0,
        "war": false,
        "quest": false,
        "riders_lent": 0
    }
    var result: Dictionary = InternalEvents.resolve(str(pending_event.get("id", "")), choice, state)
    if not bool(result.get("accepted", false)):
        _set_status(str(result.get("message", "Нельзя.")))
        return
    resources["food"] = int(result.get("food", resources.get("food", 0)))
    resources["wood"] = int(result.get("wood", resources.get("wood", 0)))
    resources["gold"] = int(result.get("gold", resources.get("gold", 0)))
    religion_state["sufism"] = float(result.get("sufism", religion_state.get("sufism", 0.0)))
    court_state["military"] = float(result.get("military_influence", court_state.get("military", 50.0)))
    _set_status(str(result.get("message", "Событие обработано.")))
    pending_event = {}
    for event_button in event_choice_buttons:
        event_button.disabled = true
        event_button.text = "Выбор"
    _refresh_hud()


func _update_phase3(delta: float) -> void:
    if bool(world_features.get("seasons", false)):
        var previous_season := str(season_state.get("name", "Зима"))
        season_state = WorldRules.advance_season(season_state, delta)
        if bool(season_state.get("changed", false)) and str(season_state.get("name", "")) != previous_season:
            _set_status("Наступил сезон: %s, год %d." % [str(season_state["name"]), int(season_state["year"])])
    if bool(world_features.get("religion", false)):
        var religion_result: Dictionary = WorldRules.religion_tick(religion_state, player_respect, delta)
        religion_state = religion_result["religion"]
        player_respect = float(religion_result["respect"])
    if bool(world_features.get("tribes", false)):
        var player_positions: Array[Vector2] = []
        for unit in units:
            if not bool(unit.get("enemy", true)) and not bool(unit.get("neutral", false)) and float(unit.get("hp", 0.0)) > 0.0:
                player_positions.append(Vector2(unit.get("pos", Vector2.ZERO)))
        var before_quests: Array[bool] = []
        for tribe in tribes:
            before_quests.append(bool(tribe.get("quest_completed", false)))
        tribes = WorldRules.advance_pasture_quests(tribes, player_positions, delta)
        for index in range(tribes.size()):
            if not before_quests[index] and bool(tribes[index].get("quest_completed", false)):
                _set_status("Племенное задание выполнено: %s. Отношение +20." % str(tribes[index]["name"]))
        var hostile_tribe_exists := false
        tribe_ai_timer += delta
        var update_tribal_ai := tribe_ai_timer >= 0.4
        var tribal_ai_delta := tribe_ai_timer if update_tribal_ai else 0.0
        if update_tribal_ai:
            tribe_ai_timer = 0.0
        for index in range(tribes.size()):
            var hostile := int(tribes[index].get("relation", 0)) < -20 and not bool(tribes[index].get("alliance", false)) and not bool(tribes[index].get("joined", false)) and not bool(tribes[index].get("destroyed", false))
            tribes[index]["at_war"] = hostile
            hostile_tribe_exists = hostile_tribe_exists or hostile
            if update_tribal_ai:
                _update_tribal_raiders(index, hostile, tribal_ai_delta)
        if update_tribal_ai and bool(world_features.get("caravans", false)):
            _update_caravans()
        tribe_peace_seconds = 0.0 if hostile_tribe_exists else tribe_peace_seconds + delta
        for index in range(tribes.size()):
            if bool(tribes[index].get("vassal", false)) and not bool(tribes[index].get("joined", false)):
                tribes[index]["tribute_elapsed"] = float(tribes[index].get("tribute_elapsed", 0.0)) + delta
                if float(tribes[index]["tribute_elapsed"]) >= WorldRules.TRIBUTE_INTERVAL:
                    tribes[index]["tribute_elapsed"] = float(tribes[index]["tribute_elapsed"]) - WorldRules.TRIBUTE_INTERVAL
                    var position_data: Array = tribes[index].get("position", [650.0, 3000.0])
                    var camp_position := Vector2(float(position_data[0]), float(position_data[1]))
                    for rider_index in range(3):
                        _spawn("tribal_rider", camp_position + Vector2(float(rider_index) * 28.0, 35.0), false)
                    _set_status("Вассал %s прислал трёх всадников." % str(tribes[index]["name"]))
    blessing_timer = maxf(0.0, blessing_timer - delta)
    world_hud_timer += delta
    if world_hud_timer >= 1.0:
        world_hud_timer = 0.0
        _refresh_world_hud()


func _update_tribal_raiders(tribe_index: int, hostile: bool, delta: float) -> void:
    if tribe_index < 0 or tribe_index >= tribes.size():
        return
    var tribe_id := str(tribes[tribe_index].get("id", ""))
    var alive_raiders := 0
    for unit_index in range(units.size()):
        if str(units[unit_index].get("tribe_id", "")) == tribe_id and bool(units[unit_index].get("tribe_raider", false)) and float(units[unit_index].get("hp", 0.0)) > 0.0 and not bool(units[unit_index].get("neutral", false)):
            alive_raiders += 1
    if hostile:
        if alive_raiders == 0:
            tribes[tribe_index]["raider_cooldown"] = float(tribes[tribe_index].get("raider_cooldown", 90.0)) + delta
            if not bool(tribes[tribe_index].get("raider_wave_started", false)) or float(tribes[tribe_index]["raider_cooldown"]) >= 90.0:
                _spawn_tribal_raider_wave(tribe_index)
                tribes[tribe_index]["raider_wave_started"] = true
                tribes[tribe_index]["raider_cooldown"] = 0.0
        else:
            tribes[tribe_index]["raider_cooldown"] = 0.0
    elif alive_raiders > 0:
        var position_data: Array = tribes[tribe_index].get("position", [0.0, 0.0])
        var home := Vector2(float(position_data[0]), float(position_data[1]))
        for unit_index in range(units.size()):
            if str(units[unit_index].get("tribe_id", "")) != tribe_id or not bool(units[unit_index].get("tribe_raider", false)) or float(units[unit_index].get("hp", 0.0)) <= 0.0:
                continue
            units[unit_index]["neutral"] = true
            units[unit_index]["neutral_escape_timer"] = 15.0
            units[unit_index]["order"] = "move"
            units[unit_index]["target"] = home


func _spawn_tribal_raider_wave(tribe_index: int) -> void:
    var tribe: Dictionary = tribes[tribe_index]
    var position_data: Array = tribe.get("position", [0.0, 0.0])
    var camp := Vector2(float(position_data[0]), float(position_data[1]))
    var target := START_POSITION
    var nearest := INF
    for unit in units:
        if bool(unit.get("enemy", true)) or bool(unit.get("neutral", false)) or float(unit.get("hp", 0.0)) <= 0.0 or str(unit.get("kind", "")) not in ["peasant", "caravan"]:
            continue
        var distance := Vector2(unit.get("pos", START_POSITION)).distance_to(camp)
        if distance < nearest:
            nearest = distance
            target = Vector2(unit.get("pos", START_POSITION))
    var wave_size := clampi(int(tribe.get("riders", 4)) / 2, 4, 6)
    for rider_index in range(wave_size):
        var offset := Vector2(float(rider_index % 3) * 28.0, float(rider_index / 3) * 32.0)
        _spawn("tribal_rider", camp + offset, true)
        var raider_index := units.size() - 1
        units[raider_index]["tribe_id"] = str(tribe.get("id", ""))
        units[raider_index]["tribe_raider"] = true
        units[raider_index]["raider_home"] = camp
        units[raider_index]["order"] = "attack_move"
        units[raider_index]["target"] = target
    _set_status("Набег племени %s: %d всадников идут к вашим работникам." % [str(tribe.get("name", "Племя")), wave_size])


func _effective_unit_speed(unit: Dictionary) -> float:
    var nation := "bukhara" if bool(unit.get("enemy", false)) else "kyrgyz"
    var multiplier := WorldRules.unit_speed_multiplier(str(season_state.get("name", "Зима")), str(unit.get("kind", "")), nation)
    var cavalry := str(unit.get("kind", "")) in ["jigit", "batyr", "tribal_rider", "horse_archer", "camel_rider"]
    if not bool(unit.get("enemy", false)) and cavalry:
        if float(religion_state.get("steppe", 0.0)) >= 60.0:
            multiplier *= 1.05
        multiplier *= WorldRules.court_cavalry_multiplier(court_state)
        if FameRules.feature_enabled(world_features):
            multiplier *= FameRules.cavalry_speed_bonus(player_epithet)
    if DiseaseRules.feature_enabled(world_features):
        multiplier *= DiseaseRules.speed_multiplier(unit)
    if NightRules.feature_enabled(world_features):
        multiplier *= NightRules.night_march_speed(_is_night_time(), bool(unit.get("night_march", false)), cavalry)
    return float(unit.get("speed", 0.0)) * multiplier


func _opening_fame_damage_multiplier(unit: Dictionary, elapsed: float) -> float:
    if bool(unit.get("enemy", false)) or not FameRules.feature_enabled(world_features):
        return 1.0
    return FameRules.damage_opening_bonus(player_epithet, elapsed)


func _campaign_truce_active() -> bool:
    return game_time < campaign_truce_until


func _process(delta: float) -> void:
    if game_over:
        return

    game_time += delta
    night_elapsed += delta
    _update_phase3(delta)
    _update_ambush_and_disease(delta)
    _update_internal_events(delta)
    _update_coalition_ai(delta)
    _update_fatigue(delta)
    _update_pastures(delta)
    exploration_timer += delta
    if exploration_timer >= 0.75:
        exploration_timer = 0.0
        _update_exploration()
    fog_refresh_timer += delta
    if not fog_visibility_initialized or fog_refresh_timer >= 0.25:
        fog_refresh_timer = 0.0
        _refresh_fog_visibility()
    _prune_morale_events()
    _process_mouse_edge_scroll(delta)
    ai_timer += delta
    _process_recruitment(delta)
    _process_enemy_recruitment(delta)
    if not _campaign_truce_active():
        _update_defensive_towers(delta)

    if ai_timer >= 0.4:
        ai_timer = 0.0
        _ai_tick()
        city_surrender_available = _city_surrender_eligible()

    for i in range(units.size()):
        var unit: Dictionary = units[i]
        if unit["hp"] <= 0:
            continue
        if bool(unit.get("neutral", false)):
            unit["neutral_escape_timer"] = maxf(0.0, float(unit.get("neutral_escape_timer", 0.0)) - delta)
            if float(unit["neutral_escape_timer"]) <= 0.0:
                unit["hp"] = 0.0
                units[i] = unit
                continue

        unit["cooldown"] = float(unit["cooldown"]) - delta
        var morale_timer := float(unit.get("morale_update_timer", 0.0)) + delta
        if morale_timer >= 0.4:
            _update_morale(i, morale_timer)
            unit = units[i]
            unit["morale_update_timer"] = 0.0
        else:
            unit["morale_update_timer"] = morale_timer
        if bool(unit.get("morale_fleeing", false)):
            unit["morale_flee_timer"] = maxf(0.0, float(unit.get("morale_flee_timer", 0.0)) - delta)
            if float(unit["morale_flee_timer"]) <= 0.0:
                unit["morale_fleeing"] = false
                unit["order"] = "idle"
                unit["target"] = unit["pos"]
                unit["combat_target_index"] = -1
                unit["target_scan_ready"] = false
                unit["target_scan_timer"] = 0.0
            else:
                unit["order"] = "retreat"
        unit["charge_cooldown"] = maxf(0.0, float(unit.get("charge_cooldown", 0.0)) - delta)
        var order: String = unit["order"]
        var target_index := -1
        if order in ["idle", "attack_move"] and str(unit["kind"]) != "peasant" and not bool(unit.get("retreated", false)):
            var scan_timer := float(unit.get("target_scan_timer", 0.0)) + delta
            var cached_target_index := int(unit.get("combat_target_index", -1))
            var cached_target_valid := cached_target_index >= 0 and cached_target_index < units.size()
            if cached_target_valid:
                cached_target_valid = float(units[cached_target_index]["hp"]) > 0.0 and bool(units[cached_target_index]["enemy"]) != bool(unit["enemy"])
            if not cached_target_valid:
                cached_target_index = -1
                unit["combat_target_index"] = -1
                unit["target_scan_ready"] = false
            if scan_timer >= 0.4 or not bool(unit.get("target_scan_ready", false)):
                var scan_radius := 160.0 if order == "idle" else StrategyRules.scan_radius_for_stance(player_stance if not bool(unit.get("enemy", false)) else enemy_stance)
                cached_target_index = _nearest_enemy(i, scan_radius)
                unit["combat_target_index"] = cached_target_index
                unit["target_scan_ready"] = true
                scan_timer = 0.0
            unit["target_scan_timer"] = scan_timer
            target_index = cached_target_index
            # Archers must react immediately to a nearby melee threat, even
            # while their normal target-scan cache is still valid.
            if str(unit.get("kind", "")) == "archer":
                var close_threat := _nearest_contact_enemy(i, _archer_retreat_distance() + 1.0)
                if close_threat >= 0:
                    target_index = close_threat
                    unit["combat_target_index"] = close_threat
        else:
            unit["combat_target_index"] = -1
            unit["target_scan_ready"] = false
            unit["target_scan_timer"] = 0.0

        if target_index >= 0 and bool(unit["enemy"]) and _should_retreat(unit):
            unit["retreated"] = true
            unit["order"] = "retreat"
            unit["target"] = _retreat_position(true)
            order = "retreat"
            target_index = -1

        if target_index >= 0:
            var current_target_id := int(units[target_index].get("id", -1))
            if int(unit.get("combat_target_id", -1)) != current_target_id:
                unit["combat_target_id"] = current_target_id
                unit["combat_started_at"] = game_time
        else:
            unit.erase("combat_target_id")
            unit.erase("combat_started_at")

        if bool(unit.get("retreated", false)) and order == "idle" and unit["pos"].distance_to(unit["target"]) < 20.0:
            if _recover_retreating_unit(unit, delta, i):
                order = "attack_move"

        if order == "attack_building" and not _campaign_truce_active():
            var target_building_id := int(unit.get("target_building_id", -1))
            var target_building_index := -1
            for b in range(buildings.size()):
                if int(buildings[b]["id"]) == target_building_id and float(buildings[b]["hp"]) > 0.0:
                    target_building_index = b
                    break
            if target_building_index < 0:
                unit["order"] = "idle"
                unit.erase("target_building_id")
            else:
                var target_building: Dictionary = buildings[target_building_index]
                var building_distance := Vector2(unit["pos"]).distance_to(Vector2(target_building["pos"]))
                var attack_range := maxf(34.0, float(unit["range"]))
                if str(unit.get("kind", "")) == "siege_tower":
                    attack_range = 112.0
                if building_distance > attack_range:
                    unit["pos"] = _move_with_terrain(Vector2(unit["pos"]), Vector2(target_building["pos"]), _effective_unit_speed(unit), delta, str(unit["kind"]), bool(unit["enemy"]))
                elif float(unit["cooldown"]) <= 0.0:
                    var previous_building_hp := float(target_building["hp"])
                    var building_damage := maxf(1.0, float(unit["attack"]) - 1.0)
                    if str(unit.get("kind", "")) == "siege_tower":
                        building_damage = 0.0
                    if str(unit.get("kind", "")) == "ram":
                        building_damage *= 3.0 if str(target_building.get("kind", "")) == "wall" else 2.0
                    target_building["hp"] = maxf(0.0, previous_building_hp - building_damage)
                    buildings[target_building_index] = target_building
                    if str(target_building.get("kind", "")) == "wall" and previous_building_hp > 0.0 and float(target_building["hp"]) <= 0.0:
                        _refresh_siege_navigation()
                        _set_status("Пролом в стене Бухары! Войска могут пройти через разрушенный участок.")
                    unit["cooldown"] = 1.0
        elif order == "build":
            var build_id := int(unit.get("build_id", -1))
            var build_index := -1
            for b in range(buildings.size()):
                if int(buildings[b]["id"]) == build_id:
                    build_index = b
                    break
            if build_index < 0 or bool(buildings[build_index]["completed"]):
                unit["order"] = "idle"
                unit.erase("build_id")
            else:
                unit["pos"] = _move_with_terrain(Vector2(unit["pos"]), Vector2(buildings[build_index]["pos"]), _effective_unit_speed(unit), delta, str(unit["kind"]), bool(unit["enemy"]))
        elif order == "gather":
            if str(unit.get("kind", "")) != "peasant":
                unit["order"] = "idle"
                unit["gather_node"] = -1
            else:
                var node_index := int(unit.get("gather_node", -1))
                if node_index < 0 or node_index >= resource_nodes.size() or float(resource_nodes[node_index].get("amount", 0.0)) <= 0.0:
                    var preferred := ""
                    if node_index >= 0 and node_index < resource_nodes.size():
                        preferred = str(resource_nodes[node_index].get("type", ""))
                    node_index = _find_gather_node(Vector2(unit["pos"]), preferred)
                    if node_index >= 0:
                        unit["gather_node"] = node_index
                        unit["gather_timer"] = 0.0
                        unit["target"] = resource_nodes[node_index]["pos"]
                    else:
                        unit["order"] = "idle"
                        unit["gather_node"] = -1
                        unit["target"] = unit["pos"]
                if str(unit.get("order", "")) == "gather":
                    node_index = int(unit.get("gather_node", -1))
                    if node_index >= 0 and node_index < resource_nodes.size():
                        var node: Dictionary = resource_nodes[node_index]
                        var node_distance := Vector2(unit["pos"]).distance_to(Vector2(node["pos"]))
                        var reach := maxf(float(node.get("radius", 40.0)), 36.0)
                        if node_distance > reach:
                            var before_position: Vector2 = unit["pos"]
                            unit["pos"] = _move_with_terrain(Vector2(unit["pos"]), Vector2(node["pos"]), _effective_unit_speed(unit), delta, str(unit["kind"]), bool(unit["enemy"]))
                            if Vector2(unit["pos"]).distance_to(before_position) < 0.05:
                                unit["stuck_timer"] = float(unit.get("stuck_timer", 0.0)) + delta
                                if float(unit["stuck_timer"]) >= 0.5:
                                    unit["pos"] = _world_clamp(Vector2(unit["pos"]).move_toward(Vector2(node["pos"]), _effective_unit_speed(unit) * delta))
                                    unit["stuck_timer"] = 0.0
                            else:
                                unit["stuck_timer"] = 0.0
                            unit["target"] = node["pos"]
                        else:
                            unit["stuck_timer"] = 0.0
                            unit["gather_timer"] = float(unit.get("gather_timer", 0.0)) + delta
                            if float(unit["gather_timer"]) >= 1.5:
                                unit["gather_timer"] = 0.0
                                var resource_type := str(node["type"])
                                var fertility_multiplier := FertilityRules.food_multiplier(region_fertility) if not bool(unit.get("enemy", false)) else 1.0
                                var gather_amount := 10.0 * WorldRules.food_gather_multiplier(str(season_state.get("name", "Зима"))) * fertility_multiplier if resource_type == "food" else 10.0
                                var amount := mini(int(floor(gather_amount)), int(node["amount"]))
                                if amount > 0:
                                    if bool(unit["enemy"]):
                                        enemy_resources[resource_type] = mini(9999, int(enemy_resources.get(resource_type, 0)) + amount)
                                    else:
                                        resources[resource_type] = mini(9999, int(resources.get(resource_type, 0)) + amount)
                                    node["amount"] = float(node["amount"]) - float(amount)
                                    resource_nodes[node_index] = node
                                if float(node["amount"]) <= 0.0:
                                    var next_node := _find_gather_node(Vector2(unit["pos"]), resource_type)
                                    if next_node >= 0:
                                        unit["gather_node"] = next_node
                                        unit["target"] = resource_nodes[next_node]["pos"]
                                    else:
                                        unit["order"] = "idle"
                                        unit["gather_node"] = -1
                                        unit["target"] = unit["pos"]
        elif target_index >= 0 and str(unit.get("kind", "")) != "peasant" and not _campaign_truce_active():
            var target: Dictionary = units[target_index]
            var distance: float = unit["pos"].distance_to(target["pos"])
            if str(unit["kind"]) == "archer" and distance <= _archer_retreat_distance():
                var retreat_direction: Vector2 = (Vector2(unit["pos"]) - Vector2(target["pos"])).normalized()
                if retreat_direction.length_squared() < 0.001:
                    retreat_direction = Vector2.RIGHT
                unit["pos"] = _world_clamp(unit["pos"] + retreat_direction * _effective_unit_speed(unit) * delta)
            elif distance <= float(unit["range"]):
                if float(unit["cooldown"]) <= 0.0:
                    if str(unit["kind"]) == "archer":
                        var projectile_damage := float(unit["attack"]) * _morale_damage_factor(unit)
                        if not bool(unit["enemy"]) and bool(player_upgrades.get("steel_tips", false)):
                            projectile_damage *= 1.15
                        if NightRules.feature_enabled(world_features):
                            projectile_damage *= NightRules.archer_accuracy(_is_night_time())
                        if FameRules.feature_enabled(world_features):
                            var ranged_combat_seconds := game_time - float(unit.get("combat_started_at", game_time))
                            projectile_damage *= _opening_fame_damage_multiplier(unit, ranged_combat_seconds)
                        projectile_damage *= ExperienceRules.damage_multiplier(int(unit.get("xp_level", 0)))
                        projectile_damage *= FatigueRules.damage_multiplier(float(unit.get("fatigue", 0.0)))
                        unit = UnitAnimState.on_deal_attack(unit)
                        projectiles.append({
                            "pos": unit["pos"] + (target["pos"] - unit["pos"]).normalized() * 15.0,
                            "target_id": int(target.get("id", -1)),
                            "damage": projectile_damage,
                            "speed": 280.0
                        })
                        unit["cooldown"] = 1.4
                    else:
                        var combat_seconds := game_time - float(unit.get("combat_started_at", game_time))
                        var flanking_strike := _is_flanking_position(i, target_index)
                        var melee_hit := _cavalry_attack_damage(unit, target, flanking_strike)
                        if AmbushRules.feature_enabled(world_features) and AmbushRules.is_ready(float(unit.get("ambush_timer", 0.0))):
                            var on_mountain := _is_mountain(Vector2(unit.get("pos", Vector2.ZERO)))
                            melee_hit *= AmbushRules.strike_multiplier(str(unit.get("kind", "")), on_mountain, true)
                            target["morale"] = maxf(0.0, float(target.get("morale", 100.0)) - AmbushRules.target_morale_penalty(true))
                            unit["ambush_timer"] = AmbushRules.consume_ambush(true)
                        if FameRules.feature_enabled(world_features):
                            melee_hit *= _opening_fame_damage_multiplier(unit, combat_seconds)
                        melee_hit *= ExperienceRules.damage_multiplier(int(unit.get("xp_level", 0)))
                        melee_hit *= FatigueRules.damage_multiplier(float(unit.get("fatigue", 0.0)))
                        unit["fatigue"] = FatigueRules.on_combat(float(unit.get("fatigue", 0.0)))
                        if str(season_state.get("name", "")) == "Зима" and int(resources.get("food", 0)) < 80:
                            unit["fatigue"] = FatigueRules.on_winter_combat_no_food(float(unit.get("fatigue", 0.0)), true, false)
                        target["hp"] = float(target["hp"]) - melee_hit * _morale_damage_factor(unit)
                        target = UnitAnimState.on_take_hit(target)
                        unit = UnitAnimState.on_deal_attack(unit)
                        if float(target["hp"]) <= 0.0:
                            var kill_info: Dictionary = ExperienceRules.register_kill(int(unit.get("kills", 0)))
                            unit["kills"] = int(kill_info["kills"])
                            var previous_level := int(unit.get("xp_level", 0))
                            var next_level := int(kill_info["level"])
                            unit["xp_level"] = next_level
                            if next_level > previous_level:
                                var previous_max_hp := float(unit.get("max_hp", unit.get("hp", 1.0)))
                                var base_max_hp := float(unit.get("base_max_hp", previous_max_hp))
                                var upgraded_max_hp := base_max_hp * ExperienceRules.hp_multiplier(next_level)
                                unit["max_hp"] = upgraded_max_hp
                                unit["hp"] = float(unit.get("hp", previous_max_hp)) + upgraded_max_hp - previous_max_hp
                        if float(target["hp"]) <= 0.0 and not bool(unit.get("enemy", false)):
                            if flanking_strike:
                                player_flanking_kills += 1
                            if _is_cavalry(str(unit.get("kind", ""))):
                                cavalry_wins += 1
                                player_epithet = FameRules.pick_epithet(player_fear, player_respect, cavalry_wins, 0, player_epithet)
                        unit["cooldown"] = 1.0
                        units[target_index] = target
            else:
                var movement_step: float = minf(distance - float(unit["range"]), _effective_unit_speed(unit) * delta)
                if _is_cavalry(str(unit["kind"])):
                    unit["charge_meter"] = CombatRules.accumulate_charge(float(unit.get("charge_meter", 0.0)), movement_step, true)
                unit["pos"] = _move_with_terrain(Vector2(unit["pos"]), Vector2(target["pos"]), _effective_unit_speed(unit), delta, str(unit["kind"]), bool(unit["enemy"]))
        elif bool(unit["enemy"]) and target_index < 0 and order in ["idle", "attack_move"] and not _campaign_truce_active():
            var aul_index := -1
            for b in range(buildings.size()):
                if str(buildings[b]["kind"]) == "aul" and not bool(buildings[b]["enemy"]) and float(buildings[b]["hp"]) > 0.0:
                    aul_index = b
                    break
            if aul_index >= 0:
                var aul: Dictionary = buildings[aul_index]
                var aul_distance := Vector2(unit["pos"]).distance_to(Vector2(aul["pos"]))
                if aul_distance > 54.0:
                    unit["pos"] = _move_with_terrain(Vector2(unit["pos"]), Vector2(aul["pos"]), _effective_unit_speed(unit), delta, str(unit["kind"]), bool(unit["enemy"]))
                elif float(unit["cooldown"]) <= 0.0:
                    aul["hp"] = maxf(0.0, float(aul["hp"]) - maxf(1.0, float(unit["attack"]) - 1.0))
                    buildings[aul_index] = aul
                    unit["cooldown"] = 1.0
        elif order in ["move", "attack_move", "retreat"]:
            var before_move: Vector2 = unit["pos"]
            unit["pos"] = _move_with_terrain(Vector2(unit["pos"]), Vector2(unit["target"]), _effective_unit_speed(unit), delta, str(unit["kind"]), bool(unit["enemy"]))
            if Vector2(unit["pos"]).distance_to(before_move) < 0.05 and Vector2(unit["pos"]).distance_to(Vector2(unit["target"])) > 12.0:
                unit["stuck_timer"] = float(unit.get("stuck_timer", 0.0)) + delta
                if float(unit["stuck_timer"]) >= 0.5:
                    unit["pos"] = _world_clamp(Vector2(unit["pos"]).move_toward(Vector2(unit["target"]), _effective_unit_speed(unit) * delta))
                    unit["stuck_timer"] = 0.0
            else:
                unit["stuck_timer"] = 0.0
            if unit["pos"].distance_to(unit["target"]) < 9.0:
                if order == "attack_move" and str(unit.get("kind", "")) != "peasant":
                    var nearby_enemy := _nearest_enemy(i, 180.0)
                    if nearby_enemy >= 0:
                        unit["combat_target_index"] = nearby_enemy
                        unit["target"] = units[nearby_enemy]["pos"]
                        unit["target_scan_ready"] = true
                    else:
                        unit["order"] = "idle"
                        unit["combat_target_index"] = -1
                        unit["target_scan_ready"] = false
                        unit["target_scan_timer"] = 0.0
                else:
                    unit["order"] = "idle"
                    unit["combat_target_index"] = -1
                    unit["target_scan_ready"] = false
                    unit["target_scan_timer"] = 0.0
        elif order == "idle" and str(unit.get("kind", "")) == "peasant" and not bool(unit.get("enemy", false)):
            var auto_node := _nearest_resource_node(Vector2(unit["pos"]), 55.0)
            if auto_node >= 0:
                unit["order"] = "gather"
                unit["gather_node"] = auto_node
                unit["gather_timer"] = 0.0
                unit["target"] = resource_nodes[auto_node]["pos"]

        unit["pos"] = _world_clamp(unit["pos"])
        units[i] = unit

    for anim_index in range(units.size()):
        units[anim_index] = UnitAnimState.tick_timers(units[anim_index], delta)

    _update_construction(delta)
    _update_slave_economy(delta)
    _update_fertility(delta)
    _update_building_repairs(delta)
    _update_projectiles(delta)
    _resolve_unit_collisions()
    _remove_dead_units()
    _update_city_governance(delta)
    _check_end()
    _refresh_hud()
    queue_redraw()


func _city_siege_snapshot() -> Dictionary:
    var snapshot: Dictionary = city_state.duplicate(true)
    var center := Vector2(3500.0, 900.0)
    var wall_hp := 0.0
    var wall_max_hp := 0.0
    var breached_segments := 0
    var wall_segments_total := 0
    for building in buildings:
        if str(building.get("kind", "")) == "wall" and bool(building.get("enemy", false)) and Vector2(building.get("pos", Vector2.ZERO)).distance_to(center) <= 620.0:
            wall_segments_total += 1
            wall_hp += float(building.get("hp", 0.0))
            wall_max_hp += float(building.get("max_hp", 400.0))
            if float(building.get("hp", 0.0)) <= 0.0:
                breached_segments += 1
    snapshot["wall_integrity"] = wall_hp / wall_max_hp if wall_max_hp > 0.0 else 0.0
    snapshot["breached_segments"] = breached_segments
    snapshot["wall_segments_total"] = wall_segments_total
    # The citadel is the palace; wall HP must never be substituted for palace HP.
    for building in buildings:
        if str(building.get("kind", "")) == "palace" and bool(building.get("enemy", false)):
            snapshot["citadel_hp"] = float(building.get("hp", 0.0))
            snapshot["initial_citadel_hp"] = maxf(1.0, float(building.get("max_hp", 1400.0)))
            break
    var defenders := 0
    var attack_power := 0.0
    var defense_power := 0.0
    var morale_total := 0.0
    for unit in units:
        if float(unit.get("hp", 0.0)) <= 0.0 or str(unit.get("kind", "")) == "peasant":
            continue
        if Vector2(unit.get("pos", Vector2.ZERO)).distance_to(center) > 520.0:
            continue
        var strength := maxf(0.5, float(unit.get("max_hp", 50.0)) / 10.0)
        if bool(unit.get("enemy", false)):
            defenders += 1
            defense_power += strength
            morale_total += float(unit.get("morale", 100.0))
        elif not bool(unit.get("neutral", false)):
            attack_power += strength
    snapshot["defenders"] = float(defenders)
    snapshot["garrison_strength"] = defense_power
    snapshot["attacker_strength"] = attack_power
    snapshot["morale"] = morale_total / float(defenders) if defenders > 0 else 0.0
    snapshot["food"] = float(enemy_resources.get("food", 0))
    snapshot["food_and_morale_below_threshold"] = snapshot["food"] <= 0.0 and float(snapshot["morale"]) < 30.0
    return snapshot


func _city_surrender_eligible() -> bool:
    return not city_state.is_empty() and not bool(city_state.get("captured", false)) and CityRules.surrender_eligible(_city_siege_snapshot())


func _accept_honourable_surrender() -> void:
    if not _city_surrender_eligible():
        _set_status("Бухара ещё не готова к капитуляции. Ослабь гарнизон, цитадель или запасы города.")
        return
    var snapshot := _city_siege_snapshot()
    var terms := CityRules.surrender_terms(snapshot, true, false)
    var escape_count := int(round(float(snapshot.get("defenders", 0.0)) * float(terms.get("neutral_escape_fraction", 0.5))))
    var escaped := 0
    for i in range(units.size()):
        if not bool(units[i].get("enemy", false)) or str(units[i].get("kind", "")) == "peasant" or float(units[i].get("hp", 0.0)) <= 0.0:
            continue
        if Vector2(units[i].get("pos", Vector2.ZERO)).distance_to(Vector2(3500.0, 900.0)) > 520.0:
            continue
        if escaped < escape_count:
            units[i]["enemy"] = false
            units[i]["neutral"] = true
            units[i]["order"] = "retreat"
            units[i]["target"] = Vector2(4050.0, 900.0)
            units[i]["neutral_escape_timer"] = 20.0
            escaped += 1
        else:
            units[i]["enemy"] = false
            units[i]["order"] = "idle"
            units[i]["target"] = units[i]["pos"]
    for i in range(buildings.size()):
        if bool(buildings[i].get("enemy", false)) and Vector2(buildings[i].get("pos", Vector2.ZERO)).distance_to(Vector2(3500.0, 900.0)) <= 620.0:
            buildings[i]["enemy"] = false
    city_state["captured"] = true
    city_state["owner_enemy"] = false
    city_surrender_available = false
    city_state["plunder_allowed"] = false
    city_state["honourable_surrender"] = true
    city_state["loyalty"] = int(terms.get("loyalty", 65))
    city_state["governor_type"] = ""
    city_state["governor_fidelity"] = 0.0
    city_state["held_timer"] = 0.0
    player_respect += float(terms.get("respect_delta", 10))
    _set_status("Бухара приняла почётную сдачу. Половина гарнизона уходит под нейтральным флагом; грабёж запрещён.")
    _refresh_hud()


func _accept_unconditional_surrender() -> void:
    if not _city_surrender_eligible():
        _set_status("Бухара ещё не готова к капитуляции. Ослабь гарнизон, цитадель или запасы города.")
        return
    var snapshot := _city_siege_snapshot()
    var terms := CityRules.unconditional_surrender_terms(snapshot)
    for i in range(units.size()):
        if bool(units[i].get("enemy", false)) and str(units[i].get("kind", "")) != "peasant" and float(units[i].get("hp", 0.0)) > 0.0 and Vector2(units[i].get("pos", Vector2.ZERO)).distance_to(Vector2(3500.0, 900.0)) <= 520.0:
            units[i]["hp"] = 0.0
    for i in range(buildings.size()):
        if bool(buildings[i].get("enemy", false)) and Vector2(buildings[i].get("pos", Vector2.ZERO)).distance_to(Vector2(3500.0, 900.0)) <= 620.0:
            buildings[i]["enemy"] = false
    city_state["captured"] = true
    city_state["owner_enemy"] = false
    city_surrender_available = false
    city_state["plunder_allowed"] = false
    city_state["honourable_surrender"] = false
    city_state["loyalty"] = int(terms.get("loyalty", 20))
    city_state["governor_type"] = ""
    city_state["governor_fidelity"] = 0.0
    city_state["held_timer"] = 0.0
    player_authority += float(terms.get("authority_delta", 0))
    _set_status("Бухара капитулировала безоговорочно. Гарнизон сложил оружие; город перешёл под ваш контроль. Лояльность — 20.")
    _refresh_hud()


func _assign_selected_governor() -> void:
    if not bool(city_state.get("captured", false)):
        _set_status("Сначала возьми Бухару под контроль.")
        return
    var types := ["relative", "local_noble", "warrior", "strict", "just"]
    city_state = CityRules.assign_governor(city_state, types[governor_option.selected])
    _set_status("Наместник назначен. Лояльность снижена за смену власти.")
    _refresh_hud()


func _plunder_city() -> void:
    if not bool(city_state.get("captured", false)) or not bool(city_state.get("plunder_allowed", false)) or bool(city_state.get("plundered", false)):
        _set_status("Грабёж невозможен после почётной сдачи или повторно.")
        return
    var terms := CityRules.surrender_terms(city_state, false, true)
    city_state["loyalty"] = int(terms.get("loyalty", 10))
    city_state["plundered"] = true
    city_state["plunder_allowed"] = false
    city_state["cruelty_penalty"] = 0.03
    city_cruelty_timer = 180.0
    resources["gold"] = mini(9999, int(resources["gold"]) + int(terms.get("gold_delta", 300)))
    player_authority += float(terms.get("authority_delta", -25))
    player_fear += float(terms.get("fear_delta", 10))
    _set_status("Бухара разграблена: +300 золота, −25 авторитета, +10 страха. Лояльность упала до 10.")
    _refresh_hud()


func _update_city_governance(delta: float) -> void:
    if city_state.is_empty() or not bool(city_state.get("captured", false)):
        return
    city_loyalty_timer += delta
    city_rebellion_timer += delta
    if city_cruelty_timer > 0.0:
        city_cruelty_timer = maxf(0.0, city_cruelty_timer - delta)
        if city_cruelty_timer <= 0.0:
            city_state["cruelty_penalty"] = 0.0
    var seasonal_food_drain := WorldRules.winter_city_food_drain(str(season_state.get("name", "Зима")), 0.015)
    city_state["food"] = maxf(0.0, float(city_state.get("food", 0.0)) - seasonal_food_drain * delta)
    city_production_timer += delta
    while city_production_timer >= 10.0:
        city_production_timer -= 10.0
        var loyalty_for_production := float(city_state.get("loyalty", 50.0))
        var production_rates := {"food": 0.6, "wood": 0.25, "gold": 0.15}
        for resource_type in production_rates:
            var yield_result: Dictionary = CityRules.production_yield(
                float(production_rates[resource_type]) * (WorldRules.court_gold_multiplier(court_state) if resource_type == "gold" else 1.0),
                loyalty_for_production,
                10.0,
                float(city_production_remainders.get(resource_type, 0.0))
            )
            var produced := int(yield_result.get("amount", 0))
            city_production_remainders[resource_type] = float(yield_result.get("remainder", 0.0))
            if produced > 0:
                var production_result: Dictionary = CityRules.apply_production(city_state, resources, str(resource_type), produced)
                city_state = production_result["city"]
                resources = production_result["treasury"]
    var snapshot: Dictionary = city_state.duplicate(true)
    var center := Vector2(3500.0, 900.0)
    var garrison := 0.0
    for unit in units:
        if bool(unit.get("enemy", false)) or bool(unit.get("neutral", false)) or float(unit.get("hp", 0.0)) <= 0.0 or str(unit.get("kind", "")) == "peasant":
            continue
        if Vector2(unit.get("pos", Vector2.ZERO)).distance_to(center) <= 520.0:
            garrison += maxf(0.5, float(unit.get("max_hp", 50.0)) / 10.0)
    if str(city_state.get("governor_type", "")) == "warrior":
        garrison *= 1.15
    var city_wall_hp := 0.0
    var city_wall_max_hp := 0.0
    for building in buildings:
        if str(building.get("kind", "")) == "wall" and Vector2(building.get("pos", Vector2.ZERO)).distance_to(center) <= 620.0:
            city_wall_hp += float(building.get("hp", 0.0))
            city_wall_max_hp += float(building.get("max_hp", 400.0))
    snapshot["wall_integrity"] = city_wall_hp / city_wall_max_hp if city_wall_max_hp > 0.0 else 0.0
    snapshot["garrison_strength"] = garrison
    snapshot["recommended_garrison"] = 150.0
    snapshot["culture_penalty"] = 0.006 if player_respect > 40.0 else 0.012
    snapshot["cruelty_penalty"] = float(city_state.get("cruelty_penalty", 0.0)) + (0.005 if str(city_state.get("governor_type", "")) == "strict" else 0.0)
    if city_loyalty_timer >= 1.0:
        var elapsed := city_loyalty_timer
        city_loyalty_timer = 0.0
        city_state = CityRules.advance_loyalty(snapshot, player_authority, elapsed)
        if float(city_state.get("loyalty", 50)) < 30.0:
            city_state["low_loyalty_timer"] = float(city_state.get("low_loyalty_timer", 0.0)) + elapsed
        else:
            city_state["low_loyalty_timer"] = 0.0
        if float(city_state.get("governor_fidelity", 0.0)) > 0.0 and float(city_state.get("low_loyalty_timer", 0.0)) >= 60.0:
            city_state["governor_fidelity"] = maxf(0.0, float(city_state["governor_fidelity"]) - 5.0 * elapsed / 60.0)
        _refresh_hud()
    if city_rebellion_timer >= CityRules.REBELLION_CHECK_INTERVAL:
        city_rebellion_timer = 0.0
        if CityRules.should_rebel(float(city_state.get("loyalty", 50)), randf(), player_respect, str(city_state.get("governor_type", ""))) and int(city_state.get("rebellion_wave", 0)) < 3:
            _start_city_rebellion()
    if bool(city_state.get("rebellion_active", false)):
        var rebels_alive := 0
        for unit in units:
            if bool(unit.get("enemy", false)) and bool(unit.get("rebel", false)) and float(unit.get("hp", 0.0)) > 0.0:
                rebels_alive += 1
        if rebels_alive == 0:
            city_suppression_timer += delta * (1.2 if str(city_state.get("governor_type", "")) == "strict" else 1.0)
            if city_suppression_timer >= 15.0:
                city_state["rebellion_active"] = false
                city_state["rebellion_wave"] = 0
                city_state["loyalty"] = mini(60, int(city_state.get("loyalty", 0)) + 20)
                city_suppression_timer = 0.0
                _set_status("Восстание подавлено. Лояльность Бухары восстановлена.")
        else:
            city_suppression_timer = 0.0


func _start_city_rebellion() -> void:
    var loyalty := float(city_state.get("loyalty", 50))
    var cruelty := 1.6 if float(city_state.get("cruelty_penalty", 0.0)) > 0.0 else 1.0
    var wave_size := clampi(roundi(6.0 * maxf(0.2, (40.0 - loyalty) / 40.0) * cruelty), 1, 10)
    city_state["rebellion_wave"] = int(city_state.get("rebellion_wave", 0)) + 1
    city_state["rebellion_active"] = true
    for i in range(wave_size):
        _spawn("spear", Vector2(3500.0 + randf_range(-90.0, 90.0), 900.0 + randf_range(-90.0, 90.0)), true)
        units[units.size() - 1]["rebel"] = true
        units[units.size() - 1]["order"] = "attack_move"
        units[units.size() - 1]["target"] = Vector2(3500.0, 900.0)
    _set_status("Восстание в Бухаре! Волна %d." % int(city_state["rebellion_wave"]))


func _capture_city_by_conquest() -> void:
    _on_city_capture_fame()
    for i in range(buildings.size()):
        if bool(buildings[i].get("enemy", false)) and Vector2(buildings[i].get("pos", Vector2.ZERO)).distance_to(Vector2(3500.0, 900.0)) <= 620.0:
            buildings[i]["enemy"] = false
    city_state["captured"] = true
    city_state["owner_enemy"] = false
    city_surrender_available = false
    city_state["plunder_allowed"] = true
    city_state["honourable_surrender"] = false
    city_state["loyalty"] = 35
    city_state["governor_type"] = ""
    city_state["cruelty_penalty"] = 0.0
    _set_status("Бухара завоёвана штурмом. Лояльность — 35. Назначь наместника и удерживай дворец.")
    _refresh_hud()


func _should_retreat(unit: Dictionary) -> bool:
    if bool(unit.get("retreated", false)):
        return false
    var maximum_hp: float = maxf(1.0, float(unit.get("max_hp", unit.get("hp", 1.0))))
    return float(unit.get("hp", maximum_hp)) / maximum_hp <= 0.22


func _retreat_position(is_enemy: bool) -> Vector2:
    return _world_clamp(Vector2(3500.0, 1000.0) if is_enemy else Vector2(600.0, 3000.0))


func _retreat_healing_rate() -> float:
    return 3.0


func _retreat_rejoin_threshold() -> float:
    return 0.60


func _recover_retreating_unit(unit: Dictionary, delta: float, unit_index: int) -> bool:
    var maximum_hp: float = maxf(1.0, float(unit.get("max_hp", unit.get("hp", 1.0))))
    unit["hp"] = minf(maximum_hp, float(unit.get("hp", 0.0)) + _retreat_healing_rate() * maxf(0.0, delta))
    if float(unit["hp"]) / maximum_hp < _retreat_rejoin_threshold():
        return false
    unit["retreated"] = false
    unit["order"] = "attack_move"
    if bool(unit.get("enemy", false)):
        unit["target"] = _enemy_formation_target(str(unit.get("kind", "spear")), unit_index)
    return true


func _archer_retreat_distance() -> float:
    return 40.0


func _unit_index_by_id(unit_id: int) -> int:
    if unit_id < 0:
        return -1
    for i in range(units.size()):
        if int(units[i].get("id", -1)) == unit_id and float(units[i].get("hp", 0.0)) > 0.0:
            return i
    return -1


func _wall_incoming_damage_multiplier(unit: Dictionary) -> float:
    # Archers holding position behind an intact friendly wall take 25% less
    # incoming projectile damage. A destroyed wall immediately removes cover.
    if str(unit.get("kind", "")) != "archer":
        return 1.0
    var unit_position := Vector2(unit.get("pos", Vector2.ZERO))
    for building in buildings:
        if str(building.get("kind", "")) != "wall" or bool(building.get("enemy", false)) != bool(unit.get("enemy", false)):
            continue
        if float(building.get("hp", 0.0)) <= 0.0 or not bool(building.get("completed", false)):
            continue
        if unit_position.distance_to(Vector2(building.get("pos", Vector2.ZERO))) <= 82.0:
            return 0.75
    return 1.0

func _update_defensive_towers(delta: float) -> void:
    for building_index in range(buildings.size()):
        var tower: Dictionary = buildings[building_index]
        if str(tower.get("kind", "")) != "watchtower" or not bool(tower.get("completed", false)) or float(tower.get("hp", 0.0)) <= 0.0:
            continue
        var cooldown := maxf(0.0, float(tower.get("defense_cooldown", 0.0)) - maxf(0.0, delta))
        if cooldown > 0.0:
            tower["defense_cooldown"] = cooldown
            buildings[building_index] = tower
            continue
        var target_index := -1
        var nearest_distance := 300.0
        for unit_index in range(units.size()):
            var candidate: Dictionary = units[unit_index]
            if bool(candidate.get("neutral", false)) or bool(candidate.get("enemy", false)) == bool(tower.get("enemy", false)) or float(candidate.get("hp", 0.0)) <= 0.0:
                continue
            var distance := Vector2(tower["pos"]).distance_to(Vector2(candidate["pos"]))
            if distance < nearest_distance:
                nearest_distance = distance
                target_index = unit_index
        if target_index >= 0:
            var target: Dictionary = units[target_index]
            projectiles.append({
                "pos": Vector2(tower["pos"]) + (Vector2(target["pos"]) - Vector2(tower["pos"])).normalized() * 22.0,
                "target_id": int(target.get("id", -1)),
                "damage": 10.0,
                "speed": 340.0
            })
            tower["defense_cooldown"] = 1.8
        else:
            tower["defense_cooldown"] = 0.0
        buildings[building_index] = tower


func _siege_cover_damage_multiplier(unit: Dictionary) -> float:
    var position := Vector2(unit.get("pos", Vector2.ZERO))
    for tower in units:
        if str(tower.get("kind", "")) != "siege_tower" or bool(tower.get("enemy", false)) != bool(unit.get("enemy", false)) or float(tower.get("hp", 0.0)) <= 0.0:
            continue
        if int(tower.get("id", -1)) == int(unit.get("id", -2)):
            continue
        if position.distance_to(Vector2(tower.get("pos", Vector2.ZERO))) <= 78.0:
            return 0.85
    return 1.0


func _siege_tower_bridge_open(position: Vector2, target_position: Vector2, is_enemy: bool) -> bool:
    for tower in units:
        if str(tower.get("kind", "")) != "siege_tower" or bool(tower.get("enemy", false)) != is_enemy or float(tower.get("hp", 0.0)) <= 0.0:
            continue
        var tower_position := Vector2(tower.get("pos", Vector2.ZERO))
        if position.distance_to(tower_position) > 145.0:
            continue
        for wall in buildings:
            if str(wall.get("kind", "")) != "wall" or bool(wall.get("enemy", false)) == is_enemy or float(wall.get("hp", 0.0)) <= 0.0:
                continue
            var wall_position := Vector2(wall.get("pos", Vector2.ZERO))
            if tower_position.distance_to(wall_position) > 112.0:
                continue
            if target_position.distance_to(wall_position) > 480.0:
                continue
            var approach_side := position - wall_position
            var destination_side := target_position - wall_position
            if approach_side.dot(destination_side) < -900.0:
                return true
    return false


func _update_projectiles(delta: float) -> void:
    var remaining: Array[Dictionary] = []
    for projectile in projectiles:
        var target_id := int(projectile.get("target_id", -1))
        var target_index := _unit_index_by_id(target_id)
        if target_index < 0:
            continue
        var target: Dictionary = units[target_index]
        var target_position: Vector2 = target["pos"]
        var projectile_position: Vector2 = projectile["pos"]
        var distance := projectile_position.distance_to(target_position)
        var travel := float(projectile["speed"]) * delta
        if distance <= travel + 8.0:
            var incoming_damage := maxf(1.0, float(projectile["damage"]) - _effective_armor(target))
            incoming_damage *= _wall_incoming_damage_multiplier(target)
            incoming_damage *= _siege_cover_damage_multiplier(target)
            target["hp"] = float(target["hp"]) - incoming_damage
            target = UnitAnimState.on_take_hit(target)
            units[target_index] = target
        else:
            projectile["pos"] = projectile_position.move_toward(target_position, travel)
            remaining.append(projectile)
    projectiles = remaining


func _resolve_unit_collisions(minimum_distance: float = 26.0) -> void:
    # Spatial hashing limits checks to nearby cells instead of comparing every army pair.
    var cell_size := maxf(8.0, minimum_distance)
    for pass_index in range(16):
        var buckets: Dictionary = {}
        for unit_index in range(units.size()):
            if float(units[unit_index]["hp"]) <= 0.0:
                continue
            var unit_position: Vector2 = units[unit_index]["pos"]
            var cell := Vector2i(floori(unit_position.x / cell_size), floori(unit_position.y / cell_size))
            if not buckets.has(cell):
                buckets[cell] = []
            var bucket: Array = buckets[cell]
            bucket.append(unit_index)
            buckets[cell] = bucket

        var had_overlap := false
        for first in range(units.size()):
            if float(units[first]["hp"]) <= 0.0:
                continue
            var first_position: Vector2 = units[first]["pos"]
            var first_cell := Vector2i(floori(first_position.x / cell_size), floori(first_position.y / cell_size))
            for cell_x in range(first_cell.x - 1, first_cell.x + 2):
                for cell_y in range(first_cell.y - 1, first_cell.y + 2):
                    var nearby_cell := Vector2i(cell_x, cell_y)
                    if not buckets.has(nearby_cell):
                        continue
                    var nearby_units: Array = buckets[nearby_cell]
                    for second_value in nearby_units:
                        var second := int(second_value)
                        if second <= first or float(units[second]["hp"]) <= 0.0:
                            continue
                        var second_position: Vector2 = units[second]["pos"]
                        var difference := second_position - first_position
                        var distance := difference.length()
                        if distance >= minimum_distance:
                            continue
                        had_overlap = true
                        var direction: Vector2
                        if distance < 0.001:
                            var pair_angle: float = float(first * 37 + second * 19) * 0.37
                            direction = Vector2.RIGHT.rotated(pair_angle)
                        else:
                            direction = difference / distance
                        var correction := (minimum_distance - distance) * 0.5
                        first_position = _world_clamp(first_position - direction * correction)
                        second_position = _world_clamp(second_position + direction * correction)
                        units[first]["pos"] = first_position
                        units[second]["pos"] = second_position
        if not had_overlap:
            break


func _remove_dead_units() -> void:
    var remap := {}
    var survivors: Array[Dictionary] = []
    var enemy_combat_deaths := 0
    for old_index in range(units.size()):
        var dead_unit: Dictionary = units[old_index]
        if float(dead_unit["hp"]) > 0.0:
            remap[old_index] = survivors.size()
            survivors.append(dead_unit)
        elif not bool(dead_unit.get("neutral", false)):
            var death_event := {
                "id": next_morale_event_id,
                "pos": Vector2(dead_unit["pos"]),
                "enemy": bool(dead_unit["enemy"]),
                "time": game_time
            }
            next_morale_event_id += 1
            if bool(dead_unit.get("commander", false)):
                leader_death_events.append(death_event)
            else:
                recent_casualties.append(death_event)
            if bool(dead_unit.get("enemy", false)) and str(dead_unit.get("kind", "")) not in ["peasant", "caravan"]:
                enemy_combat_deaths += 1
    if enemy_combat_deaths > 0:
        _register_battle_captures(enemy_combat_deaths)

    for survivor_index in range(survivors.size()):
        var cached_target_index := int(survivors[survivor_index].get("combat_target_index", -1))
        if remap.has(cached_target_index):
            survivors[survivor_index]["combat_target_index"] = int(remap[cached_target_index])
        else:
            survivors[survivor_index]["combat_target_index"] = -1
            survivors[survivor_index]["target_scan_ready"] = false
            survivors[survivor_index]["target_scan_timer"] = 0.0

    var new_selection: Array[int] = []
    for old_index in selected:
        if remap.has(old_index):
            new_selection.append(int(remap[old_index]))

    units = survivors
    selected = new_selection
    population = 0
    var enemy_combat_alive := false
    for unit in units:
        if not unit["enemy"] and not bool(unit.get("neutral", false)):
            population += 1
        if bool(unit.get("enemy", false)) and str(unit.get("kind", "")) not in ["peasant", "caravan"] and float(unit.get("hp", 0.0)) > 0.0:
            enemy_combat_alive = true
    if not enemy_combat_alive and not field_victory_awarded:
        field_victory_awarded = true
        _on_field_victory_fame()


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


func _find_gather_node(from_pos: Vector2, preferred_type: String = "") -> int:
    var best := -1
    var best_distance := INF
    for i in range(resource_nodes.size()):
        var node: Dictionary = resource_nodes[i]
        if float(node.get("amount", 0.0)) <= 0.0:
            continue
        if preferred_type != "" and str(node.get("type", "")) != preferred_type:
            continue
        var distance := from_pos.distance_to(Vector2(node.get("pos", Vector2.ZERO)))
        if distance < best_distance:
            best_distance = distance
            best = i
    if best >= 0 or preferred_type == "":
        return best
    return _find_gather_node(from_pos, "")


func _resource_name(resource_type: String) -> String:
    match resource_type:
        "food": return "еду"
        "wood": return "дерево"
        "gold": return "золото"
        "stone": return "камень"
    return resource_type


func _nearest_enemy(index: int, radius: float) -> int:
    if index < 0 or index >= units.size():
        return -1
    var best := -1
    var best_score := radius
    var side: bool = units[index]["enemy"]
    var is_spearman := str(units[index]["kind"]) == "spear"
    var is_cavalry := _is_cavalry(str(units[index]["kind"]))
    for j in range(units.size()):
        if j == index or bool(units[j].get("neutral", false)) or bool(units[j]["enemy"]) == side or float(units[j]["hp"]) <= 0.0:
            continue
        if not side and FogRules.feature_enabled(world_features) and not _visible_enemy_ids.has(int(units[j].get("id", -1))):
            if not _is_position_visible_to_player(Vector2(units[j].get("pos", Vector2.ZERO))):
                continue
            _visible_enemy_ids[int(units[j].get("id", -1))] = true
        var distance: float = units[index]["pos"].distance_to(units[j]["pos"])
        var tactical_score := distance
        if is_spearman and _enemy_threatens_archer(j, side):
            tactical_score -= 180.0
        if is_cavalry and str(units[j]["kind"]) == "archer":
            tactical_score -= 100.0
        tactical_score -= _counter_target_bonus(str(units[index]["kind"]), str(units[j]["kind"]))
        tactical_score -= _focus_fire_bonus(units[j])
        if tactical_score < best_score:
            best_score = tactical_score
            best = j
    return best


func _nearest_contact_enemy(index: int, radius: float) -> int:
    # Contact-range threats are detectable even before fog-of-war visibility
    # updates, so archers can evade a melee unit that has reached their line.
    if index < 0 or index >= units.size():
        return -1
    var best := -1
    var best_distance := radius
    var side: bool = bool(units[index].get("enemy", false))
    for j in range(units.size()):
        if j == index or bool(units[j].get("neutral", false)):
            continue
        if bool(units[j].get("enemy", false)) == side or float(units[j].get("hp", 0.0)) <= 0.0:
            continue
        var distance := Vector2(units[index].get("pos", Vector2.ZERO)).distance_to(Vector2(units[j].get("pos", Vector2.ZERO)))
        if distance <= best_distance:
            best_distance = distance
            best = j
    return best


func _counter_target_bonus(attacker_kind: String, target_kind: String) -> float:
    if attacker_kind == "spear" and _is_cavalry(target_kind):
        return 95.0
    if _is_cavalry(attacker_kind) and target_kind == "archer":
        return 95.0
    if attacker_kind == "archer" and target_kind == "spear":
        return 95.0
    return 0.0


func _focus_fire_bonus(target: Dictionary) -> float:
    var max_hp: float = maxf(1.0, float(target.get("max_hp", target.get("hp", 1.0))))
    var health_ratio: float = clampf(float(target.get("hp", max_hp)) / max_hp, 0.0, 1.0)
    return (1.0 - health_ratio) * 90.0


func _is_cavalry(kind: String) -> bool:
    return CombatRules.is_cavalry(kind)


func _morale_damage_factor(unit: Dictionary) -> float:
    var morale := clampf(float(unit.get("morale", 100.0)), 0.0, 100.0)
    return lerpf(0.65, 1.15, morale / 100.0)


func _update_morale(unit_index: int, delta: float) -> void:
    if unit_index < 0 or unit_index >= units.size():
        return
    var unit: Dictionary = units[unit_index]
    if float(unit.get("hp", 0.0)) <= 0.0:
        return

    var morale := float(unit.get("morale", 100.0))
    var morale_loss_multiplier := ExperienceRules.morale_loss_multiplier(int(unit.get("xp_level", 0)))
    var fatigue_morale_penalty := FatigueRules.morale_penalty(float(unit.get("fatigue", 0.0)))
    var seen_events: Array = unit.get("morale_seen_events", [])
    var seen_leader_events: Array = unit.get("morale_seen_leader_events", [])
    var unit_position: Vector2 = unit["pos"]
    var unit_side := bool(unit["enemy"])

    for event in recent_casualties:
        var event_id := int(event["id"])
        if bool(event["enemy"]) != unit_side or seen_events.has(event_id):
            continue
        if unit_position.distance_to(Vector2(event["pos"])) <= 120.0:
            morale -= 8.0 * morale_loss_multiplier
            seen_events.append(event_id)

    for event in leader_death_events:
        var event_id := int(event["id"])
        if bool(event["enemy"]) != unit_side or seen_leader_events.has(event_id):
            continue
        if unit_position.distance_to(Vector2(event["pos"])) <= 400.0:
            morale -= 25.0 * morale_loss_multiplier
            seen_leader_events.append(event_id)

    var enemy_nearby := false
    if bool(unit.get("target_scan_ready", false)):
        var cached_target_index := int(unit.get("combat_target_index", -1))
        if cached_target_index >= 0 and cached_target_index < units.size():
            var cached_target: Dictionary = units[cached_target_index]
            if float(cached_target["hp"]) > 0.0 and bool(cached_target["enemy"]) != unit_side:
                enemy_nearby = unit_position.distance_to(Vector2(cached_target["pos"])) <= 160.0
    else:
        enemy_nearby = _nearest_enemy(unit_index, 160.0) >= 0
    if not enemy_nearby:
        morale += 10.0 * maxf(0.0, delta)
    if fatigue_morale_penalty > 0.0:
        morale -= fatigue_morale_penalty * maxf(0.0, delta) / 10.0

    unit["morale_seen_events"] = seen_events
    unit["morale_seen_leader_events"] = seen_leader_events
    unit["morale"] = clampf(morale, 0.0, 100.0)

    if float(unit["morale"]) < 25.0 and not bool(unit.get("morale_fleeing", false)):
        var nearest_enemy := _nearest_enemy(unit_index, 500.0)
        var flee_direction := Vector2.ZERO
        if nearest_enemy >= 0:
            flee_direction = (unit_position - Vector2(units[nearest_enemy]["pos"])).normalized()
        if flee_direction.length_squared() < 0.001:
            flee_direction = Vector2.LEFT if unit_side else Vector2.RIGHT
        unit["morale_fleeing"] = true
        unit["morale_flee_timer"] = 6.0
        unit["order"] = "retreat"
        unit["target"] = _world_clamp(unit_position + flee_direction * 420.0)
    units[unit_index] = unit


func _prune_morale_events() -> void:
    for i in range(recent_casualties.size() - 1, -1, -1):
        if game_time - float(recent_casualties[i]["time"]) > 8.0:
            recent_casualties.remove_at(i)
    for i in range(leader_death_events.size() - 1, -1, -1):
        if game_time - float(leader_death_events[i]["time"]) > 8.0:
            leader_death_events.remove_at(i)


func _is_flanking_position(attacker_index: int, defender_index: int) -> bool:
    if attacker_index < 0 or attacker_index >= units.size() or defender_index < 0 or defender_index >= units.size():
        return false
    if str(units[attacker_index]["kind"]) != "batyr":
        return false
    var attacker_position: Vector2 = units[attacker_index]["pos"]
    var defender_position: Vector2 = units[defender_index]["pos"]
    var attack_direction := (defender_position - attacker_position).normalized()
    for ally_index in range(units.size()):
        if ally_index == attacker_index or ally_index == defender_index:
            continue
        var ally: Dictionary = units[ally_index]
        if bool(ally["enemy"]) != bool(units[attacker_index]["enemy"]) or float(ally["hp"]) <= 0.0:
            continue
        var relative_position: Vector2 = Vector2(ally["pos"]) - defender_position
        if relative_position.length() <= 120.0 and relative_position.dot(attack_direction) > 0.0:
            return true
    return false


func _is_steppe(position: Vector2) -> bool:
    return (position.x <= 1750.0 and position.y >= 1800.0) or (position.x >= 2110.0 and position.x <= 2420.0)


func _is_mountain(position: Vector2) -> bool:
    return Rect2(Vector2(2420.0, 900.0), Vector2(500.0, 720.0)).has_point(position)


func _terrain_speed_multiplier(kind: String, position: Vector2, is_enemy: bool = false) -> float:
    # Combine the cavalry's steppe bonus with the regional road/terrain
    # modifier instead of replacing the map modifier with a flat multiplier.
    var terrain_multiplier := WorldMapRules.terrain_speed_at(position)
    if not is_enemy and _is_cavalry(kind) and _is_steppe(position):
        terrain_multiplier *= 1.15
    return terrain_multiplier


func _effective_armor(unit: Dictionary) -> float:
    var armor := float(unit.get("armor", 0.0))
    if not bool(unit.get("enemy", false)) and _is_cavalry(str(unit.get("kind", ""))) and _is_mountain(Vector2(unit.get("pos", Vector2.ZERO))):
        armor *= 1.10
    return armor


func _cavalry_attack_damage(attacker: Dictionary, defender: Dictionary, flank_bonus: bool = false) -> float:
    var defender_armor := _effective_armor(defender)
    var is_cav := CombatRules.is_cavalry(str(attacker.get("kind", "")))
    var charge_meter := float(attacker.get("charge_meter", 0.0))
    var charge_mult := CombatRules.charge_damage_multiplier(charge_meter, is_cav)
    if is_cav and charge_meter >= CombatRules.CHARGE_BONUS_THRESHOLD and float(attacker.get("charge_cooldown", 0.0)) <= 0.0:
        attacker["charge_meter"] = CombatRules.consume_charge_on_hit(charge_meter, true)
        attacker["charge_cooldown"] = 4.0
        charge_mult = 1.75
    var flank_mult := CombatRules.batyr_flank_multiplier(str(attacker.get("kind", "")), flank_bonus)
    return CombatRules.melee_damage(float(attacker.get("attack", 1.0)), defender_armor, charge_mult, flank_mult)


func _enemy_threatens_archer(enemy_index: int, side: bool) -> bool:
    var enemy_position: Vector2 = units[enemy_index]["pos"]
    for ally_index in range(units.size()):
        if ally_index == enemy_index or bool(units[ally_index]["enemy"]) != side:
            continue
        if float(units[ally_index]["hp"]) <= 0.0 or str(units[ally_index]["kind"]) != "archer":
            continue
        if enemy_position.distance_to(units[ally_index]["pos"]) <= 220.0:
            return true
    return false


func _assign_enemy_workers() -> void:
    # Reassign idle workers when a field, grove, or mine is exhausted.
    # Resource priorities react to the treasury while a worker-load penalty
    # prevents all available workers from abandoning one resource for another.
    var worker_counts := {"food": 0, "wood": 0, "gold": 0}
    for unit in units:
        if not bool(unit.get("enemy", false)) or str(unit.get("kind", "")) != "peasant" or float(unit.get("hp", 0.0)) <= 0.0:
            continue
        var node_index := int(unit.get("gather_node", -1))
        if str(unit.get("order", "idle")) == "gather" and node_index >= 3 and node_index < resource_nodes.size() and float(resource_nodes[node_index]["amount"]) > 0.0:
            var active_type := str(resource_nodes[node_index]["type"])
            worker_counts[active_type] = int(worker_counts.get(active_type, 0)) + 1

    for worker_index in range(units.size()):
        var worker: Dictionary = units[worker_index]
        if not bool(worker.get("enemy", false)) or str(worker.get("kind", "")) != "peasant" or float(worker.get("hp", 0.0)) <= 0.0 or str(worker.get("order", "idle")) == "build":
            continue
        var current_node := int(worker.get("gather_node", -1))
        var current_valid := str(worker.get("order", "idle")) == "gather" and current_node >= 3 and current_node < resource_nodes.size() and float(resource_nodes[current_node]["amount"]) > 0.0
        if current_valid:
            continue

        var best_type := ""
        var best_score := INF
        for resource_type in ["food", "wood", "gold"]:
            var target_stock := 360.0 if resource_type == "food" else (240.0 if resource_type == "wood" else 180.0)
            var score := float(enemy_resources[resource_type]) / target_stock + float(worker_counts[resource_type]) * 0.5
            var source_available := false
            for node_index in range(3, resource_nodes.size()):
                if str(resource_nodes[node_index]["type"]) == resource_type and float(resource_nodes[node_index]["amount"]) > 0.0:
                    source_available = true
                    break
            if source_available and score < best_score:
                best_score = score
                best_type = resource_type

        if best_type == "":
            continue
        var best_node := -1
        var best_distance := INF
        for node_index in range(3, resource_nodes.size()):
            var node: Dictionary = resource_nodes[node_index]
            if str(node["type"]) != best_type or float(node["amount"]) <= 0.0:
                continue
            var distance: float = Vector2(worker["pos"]).distance_to(Vector2(node["pos"]))
            if distance < best_distance:
                best_distance = distance
                best_node = node_index
        if best_node >= 0:
            worker["order"] = "gather"
            worker["gather_node"] = best_node
            worker["gather_timer"] = 0.0
            worker["target"] = resource_nodes[best_node]["pos"]
            units[worker_index] = worker
            worker_counts[best_type] = int(worker_counts[best_type]) + 1


func _ai_tick() -> void:
    _assign_enemy_workers()
    _try_enemy_rebuild_barracks()
    var palace_threat_index := _nearest_player_to(Vector2(3500.0, 900.0), 520.0)
    var enemy_army := 0
    var player_army := 0
    var enemy_frontline := _enemy_frontline_count()
    for living_unit in units:
        if float(living_unit.get("hp", 0.0)) <= 0.0 or str(living_unit.get("kind", "")) == "peasant" or bool(living_unit.get("tribe_raider", false)):
            continue
        if bool(living_unit.get("enemy", false)):
            enemy_army += 1
        else:
            player_army += 1
    var low_resources := int(enemy_resources.get("food", 0)) < 80 or int(enemy_resources.get("gold", 0)) < 40
    enemy_stance = StrategyRules.choose_ai_stance(enemy_army, player_army, palace_threat_index >= 0, low_resources)
    var enemy_engage_distance := StrategyRules.engage_distance_for_stance(enemy_stance)
    for unit_index in range(units.size()):
        var unit: Dictionary = units[unit_index]
        if not bool(unit["enemy"]) or float(unit["hp"]) <= 0.0 or bool(unit.get("tribe_raider", false)):
            continue
        if str(unit["kind"]) == "peasant":
            units[unit_index] = unit
            continue
        if palace_threat_index >= 0:
            unit["reserve"] = false
            unit["target"] = units[palace_threat_index]["pos"]
            unit["order"] = "attack_move"
            units[unit_index] = unit
            continue
        if bool(unit.get("reserve", false)):
            var reserve_flank_threat := _enemy_flank_threat_index(unit_index, 520.0)
            if reserve_flank_threat >= 0:
                unit["reserve"] = false
                unit["target"] = units[reserve_flank_threat]["pos"]
                unit["order"] = "attack_move"
                units[unit_index] = unit
                continue
            if enemy_frontline >= _enemy_reserve_deploy_threshold():
                continue
            unit["reserve"] = false
            unit["target"] = _enemy_formation_target(str(unit["kind"]), unit_index)
            unit["order"] = "attack_move"
            units[unit_index] = unit
            continue
        if str(unit.get("kind", "")) == "archer" and not bool(unit.get("retreated", false)):
            # Ranged defenders hold the wall line instead of marching into melee.
            unit["reserve"] = false
            unit["order"] = "idle"
            unit["target"] = unit["pos"]
            unit["combat_target_index"] = -1
            unit["target_scan_ready"] = false
            unit["target_scan_timer"] = 0.0
            units[unit_index] = unit
            continue
        if not bool(unit.get("retreated", false)) and unit["order"] in ["idle", "attack_move"]:
            if enemy_stance in ["hold", "defensive"] and palace_threat_index < 0:
                unit["target"] = _enemy_formation_target(str(unit["kind"]), unit_index)
                unit["order"] = "attack_move" if unit["pos"].distance_to(Vector2(3500.0, 900.0)) > 90.0 else "idle"
            elif unit["pos"].distance_to(START_POSITION) > 60.0:
                var focus_target := _nearest_player_to(Vector2(unit["pos"]), enemy_engage_distance)
                if focus_target >= 0:
                    unit["target"] = units[focus_target]["pos"]
                    unit["order"] = "attack_move"
                else:
                    unit["target"] = _enemy_formation_target(str(unit["kind"]), unit_index)
                    unit["order"] = "attack_move"
        if str(unit["kind"]) == "spear" and not bool(unit.get("retreated", false)):
            var flank_threat := _enemy_flank_threat_index(unit_index, 520.0)
            if flank_threat >= 0:
                unit["target"] = _enemy_flank_guard_position(unit_index, flank_threat)
                unit["order"] = "attack_move"
            else:
                var guard_target := _enemy_archer_guard_position(unit_index)
                if guard_target != Vector2.ZERO:
                    unit["target"] = guard_target
                    unit["order"] = "attack_move"
        elif _is_cavalry(str(unit["kind"])) and not bool(unit.get("retreated", false)):
            var counterattack_target := _enemy_cavalry_counterattack_target(unit_index, 520.0)
            if counterattack_target >= 0:
                unit["target"] = units[counterattack_target]["pos"]
                unit["order"] = "attack_move"
        units[unit_index] = unit

    _try_enemy_build_stable(enemy_army)
    var enemy_army_cap := 16 if _has_completed_enemy_building("stable") else 12
    if enemy_army + enemy_recruitment_queue.size() < enemy_army_cap and _has_completed_enemy_building("barracks"):
        var recruit_kind := _choose_enemy_recruit()
        var recruit_data: Dictionary = defs[recruit_kind]
        var cost: Array = recruit_data.get("cost", [0, 0, 0])
        if enemy_resources["food"] >= cost[0] and enemy_resources["wood"] >= cost[1] and enemy_resources["gold"] >= cost[2]:
            enemy_resources["food"] -= cost[0]
            enemy_resources["wood"] -= cost[1]
            enemy_resources["gold"] -= cost[2]
            enemy_recruitment_queue.append({
                "kind": recruit_kind,
                "remaining": float(recruit_data.get("train_time", 8.0))
            })


func _try_enemy_build_stable(enemy_army: int) -> void:
    if enemy_army < 12 or _has_enemy_building("stable") or not _has_completed_enemy_building("barracks"):
        return
    var stable_data: Dictionary = building_defs.get("stable", {})
    var stable_cost: Array = stable_data.get("cost", [0, 120, 80])
    if int(enemy_resources["wood"]) < int(stable_cost[1]) or int(enemy_resources["gold"]) < int(stable_cost[2]):
        return
    var builder_index := -1
    # Keep the food supply running: prefer a wood/gold worker over the food gatherer.
    for i in range(units.size()):
        var candidate: Dictionary = units[i]
        if not bool(candidate["enemy"]) or str(candidate["kind"]) != "peasant" or float(candidate["hp"]) <= 0.0 or str(candidate["order"]) == "build":
            continue
        var gather_index := int(candidate.get("gather_node", -1))
        if str(candidate["order"]) == "gather" and gather_index >= 0 and gather_index < resource_nodes.size() and str(resource_nodes[gather_index]["type"]) == "food":
            continue
        builder_index = i
        break
    # If all workers currently feed the city, allow one to leave food gathering
    # when the food reserve is healthy; otherwise the stable can deadlock forever.
    if builder_index < 0 and int(enemy_resources["food"]) >= 200:
        for i in range(units.size()):
            var candidate: Dictionary = units[i]
            if bool(candidate["enemy"]) and str(candidate["kind"]) == "peasant" and float(candidate["hp"]) > 0.0 and str(candidate["order"]) != "build":
                builder_index = i
                break
    if builder_index < 0:
        return
    var build_position := Vector2(3220.0, 1260.0)
    if _building_at(build_position, 115.0) >= 0:
        return
    enemy_resources["wood"] -= int(stable_cost[1])
    enemy_resources["gold"] -= int(stable_cost[2])
    var building_id := _add_building("stable", build_position, true, false)
    if building_id < 0:
        enemy_resources["wood"] += int(stable_cost[1])
        enemy_resources["gold"] += int(stable_cost[2])
        return
    units[builder_index]["order"] = "build"
    units[builder_index]["target"] = build_position
    units[builder_index]["build_id"] = building_id
    _set_status("Бухара строит конюшню: противник расширяет армию.")


func _has_enemy_building(kind: String) -> bool:
    for building in buildings:
        if bool(building["enemy"]) and str(building["kind"]) == kind and float(building["hp"]) > 0.0:
            return true
    return false


func _has_completed_enemy_building(kind: String) -> bool:
    for building in buildings:
        if bool(building["enemy"]) and str(building["kind"]) == kind and bool(building["completed"]) and float(building["hp"]) > 0.0:
            return true
    return false


func _try_enemy_rebuild_barracks() -> void:
    if _has_enemy_building("barracks"):
        return
    var barracks_data: Dictionary = building_defs.get("barracks", {})
    var barracks_cost: Array = barracks_data.get("cost", [0, 150, 0])
    if int(enemy_resources["wood"]) < int(barracks_cost[1]):
        return
    var builder_index := -1
    for i in range(units.size()):
        if bool(units[i]["enemy"]) and str(units[i]["kind"]) == "peasant" and float(units[i]["hp"]) > 0.0 and str(units[i]["order"]) != "build":
            builder_index = i
            break
    if builder_index < 0:
        return
    var build_position := Vector2(3210.0, 1120.0)
    if _building_at(build_position, 110.0) >= 0:
        return
    enemy_resources["wood"] -= int(barracks_cost[1])
    var building_id := _add_building("barracks", build_position, true, false)
    if building_id < 0:
        enemy_resources["wood"] += int(barracks_cost[1])
        return
    units[builder_index]["order"] = "build"
    units[builder_index]["target"] = build_position
    units[builder_index]["build_id"] = building_id


func _nearest_player_to(position: Vector2, radius: float) -> int:
    var best_index := -1
    var best_distance := radius
    for i in range(units.size()):
        var unit: Dictionary = units[i]
        if bool(unit["enemy"]) or float(unit["hp"]) <= 0.0 or str(unit["kind"]) == "peasant":
            continue
        var distance := Vector2(unit["pos"]).distance_to(position)
        if distance < best_distance:
            best_distance = distance
            best_index = i
    return best_index


func _enemy_flank_guard_position(spear_index: int, threat_index: int) -> Vector2:
    var threat_position: Vector2 = units[threat_index]["pos"]
    var spear_position: Vector2 = units[spear_index]["pos"]
    var defensive_position: Vector2 = spear_position.lerp(threat_position, 0.48)
    defensive_position.y += -24.0 if spear_index % 2 == 0 else 24.0
    return _world_clamp(defensive_position)


func _enemy_flank_threat_index(cavalry_index: int, radius: float) -> int:
    var cavalry_position: Vector2 = units[cavalry_index]["pos"]
    var best_index := -1
    var best_distance := radius
    for i in range(units.size()):
        var threat: Dictionary = units[i]
        if bool(threat.get("enemy", false)) or float(threat.get("hp", 0.0)) <= 0.0:
            continue
        var threat_position: Vector2 = threat["pos"]
        if threat_position.x < START_POSITION.x + 450.0 or absf(threat_position.y - START_POSITION.y) < 120.0:
            continue
        var distance := cavalry_position.distance_to(threat_position)
        if distance < best_distance:
            best_distance = distance
            best_index = i
    return best_index


func _enemy_cavalry_counterattack_target(cavalry_index: int, radius: float) -> int:
    if cavalry_index < 0 or cavalry_index >= units.size() or not _is_cavalry(str(units[cavalry_index].get("kind", ""))):
        return -1
    var cavalry_position: Vector2 = units[cavalry_index]["pos"]
    var best_index := -1
    var best_score := INF
    for threat_index in range(units.size()):
        var threat: Dictionary = units[threat_index]
        if bool(threat.get("enemy", false)) or bool(threat.get("neutral", false)) or float(threat.get("hp", 0.0)) <= 0.0 or str(threat.get("kind", "")) == "peasant":
            continue
        var threat_position: Vector2 = threat["pos"]
        if threat_position.x < START_POSITION.x + 450.0 or absf(threat_position.y - START_POSITION.y) < 120.0:
            continue
        var distance := cavalry_position.distance_to(threat_position)
        if distance > radius:
            continue
        var tactical_priority := 0.0
        if _is_cavalry(str(threat.get("kind", ""))):
            tactical_priority += 170.0
        if str(threat.get("kind", "")) == "archer" and _enemy_threatens_archer(threat_index, true):
            tactical_priority += 130.0
        else:
            for ally in units:
                if not bool(ally.get("enemy", false)) or float(ally.get("hp", 0.0)) <= 0.0 or str(ally.get("kind", "")) != "archer":
                    continue
                if threat_position.distance_to(Vector2(ally["pos"])) <= 240.0:
                    tactical_priority += 105.0
                    break
        var score := distance - tactical_priority
        if score < best_score:
            best_score = score
            best_index = threat_index
    return best_index


func _enemy_archer_guard_position(guard_index: int) -> Vector2:
    var archer_index := -1
    var nearest_distance := INF
    for i in range(units.size()):
        var ally: Dictionary = units[i]
        if not bool(ally.get("enemy", false)) or float(ally.get("hp", 0.0)) <= 0.0 or str(ally.get("kind", "")) != "archer":
            continue
        var distance: float = Vector2(units[guard_index]["pos"]).distance_to(Vector2(ally["pos"]))
        if distance < nearest_distance:
            nearest_distance = distance
            archer_index = i
    if archer_index < 0:
        return Vector2.ZERO
    var archer_position: Vector2 = units[archer_index]["pos"]
    var screen_direction := (START_POSITION - archer_position).normalized()
    if screen_direction.length_squared() < 0.001:
        screen_direction = Vector2.LEFT
    var side_offset := -1.0 if guard_index % 2 == 0 else 1.0
    return _world_clamp(archer_position + screen_direction * 95.0 + Vector2(0.0, side_offset * 28.0))


func _enemy_frontline_count() -> int:
    var count := 0
    for unit in units:
        if bool(unit.get("enemy", false)) and not bool(unit.get("tribe_raider", false)) and float(unit.get("hp", 0.0)) > 0.0 and str(unit.get("kind", "")) == "spear" and not bool(unit.get("retreated", false)):
            count += 1
    return count


func _enemy_reserve_deploy_threshold() -> int:
    return 2


func _enemy_formation_target(kind: String, unit_index: int) -> Vector2:
    if _is_cavalry(kind):
        var flank_side: float = -1.0 if unit_index % 2 == 0 else 1.0
        return _world_clamp(START_POSITION + Vector2(150.0, flank_side * 230.0))
    if kind == "archer":
        var archer_lane: float = float((unit_index % 3) - 1) * 65.0
        return _world_clamp(START_POSITION + Vector2(250.0, archer_lane))
    if kind == "spear":
        var spear_lane: float = (float(unit_index % 4) - 1.5) * 55.0
        return _world_clamp(START_POSITION + Vector2(55.0, spear_lane))
    return _world_clamp(START_POSITION + Vector2(135.0, 0.0))


func _choose_enemy_recruit() -> String:
    var enemy_spears := 0
    var enemy_archers := 0
    var enemy_cavalry := 0
    var player_archers := 0
    var player_frontline := 0
    for unit in units:
        if float(unit["hp"]) <= 0.0:
            continue
        var kind := str(unit["kind"])
        if bool(unit["enemy"]) and not bool(unit.get("tribe_raider", false)):
            if kind == "spear":
                enemy_spears += 1
            elif kind == "archer":
                enemy_archers += 1
            elif _is_cavalry(kind):
                enemy_cavalry += 1
        elif kind == "archer":
            player_archers += 1
        elif kind not in ["peasant", "caravan"]:
            player_frontline += 1

    # Keep Bukhara's documented opening composition before introducing counters.
    if enemy_spears < 8:
        return "spear"
    if enemy_archers < 4:
        return "archer"

    # Once the stable is completed, answer a ranged-heavy player army with cavalry.
    if _has_completed_enemy_building("stable") and player_archers >= 4 and enemy_cavalry < 4:
        return "jigit"
    if _has_completed_enemy_building("stable") and player_frontline >= 8 and enemy_cavalry < 2:
        return "batyr"
    return "spear"


func _is_inside_enemy_city(position: Vector2) -> bool:
    return Rect2(Vector2(3200.0, 650.0), Vector2(750.0, 750.0)).has_point(position)


func _update_slave_economy(delta: float) -> void:
    if not SlavesRules.feature_enabled(world_features):
        return
    if slaves_on_mine <= 0 and player_slaves > 0:
        slaves_on_mine = player_slaves
    var gold_per_second := SlavesRules.mine_gold_per_second(slaves_on_mine)
    if gold_per_second > 0.0:
        var accumulated := float(resources.get("_slave_gold_remainder", 0.0)) + gold_per_second * delta
        var whole_gold := int(floor(accumulated))
        resources["gold"] = int(resources.get("gold", 0)) + whole_gold
        resources["_slave_gold_remainder"] = accumulated - float(whole_gold)


func _update_fertility(delta: float) -> void:
    if not FertilityRules.feature_enabled(world_features):
        return
    if irrigation_timer > 0.0:
        var step: Dictionary = FertilityRules.tick_irrigation(irrigation_timer, region_fertility, delta)
        irrigation_timer = float(step["timer"])
        region_fertility = float(step["fertility"])
        if bool(step.get("completed", false)):
            _set_status("Ирригация завершена. Плодородие: %d" % int(region_fertility))


func _is_night_time() -> bool:
    return NightRules.feature_enabled(world_features) and NightRules.is_night(night_elapsed)


func _begin_irrigation() -> void:
    if not FertilityRules.feature_enabled(world_features):
        _set_status("Ирригация отключена.")
        return
    if irrigation_timer > 0.0:
        _set_status("Ирригация уже идёт (%.0f с)." % irrigation_timer)
        return
    var wood := int(resources.get("wood", 0))
    var stone := int(resources.get("stone", 0))
    if not FertilityRules.can_irrigate(wood, stone, false):
        _set_status("Нужно 400 дерева и 200 камня для ирригации.")
        return
    var started: Dictionary = FertilityRules.start_irrigation(wood, stone)
    if not bool(started.get("accepted", false)):
        _set_status("Не удалось начать ирригацию.")
        return
    resources["wood"] = int(started["wood"])
    resources["stone"] = int(started["stone"])
    irrigation_timer = float(started["timer"])
    _set_status("Ирригация начата (40 с).")
    _refresh_hud()


func _hire_spy() -> void:
    if not SpiesRules.feature_enabled(world_features):
        _set_status("Шпионаж ещё не доступен.")
        return
    if player_has_spy:
        _set_status("Шпион уже нанят.")
        return
    var result: Dictionary = SpiesRules.hire(int(resources.get("gold", 0)))
    if not bool(result.get("accepted", false)):
        _set_status("Нужно 80 золота и свободный слот шпиона.")
        return
    resources["gold"] = int(result["gold"])
    player_has_spy = true
    _set_status("Шпион нанят (−80 золота).")
    _refresh_hud()


func _fame_enabled() -> bool:
    return FameRules.feature_enabled(world_features)


func _on_field_victory_fame() -> void:
    if not _fame_enabled():
        return
    player_fame = FameRules.add_field_victory(player_fame)
    player_epithet = FameRules.pick_epithet(player_fear, player_respect, cavalry_wins, 0, player_epithet)


func _on_city_capture_fame() -> void:
    if not _fame_enabled():
        return
    player_fame = FameRules.add_city_capture(player_fame)
    player_epithet = FameRules.pick_epithet(player_fear, player_respect, cavalry_wins, 0, player_epithet)


func _prisoners_enabled() -> bool:
    return PrisonersRules.feature_enabled(world_features)


func _register_battle_captures(defeated_survivors: int) -> void:
    if not _prisoners_enabled() or defeated_survivors <= 0:
        return
    var gained := PrisonersRules.capture_from_casualties(defeated_survivors, battle_captures)
    if gained <= 0:
        return
    battle_captures += gained
    player_prisoners += gained
    _set_status("В плен взято: %d (всего пленных: %d)" % [gained, player_prisoners])
    _refresh_hud()


func _resolve_prisoners(action: String) -> void:
    if not _prisoners_enabled() or player_prisoners <= 0:
        _set_status("Нет пленных.")
        return
    match action:
        "execute":
            var result: Dictionary = PrisonersRules.execute(player_prisoners, player_fear, player_respect)
            if bool(result.get("accepted", false)):
                player_prisoners = 0
                player_fear = float(result["fear"])
                player_respect = float(result["respect"])
                _set_status("Пленные казнены. Страх вырос, уважение упало.")
        "release":
            var release_result: Dictionary = PrisonersRules.release(player_prisoners, player_respect)
            if bool(release_result.get("accepted", false)):
                player_prisoners = 0
                player_respect = float(release_result["respect"])
                _set_status("Пленные отпущены. Уважение выросло.")
        "enslave":
            var enslave_result: Dictionary = PrisonersRules.enslave(player_prisoners, player_slaves)
            if bool(enslave_result.get("accepted", false)):
                player_prisoners = 0
                player_slaves = int(enslave_result["slaves"])
                _set_status("Пленные обращены в рабов: %d" % player_slaves)
        "recruit":
            var recruit_result: Dictionary = PrisonersRules.recruit(player_prisoners, int(resources.get("gold", 0)))
            if bool(recruit_result.get("accepted", false)):
                var recruited := int(recruit_result["recruited"])
                resources["gold"] = int(recruit_result["gold"])
                player_prisoners = 0
                for i in range(recruited):
                    _spawn("spear", START_POSITION + Vector2(20.0 * float(i), 20.0), false)
                    var unit_index := units.size() - 1
                    units[unit_index]["morale"] = float(recruit_result.get("morale", 50.0))
                _set_status("Завербовано бывших пленных: %d" % recruited)
            else:
                _set_status("Не хватает золота на вербовку (20 за голову).")
        _:
            return
    _refresh_hud()
    queue_redraw()


func _check_end() -> void:
    var enemy_combat_in_city := false
    for unit in units:
        if bool(unit["enemy"]) and not bool(unit.get("tribe_raider", false)) and str(unit["kind"]) != "peasant" and float(unit["hp"]) > 0.0 and _is_inside_enemy_city(Vector2(unit["pos"])):
            enemy_combat_in_city = true
            break

    var player_aul_alive := true
    for building in buildings:
        if str(building["kind"]) == "aul" and not bool(building["enemy"]) and float(building["hp"]) <= 0.0:
            player_aul_alive = false
    if not player_aul_alive:
        game_over = true
        _set_status("Поражение! Аил разрушен.")
    else:
        var palace_destroyed := true
        for building in buildings:
            if str(building["kind"]) == "palace" and bool(building.get("enemy", false)) and float(building["hp"]) > 0.0:
                palace_destroyed = false
        if palace_destroyed and not enemy_combat_in_city and not bool(city_state.get("captured", false)):
            _capture_city_by_conquest()


func _screen_to_world(screen_position: Vector2) -> Vector2:
    return (screen_position - get_viewport_rect().size * 0.5) / camera_zoom + camera_pos


func _set_camera_zoom(next_zoom: float, anchor_screen: Vector2) -> void:
    var world_anchor := _screen_to_world(anchor_screen)
    camera_zoom = clampf(next_zoom, CAMERA_MIN_ZOOM, CAMERA_MAX_ZOOM)
    camera_pos = world_anchor - (anchor_screen - get_viewport_rect().size * 0.5) / camera_zoom
    _clamp_camera()
    queue_redraw()


func _zoom_camera_step(multiplier: float) -> void:
    var viewport_center := get_viewport_rect().size * 0.5
    _set_camera_zoom(camera_zoom * multiplier, viewport_center)


func _reset_camera() -> void:
    camera_pos = Vector2(650.0, 3000.0)
    camera_zoom = 1.0
    _clamp_camera()
    queue_redraw()


func _terrain_waypoint(from_position: Vector2, target_position: Vector2) -> Vector2:
    var river_left := 1750.0
    var river_right := 2110.0
    var crosses_river := (from_position.x < river_left and target_position.x > river_right) or (from_position.x > river_right and target_position.x < river_left)
    if crosses_river:
        var ford_center := Vector2(1930.0, 2065.0)
        if from_position.distance_to(ford_center) > 85.0:
            return ford_center
    return target_position


func _build_navigation_grid() -> void:
    navigation_grid = AStarGrid2D.new()
    navigation_grid.region = Rect2i(0, 0, 96, 96)
    navigation_grid.cell_size = Vector2(64.0, 64.0)
    navigation_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
    navigation_grid.update()

    var river := Rect2(Vector2(1750.0, 0.0), Vector2(360.0, WORLD_SIZE.y))
    var ford := Rect2(Vector2(1740.0, 1940.0), Vector2(380.0, 250.0))
    var mountain_range := Rect2(Vector2(2420.0, 900.0), Vector2(500.0, 720.0))
    var mountain_pass := Rect2(Vector2(2600.0, 1450.0), Vector2(180.0, 170.0))
    for x in range(96):
        for y in range(96):
            var center := Vector2(float(x) * 64.0 + 32.0, float(y) * 64.0 + 32.0)
            var blocked_river := river.has_point(center) and not ford.has_point(center)
            var blocked_mountain := mountain_range.has_point(center) and not mountain_pass.has_point(center)
            if blocked_river or blocked_mountain:
                navigation_grid.set_point_solid(Vector2i(x, y), true)


func _refresh_siege_navigation() -> void:
    if navigation_grid == null:
        return
    var river := Rect2(Vector2(1750.0, 0.0), Vector2(360.0, WORLD_SIZE.y))
    var ford := Rect2(Vector2(1740.0, 1940.0), Vector2(380.0, 250.0))
    var mountain_range := Rect2(Vector2(2420.0, 900.0), Vector2(500.0, 720.0))
    var mountain_pass := Rect2(Vector2(2600.0, 1450.0), Vector2(180.0, 170.0))
    for x in range(96):
        for y in range(96):
            var cell := Vector2i(x, y)
            var center := Vector2(float(x) * 64.0 + 32.0, float(y) * 64.0 + 32.0)
            var blocked := (river.has_point(center) and not ford.has_point(center)) or (mountain_range.has_point(center) and not mountain_pass.has_point(center))
            if not blocked:
                for building in buildings:
                    if str(building.get("kind", "")) == "wall" and bool(building.get("enemy", false)) and float(building.get("hp", 0.0)) > 0.0:
                        var wall_position: Vector2 = building.get("pos", Vector2.ZERO)
                        var wall_axis := Vector2.RIGHT.rotated(float(building.get("rotation", 0.0)))
                        var wall_offset := center - wall_position
                        if absf(wall_offset.dot(wall_axis)) <= 66.0 and absf(wall_offset.dot(wall_axis.orthogonal())) <= 50.0:
                            blocked = true
                            break
            navigation_grid.set_point_solid(cell, blocked)
    navigation_path_cache.clear()


func _world_to_grid(position: Vector2) -> Vector2i:
    return Vector2i(
        clampi(floori(position.x / 64.0), 0, 95),
        clampi(floori(position.y / 64.0), 0, 95)
    )


func _nearest_walkable_cell(origin: Vector2i) -> Vector2i:
    if navigation_grid == null or not navigation_grid.is_point_solid(origin):
        return origin
    for radius in range(1, 9):
        for x in range(-radius, radius + 1):
            for y in range(-radius, radius + 1):
                if abs(x) != radius and abs(y) != radius:
                    continue
                var candidate := origin + Vector2i(x, y)
                if candidate.x < 0 or candidate.x >= 96 or candidate.y < 0 or candidate.y >= 96:
                    continue
                if not navigation_grid.is_point_solid(candidate):
                    return candidate
    return origin


func _find_path(from_position: Vector2, target_position: Vector2) -> Array[Vector2]:
    if navigation_grid == null:
        return [target_position]
    var start_cell := _nearest_walkable_cell(_world_to_grid(from_position))
    var original_target_cell := _world_to_grid(target_position)
    var target_was_blocked := navigation_grid.is_point_solid(original_target_cell)
    var target_cell := _nearest_walkable_cell(original_target_cell)
    if start_cell == target_cell:
        if target_was_blocked:
            return [Vector2(float(start_cell.x) * 64.0 + 32.0, float(start_cell.y) * 64.0 + 32.0)]
        return [target_position]

    var cache_key := "%d:%d>%d:%d" % [start_cell.x, start_cell.y, target_cell.x, target_cell.y]
    if navigation_path_cache.has(cache_key):
        var cached_path: Array = navigation_path_cache[cache_key]
        var cached_copy: Array[Vector2] = []
        for cached_point in cached_path:
            cached_copy.append(cached_point)
        return cached_copy

    var cell_path: Array[Vector2i] = navigation_grid.get_id_path(start_cell, target_cell)
    var world_path: Array[Vector2] = []
    for cell in cell_path:
        world_path.append(Vector2(float(cell.x) * 64.0 + 32.0, float(cell.y) * 64.0 + 32.0))
    if world_path.is_empty():
        return []
    if navigation_path_cache.size() >= 2048:
        navigation_path_cache.clear()
    navigation_path_cache[cache_key] = world_path.duplicate()
    return world_path


func _move_with_terrain(position: Vector2, target_position: Vector2, speed: float, delta: float, unit_kind: String = "", is_enemy: bool = false) -> Vector2:
    var effective_speed := speed * _terrain_speed_multiplier(unit_kind, position, is_enemy)
    if unit_kind != "siege_tower" and _siege_tower_bridge_open(position, target_position, is_enemy):
        return _world_clamp(position.move_toward(target_position, effective_speed * delta))
    var target_cell := _world_to_grid(target_position)
    var target_blocked := navigation_grid != null and navigation_grid.is_point_solid(target_cell)
    if _world_to_grid(position) == target_cell and not target_blocked:
        return _world_clamp(position.move_toward(target_position, effective_speed * delta))
    var path := _find_path(position, target_position)
    if path.is_empty():
        return position
    var waypoint: Vector2 = path[path.size() - 1] if target_blocked else target_position
    for candidate in path:
        if position.distance_to(candidate) > 18.0:
            waypoint = candidate
            break
    if waypoint.distance_to(target_position) < 48.0 and not target_blocked:
        waypoint = target_position
    return _world_clamp(position.move_toward(waypoint, effective_speed * delta))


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


func _update_exploration() -> void:
    var current_region: Dictionary = {}
    for unit in units:
        if bool(unit.get("enemy", false)) or float(unit.get("hp", 0.0)) <= 0.0:
            continue
        var region := WorldMapRules.region_at(Vector2(unit.get("pos", Vector2.ZERO)))
        if region.is_empty():
            continue
        var region_id := str(region.get("id", ""))
        if region_id != "":
            explored_regions[region_id] = true
        if current_region.is_empty() or int(unit.get("id", -1)) == commander_unit_id:
            current_region = region
    if not current_region.is_empty():
        current_region_name = str(current_region.get("name", current_region_name))


func _draw_world_regions() -> void:
    for region in WorldMapRules.regions():
        var region_id := str(region.get("id", ""))
        var tint: Color = region.get("color", Color("#bca77d"))
        tint.a = 0.16 if bool(explored_regions.get(region_id, false)) else 0.045
        draw_rect(Rect2(region.get("rect", Rect2())), tint)
        if bool(explored_regions.get(region_id, false)):
            var region_rect: Rect2 = region.get("rect", Rect2())
            draw_string(ThemeDB.fallback_font, region_rect.position + Vector2(24, 42), str(region.get("name", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.18, 0.16, 0.12, 0.72))


func _draw_world_overlays() -> void:
    for road in WorldMapRules.roads():
        var points: Array = road
        for i in range(points.size() - 1):
            draw_line(points[i], points[i + 1], Color("#876a45"), 20.0)
            draw_line(points[i], points[i + 1], Color("#c6a879"), 11.0)
    for item in WorldMapRules.scenery():
        var p: Vector2 = item.get("pos", Vector2.ZERO)
        var scale := float(item.get("scale", 1.0))
        match str(item.get("kind", "")):
            "tree":
                draw_circle(p + Vector2(0, 7) * scale, 9.0 * scale, Color("#594b31"))
                draw_circle(p, 15.0 * scale, Color("#526c3d"))
                draw_circle(p + Vector2(-4, -5) * scale, 7.0 * scale, Color("#78934d"))
            "hill":
                draw_colored_polygon(PackedVector2Array([p + Vector2(-34, 8) * scale, p + Vector2(0, -22) * scale, p + Vector2(38, 8) * scale]), Color("#a18b64"))
                draw_line(p + Vector2(-24, 3) * scale, p + Vector2(0, -18) * scale, Color("#c5ad82"), 3.0)
            "lake":
                draw_circle(p, 20.0 * scale, Color("#5d8791"))
                draw_circle(p, 16.0 * scale, Color("#83aeb0"))
            "mine":
                draw_circle(p, 13.0 * scale, Color("#625b50"))
                draw_circle(p + Vector2(-4, -4) * scale, 4.0 * scale, Color("#d2b579"))
            "mountain":
                draw_colored_polygon(PackedVector2Array([p + Vector2(-34, 15) * scale, p + Vector2(0, -38) * scale, p + Vector2(36, 15) * scale]), Color("#827b70"))
                draw_colored_polygon(PackedVector2Array([p + Vector2(-7, -25) * scale, p + Vector2(0, -38) * scale, p + Vector2(9, -24) * scale]), Color("#ded7c9"))
            "dune":
                draw_arc(p, 34.0 * scale, PI, TAU, 18, Color("#a77d45"), 3.0)
    for settlement in WorldMapRules.settlements():
        var p: Vector2 = settlement.get("pos", Vector2.ZERO)
        var c := Color(str(settlement.get("color", "#a58b5c")))
        draw_circle(p, 24.0, Color("#3d3024"))
        draw_circle(p, 18.0, c)
        draw_circle(p, 7.0, Color("#ead7ae"))
        draw_string(ThemeDB.fallback_font, p + Vector2(24, -18), str(settlement.get("name", "")), HORIZONTAL_ALIGNMENT_LEFT, 220.0, 13, Color("#3d3024"))
    for landmark in WorldMapRules.landmark_labels():
        var p: Vector2 = landmark.get("pos", Vector2.ZERO)
        var region := WorldMapRules.region_at(p)
        if region.is_empty() or bool(explored_regions.get(str(region.get("id", "")), false)):
            draw_string(ThemeDB.fallback_font, p + Vector2(10, -10), str(landmark.get("text", "")), HORIZONTAL_ALIGNMENT_LEFT, 220.0, 16, Color("#fff0cf"))


func _draw() -> void:
    draw_set_transform(
        get_viewport_rect().size * 0.5 - camera_pos * camera_zoom,
        0.0,
        Vector2(camera_zoom, camera_zoom)
    )
    draw_rect(Rect2(Vector2.ZERO, WORLD_SIZE), Color("#c5ad78"))
    _draw_world_regions()

    # Terrain bands and the river corridor with a single ford.
    draw_rect(Rect2(Vector2(0, 1800), Vector2(1850, 2296)), Color("#91a45d"))
    draw_rect(Rect2(Vector2(250, 2550), Vector2(1250, 1050)), Color("#82964f"))
    draw_rect(Rect2(Vector2(2550, 0), Vector2(WORLD_SIZE.x - 2550.0, WORLD_SIZE.y)), Color("#d5bd8c"))
    draw_rect(Rect2(Vector2(1750, 0), Vector2(360, WORLD_SIZE.y)), Color("#7199a8"))
    draw_rect(Rect2(Vector2(1690, 1940), Vector2(480, 250)), Color("#d9c58f"))
    draw_line(Vector2(1750, 0), Vector2(1750, WORLD_SIZE.y), Color("#527f91"), 10.0)
    draw_line(Vector2(2110, 0), Vector2(2110, WORLD_SIZE.y), Color("#527f91"), 10.0)
    draw_rect(Rect2(Vector2(1740, 1940), Vector2(380, 250)), Color("#cdbb8a"))
    # Rocky ridge and its narrow pass are both visible and enforced by the A* grid.
    draw_rect(Rect2(Vector2(2420, 900), Vector2(500, 720)), Color("#827b70"))
    draw_rect(Rect2(Vector2(2600, 1450), Vector2(180, 170)), Color("#b8a47a"))
    SteppeBuildingVisuals.draw_terrain_texture(self, WORLD_SIZE)
    for ridge_index in range(6):
        var ridge_x := 2460.0 + float(ridge_index) * 82.0
        var ridge_y := 980.0 + float((ridge_index % 3)) * 150.0
        draw_colored_polygon(PackedVector2Array([
            Vector2(ridge_x, ridge_y + 120.0),
            Vector2(ridge_x + 42.0, ridge_y),
            Vector2(ridge_x + 88.0, ridge_y + 120.0)
        ]), Color("#aaa397"))
    for detail in terrain_details:
        var p: Vector2 = detail["pos"]
        var kind := int(detail["kind"])
        var scale := float(detail["scale"])
        if kind == 0:
            draw_colored_polygon(PackedVector2Array([p + Vector2(0, 9) * scale, p + Vector2(8, -8) * scale, p + Vector2(16, 9) * scale]), Color("#526c3d"))
            draw_circle(p + Vector2(8, -7) * scale, 7.0 * scale, Color("#6f8848"))
        elif kind == 1:
            draw_colored_polygon(PackedVector2Array([p + Vector2(-8, 8), p + Vector2(0, -13), p + Vector2(9, 8)]), Color("#8a806d"))
        else:
            draw_circle(p, 3.0 * scale, Color("#aa8c59"))
    for x in range(0, int(WORLD_SIZE.x), 128):
        draw_line(Vector2(x, 0), Vector2(x, WORLD_SIZE.y), Color(0, 0, 0, 0.035), 1.0)
    for y in range(0, int(WORLD_SIZE.y), 128):
        draw_line(Vector2(0, y), Vector2(WORLD_SIZE.x, y), Color(0, 0, 0, 0.035), 1.0)

    draw_string(ThemeDB.fallback_font, Vector2(430, 2820), "КЫРГЫЗСКИЙ АИЛ", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color("#f6edcf"))
    draw_string(ThemeDB.fallback_font, Vector2(3370, 690), "БУХАРА", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color("#fff0cf"))
    _draw_world_overlays()
    for tribe in tribes:
        if bool(tribe.get("destroyed", false)):
            continue
        var position_data: Array = tribe.get("position", [0.0, 0.0])
        var camp_position := Vector2(float(position_data[0]), float(position_data[1]))
        var camp_color := Color(str(tribe.get("color", "#a58b5c")))
        draw_circle(camp_position, 32.0, Color("#493a2a"))
        draw_circle(camp_position, 25.0, camp_color)
        draw_circle(camp_position, 10.0, Color("#e8d5a5"))
        draw_line(camp_position + Vector2(-22, 0), camp_position + Vector2(22, 0), Color("#493a2a"), 3.0)
        draw_line(camp_position + Vector2(0, -22), camp_position + Vector2(0, 22), Color("#493a2a"), 3.0)
        var camp_status := "СОЮЗ" if bool(tribe.get("alliance", false)) else ("ВАССАЛ" if bool(tribe.get("vassal", false)) else ("ВРАЖДА" if bool(tribe.get("at_war", false)) else ""))
        draw_string(ThemeDB.fallback_font, camp_position + Vector2(-65, -42), str(tribe.get("name", "Племя")), HORIZONTAL_ALIGNMENT_LEFT, 140.0, 16, Color("#30271d"))
        draw_string(ThemeDB.fallback_font, camp_position + Vector2(-25, 50), "%d вс." % int(tribe.get("riders", 0)) + (" · " + camp_status if camp_status != "" else ""), HORIZONTAL_ALIGNMENT_LEFT, 140.0, 12, Color("#30271d"))
    # Open southern gate: visible stone posts and outward-swung wooden leaves.
    draw_rect(Rect2(Vector2(3376.0, 1131.0), Vector2(18.0, 38.0)), Color("#8a7658"), true)
    draw_rect(Rect2(Vector2(3606.0, 1131.0), Vector2(18.0, 38.0)), Color("#8a7658"), true)
    draw_line(Vector2(3385.0, 1135.0), Vector2(3424.0, 1098.0), Color("#69452d"), 7.0)
    draw_line(Vector2(3615.0, 1135.0), Vector2(3576.0, 1098.0), Color("#69452d"), 7.0)
    draw_line(Vector2(3385.0, 1135.0), Vector2(3424.0, 1098.0), Color("#c09a63"), 2.0)
    draw_line(Vector2(3615.0, 1135.0), Vector2(3576.0, 1098.0), Color("#c09a63"), 2.0)
    draw_string(ThemeDB.fallback_font, Vector2(3440.0, 1210.0), "ЮЖНЫЕ ВОРОТА", HORIZONTAL_ALIGNMENT_LEFT, 140.0, 13, Color("#4c3928"))
    for building in buildings:
        var p: Vector2 = building.get("pos", Vector2.ZERO)
        if bool(building.get("enemy", false)) and FogRules.feature_enabled(world_features) and not _known_enemy_building_ids.has(int(building.get("id", -1))):
            continue
        SteppeBuildingVisuals.draw_building(self, building)

    for projectile in projectiles:
        var arrow_position: Vector2 = projectile["pos"]
        draw_line(arrow_position - Vector2(5, 0), arrow_position + Vector2(5, 0), Color("#4b2d19"), 2.5)
        draw_circle(arrow_position + Vector2(5, 0), 2.0, Color("#d8c49b"))

    for node in resource_nodes:
        var node_color: Color = Color("#d9c34d") if node["type"] == "gold" else (Color("#5c9b4e") if node["type"] == "wood" else Color("#d69b45"))
        draw_circle(node["pos"], 25.0, node_color)
        draw_circle(node["pos"], 14.0, node_color.lightened(0.25))
        draw_string(ThemeDB.fallback_font, node["pos"] + Vector2(-24, -34), _resource_name(str(node["type"])), HORIZONTAL_ALIGNMENT_LEFT, 70, 13, Color("#29251c"))
        draw_rect(Rect2(node["pos"] + Vector2(-22, 30), Vector2(44, 4)), Color("#352d22"))
        draw_rect(Rect2(node["pos"] + Vector2(-22, 30), Vector2(44.0 * clampf(float(node["amount"]) / 900.0, 0.0, 1.0), 4)), Color("#80bd63"))

    for i in range(units.size()):
        var unit: Dictionary = units[i]
        if bool(unit.get("enemy", false)) and FogRules.feature_enabled(world_features) and not _visible_enemy_ids.has(int(unit.get("id", -1))):
            continue
        var anim_pose: Dictionary = UnitDrawAnimation.pose(unit, game_time)
        var facing_angle := float(anim_pose.get("facing", 0.0))
        var body_offset: Vector2 = UnitDrawAnimation.rotate_point(Vector2(anim_pose.get("body_offset", Vector2.ZERO)), facing_angle)
        var p: Vector2 = Vector2(unit["pos"]) + body_offset
        var team_color := Color("#a83d35") if unit["enemy"] else Color("#276b9a")
        var registry_color := UnitVisualRegistry.silhouette_color(str(unit.get("kind", "")))
        var unit_color := team_color.lerp(registry_color, 0.18)
        unit_color.a = float(anim_pose.get("alpha", 1.0))
        if str(unit["kind"]) == "siege_tower":
            draw_rect(Rect2(p + Vector2(-24, -31), Vector2(48, 62)), Color("#76502f"), true)
            draw_rect(Rect2(p + Vector2(-19, -25), Vector2(38, 48)), Color("#b38a52"), false, 3.0)
            draw_line(p + Vector2(-26, -30), p + Vector2(26, -30), Color("#4b3020"), 5.0)
            draw_line(p + Vector2(-26, 30), p + Vector2(26, 30), Color("#4b3020"), 5.0)
            for slit_y in [-14.0, 0.0, 14.0]:
                draw_rect(Rect2(p + Vector2(-5, slit_y - 3.0), Vector2(10, 6)), Color("#34251b"), true)
            draw_colored_polygon(PackedVector2Array([p + Vector2(-30, -31), p, p + Vector2(30, -31)]), Color("#8e3f2f"))
            draw_circle(p + Vector2(-20, 32), 7.0, Color("#3b3027"))
            draw_circle(p + Vector2(20, 32), 7.0, Color("#3b3027"))
        elif str(unit["kind"]) == "ram":
            draw_rect(Rect2(p + Vector2(-22, -13), Vector2(44, 26)), Color("#76502f"), true)
            draw_rect(Rect2(p + Vector2(-18, -18), Vector2(36, 8)), Color("#b38a52"), true)
            draw_line(p + Vector2(-27, -5), p + Vector2(27, -5), Color("#4b3020"), 5.0)
            draw_line(p + Vector2(-24, 13), p + Vector2(-17, 22), Color("#3d3024"), 4.0)
            draw_line(p + Vector2(24, 13), p + Vector2(17, 22), Color("#3d3024"), 4.0)
            draw_circle(p + Vector2(-16, 16), 6.0, Color("#3b3027"))
            draw_circle(p + Vector2(16, 16), 6.0, Color("#3b3027"))
            draw_colored_polygon(PackedVector2Array([p + Vector2(22, -9), p + Vector2(36, -5), p + Vector2(22, -1)]), Color("#c5a06a"))
        elif str(unit["kind"]) == "jigit" or str(unit["kind"]) == "batyr":
            draw_circle(p + Vector2(0, 5), 13.0, Color("#4b3526"))
            draw_colored_polygon(PackedVector2Array([p + Vector2(-4, -12), p + Vector2(12, -3), p + Vector2(5, 11), p + Vector2(-9, 7)]), unit_color)
            draw_line(p + Vector2(-4, -7), p + Vector2(13, -17), Color("#ead8b5"), 2.0)
        elif str(unit["kind"]) == "archer":
            draw_circle(p, 12.0, unit_color)
            draw_arc(p + Vector2(7, 0), 11.0, -1.2, 1.2, 16, Color("#e8d6ac"), 2.0)
            draw_line(p + Vector2(5, -9), p + Vector2(5, 9), Color("#e8d6ac"), 1.5)
        elif str(unit["kind"]) == "spear":
            draw_colored_polygon(PackedVector2Array([p + Vector2(0, -14), p + Vector2(12, 9), p + Vector2(-12, 9)]), unit_color)
            draw_line(p + Vector2(0, -18), p + Vector2(0, 15), Color("#e6d8b5"), 2.0)
        else:
            draw_circle(p, 11.0, unit_color)
            draw_rect(Rect2(p + Vector2(-5, -5), Vector2(10, 10)), Color("#ead8b5"), true)
        var anim_state := str(unit.get("anim_state", "idle"))
        if str(unit.get("kind", "")) not in ["ram", "siege_tower", "caravan"]:
            var forward := Vector2.RIGHT.rotated(facing_angle)
            var side := forward.orthogonal()
            var leg_phase := float(anim_pose.get("leg_phase", 0.0))
            if anim_state in ["walk", "run", "work"]:
                draw_line(p + side * 4.0, p - forward * 7.0 + side * (4.0 + leg_phase * 5.0), team_color.darkened(0.35), 3.0)
                draw_line(p - side * 4.0, p - forward * 7.0 - side * (4.0 + leg_phase * 5.0), team_color.darkened(0.35), 3.0)
            if anim_state == "attack":
                var weapon_dir := Vector2.RIGHT.rotated(facing_angle + float(anim_pose.get("weapon_angle", 0.0)))
                draw_line(p + side * 3.0, p + weapon_dir * 22.0, Color("#ead8b5"), 3.0)
            if anim_state == "hit":
                draw_circle(p, 15.0, Color(1.0, 0.9, 0.65, 0.22))
        if float(unit["hp"]) < float(unit["max_hp"]):
            draw_rect(Rect2(unit["pos"] + Vector2(-14, -22), Vector2(28, 4)), Color("#3a2520"))
            draw_rect(
                Rect2(unit["pos"] + Vector2(-14, -22), Vector2(28.0 * maxf(0.0, float(unit["hp"]) / float(unit["max_hp"])), 4)),
                Color("#64c45e")
            )
        if selected.has(i):
            draw_arc(unit["pos"], 20.0, 0.0, TAU, 24, Color.YELLOW, 2.0)

    if touch_active and touch_selecting and touch_moved:
        var touch_finish := _screen_to_world(touch_screen_current)
        var touch_rect := Rect2(touch_world_start, touch_finish - touch_world_start).abs()
        draw_rect(touch_rect, Color(0.9, 0.9, 0.3, 0.12), true)
        draw_rect(touch_rect, Color(1.0, 0.9, 0.25, 0.9), false, 2.0)

    if mouse_dragging and mouse_drag_screen_start.distance_to(get_global_mouse_position()) > 14.0:
        var current_world := _screen_to_world(get_global_mouse_position())
        var selection_rect := Rect2(mouse_drag_start, current_world - mouse_drag_start).abs()
        draw_rect(selection_rect, Color(0.9, 0.9, 0.3, 0.12), true)
        draw_rect(selection_rect, Color(1.0, 0.9, 0.25, 0.9), false, 2.0)

    if building_placement_kind != "":
        var preview := _screen_to_world(get_global_mouse_position())
        draw_circle(preview, 52.0, Color(0.9, 0.8, 0.4, 0.25))
        draw_arc(preview, 52.0, 0.0, TAU, 32, Color("#f2d18a"), 2.0)
    if game_over:
        draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
        draw_rect(Rect2(Vector2(0, 0), get_viewport_rect().size), Color(0, 0, 0, 0.28), true)
