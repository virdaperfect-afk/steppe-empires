extends Node3D
## First playable 3D campaign-map foundation for Steppe Empires Phase 3.

const FACTION_COLORS := [
    Color("#c79b42"), Color("#5d8aaf"), Color("#9b704d"),
    Color("#789a72"), Color("#a56b70"), Color("#b5a16b"), Color("#8071a8")
]
const FACTION_IDS := ["steppe_union", "bukhara", "khwarezm", "rus_principalities", "persia", "nomad_horde", "eastern_khanate"]

var simulation: Node
var target_picker: OptionButton
var status_label: Label
var date_label: Label

func _ready() -> void:
    _create_environment()
    # The headless CI renderer has no mesh backend; keep scene logic testable without dummy-renderer errors.
    if DisplayServer.get_name() != "headless":
        _create_terrain()
        _create_settlements()
    _create_camera()
    simulation = preload("res://scripts/phase3_simulation.gd").new()
    simulation.name = "CampaignSimulation"
    add_child(simulation)
    _create_campaign_hud()
    _refresh_campaign_hud()

func _create_environment() -> void:
    var world_environment := WorldEnvironment.new()
    world_environment.name = "WorldEnvironment"
    var environment := Environment.new()
    # Use an explicit background color; BG_SKY without an assigned Sky resource can render black.
    environment.background_mode = Environment.BG_COLOR
    environment.background_color = Color("#c7d4d8")
    environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    environment.ambient_light_color = Color("#d5c9ad")
    environment.ambient_light_energy = 0.65
    world_environment.environment = environment
    add_child(world_environment)
    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-48.0, -32.0, 0.0)
    sun.light_energy = 1.2
    sun.shadow_enabled = true
    add_child(sun)

func _create_terrain() -> void:
    var ground := MeshInstance3D.new()
    var plane := PlaneMesh.new()
    plane.size = Vector2(180.0, 180.0)
    ground.mesh = plane
    var material := StandardMaterial3D.new()
    material.albedo_color = Color("#8e875c")
    material.roughness = 1.0
    ground.material_override = material
    ground.position.y = -0.5
    add_child(ground)
    for i in range(9):
        var ridge := MeshInstance3D.new()
        var mesh := BoxMesh.new()
        mesh.size = Vector3(2.5, 1.2 + float(i % 3) * 0.4, 34.0)
        ridge.mesh = mesh
        var ridge_material := StandardMaterial3D.new()
        ridge_material.albedo_color = Color("#77745c")
        ridge.material_override = ridge_material
        ridge.position = Vector3(-65.0 + i * 16.0, 0.0, -58.0 + float(i % 3) * 10.0)
        ridge.rotation_degrees.y = float(i * 13)
        add_child(ridge)

func _create_camera() -> void:
    var camera := Camera3D.new()
    camera.name = "Camera3D"
    camera.position = Vector3(0.0, 58.0, 68.0)
    camera.rotation_degrees = Vector3(-38.0, 0.0, 0.0)
    camera.current = true
    camera.fov = 52.0
    add_child(camera)

func _create_settlements() -> void:
    for i in range(7):
        var settlement := Node3D.new()
        settlement.name = "Settlement_" + str(i + 1)
        settlement.position = Vector3(-60.0 + float(i) * 20.0, 0.0, sin(float(i) * 0.8) * 17.0)
        add_child(settlement)
        var keep := MeshInstance3D.new()
        var mesh := CylinderMesh.new()
        mesh.top_radius = 1.2
        mesh.bottom_radius = 1.8
        mesh.height = 3.2
        keep.mesh = mesh
        var mat := StandardMaterial3D.new()
        mat.albedo_color = FACTION_COLORS[i]
        mat.roughness = 0.8
        keep.material_override = mat
        keep.position.y = 1.6
        settlement.add_child(keep)
        var tower := MeshInstance3D.new()
        var tower_mesh := BoxMesh.new()
        tower_mesh.size = Vector3(1.0, 4.5, 1.0)
        tower.mesh = tower_mesh
        tower.material_override = mat
        tower.position = Vector3(0.0, 3.6, 0.0)
        settlement.add_child(tower)

func _create_campaign_hud() -> void:
    var layer := CanvasLayer.new()
    layer.name = "CampaignHUD"
    add_child(layer)
    var panel := PanelContainer.new()
    panel.name = "CampaignPanel"
    panel.position = Vector2(18, 18)
    panel.custom_minimum_size = Vector2(330, 0)
    layer.add_child(panel)
    var column := VBoxContainer.new()
    column.add_theme_constant_override("separation", 6)
    panel.add_child(column)

    var heading := Label.new()
    heading.text = "СТЕПНЫЕ ИМПЕРИИ — КАМПАНИЯ"
    heading.add_theme_font_size_override("font_size", 17)
    column.add_child(heading)

    date_label = Label.new()
    column.add_child(date_label)

    var faction_label := Label.new()
    faction_label.text = "Дипломатическая цель:"
    column.add_child(faction_label)

    target_picker = OptionButton.new()
    for i in range(1, FACTION_IDS.size()):
        var summary: Dictionary = simulation.call("get_faction_summary", FACTION_IDS[i])
        target_picker.add_item(str(summary.get("name", FACTION_IDS[i])))
    target_picker.select(0)
    target_picker.item_selected.connect(_on_target_selected)
    column.add_child(target_picker)

    _add_campaign_button(column, "Продвинуть время на 30 дней", _advance_month)
    _add_campaign_button(column, "Улучшить отношения (+10)", _improve_relations)
    _add_campaign_button(column, "Торговать: 50 еды", _send_food)
    _add_campaign_button(column, "Создать сеть шпионов", _create_spy_network)
    _add_campaign_button(column, "Династическое наследование", _perform_succession)
    _add_campaign_button(column, "Создать степной союз", _create_coalition)
    _add_campaign_button(column, "СОХРАНИТЬ КАМПАНИЮ", _save_campaign)
    _add_campaign_button(column, "ЗАГРУЗИТЬ КАМПАНИЮ", _load_campaign)

    status_label = Label.new()
    status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    status_label.custom_minimum_size = Vector2(300, 58)
    column.add_child(status_label)

    var back_button := Button.new()
    back_button.text = "В ГЛАВНОЕ МЕНЮ"
    back_button.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/MainMenu.tscn"))
    column.add_child(back_button)

func _add_campaign_button(parent: VBoxContainer, caption: String, action: Callable) -> void:
    var button := Button.new()
    button.text = caption
    button.custom_minimum_size = Vector2(300, 34)
    button.pressed.connect(action)
    parent.add_child(button)

func _selected_target_id() -> String:
    if target_picker == null or target_picker.item_count == 0:
        return FACTION_IDS[1]
    var index := target_picker.selected + 1
    return FACTION_IDS[clampi(index, 1, FACTION_IDS.size() - 1)]

func _on_target_selected(_index: int) -> void:
    _refresh_campaign_hud()

func _advance_month() -> void:
    for i in range(30):
        simulation.call("advance_day")
    _refresh_campaign_hud("Прошло 30 дней. Сезонная экономика обновлена.")

func _improve_relations() -> void:
    var target := _selected_target_id()
    var current: Dictionary = simulation.call("get_faction_summary", "steppe_union")
    var relations: Dictionary = current.get("relations", {})
    var value := int(relations.get(target, 0)) + 10
    simulation.call("set_relation", "steppe_union", target, value)
    _refresh_campaign_hud("Дипломатические отношения улучшены.")

func _send_food() -> void:
    var ok: bool = simulation.call("trade", "steppe_union", _selected_target_id(), "food", 50)
    _refresh_campaign_hud("Торговля завершена: передано 50 еды." if ok else "Недостаточно еды для торговли.")

func _create_spy_network() -> void:
    var ok: bool = simulation.call("establish_spy_network", "steppe_union", _selected_target_id(), 25)
    _refresh_campaign_hud("Сеть шпионов создана." if ok else "Не удалось создать сеть шпионов.")

func _perform_succession() -> void:
    var ok: bool = simulation.call("succession", "steppe_union")
    _refresh_campaign_hud("Власть перешла наследнику." if ok else "Наследование не выполнено.")

func _create_coalition() -> void:
    var members: Array[String] = ["steppe_union", "nomad_horde"]
    var ok: bool = simulation.call("create_coalition", "Союз степных племён", members)
    _refresh_campaign_hud("Союз степных племён создан." if ok else "Не удалось создать союз.")

func _save_campaign() -> void:
    var ok: bool = simulation.call("save_campaign")
    _refresh_campaign_hud("Кампания сохранена." if ok else "Ошибка сохранения кампании.")

func _load_campaign() -> void:
    var ok: bool = simulation.call("load_campaign")
    _refresh_campaign_hud("Сохранение загружено." if ok else "Сохранение не найдено или повреждено.")

func _refresh_campaign_hud(message: String = "") -> void:
    if simulation == null or date_label == null:
        return
    date_label.text = "Год %s • %s • День %s" % [simulation.get("year"), simulation.call("current_season"), simulation.get("day")]
    var own: Dictionary = simulation.call("get_faction_summary", "steppe_union")
    var note := message if not message.is_empty() else "Вы — Степной союз. Выбирайте дипломатические действия."
    status_label.text = "%s\nЗолото: %s • Еда: %s\nОтношения с целью: %s" % [note, own.get("gold", 0), own.get("food", 0), own.get("relations", {}).get(_selected_target_id(), 0) if target_picker != null else 0]
