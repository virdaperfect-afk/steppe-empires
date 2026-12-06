extends Control

const CampaignRuntime = preload("res://scripts/campaign_runtime.gd")

const GOLD := Color("#d8b46c")
const IVORY := Color("#f0e2c2")
const MUTED := Color("#b8b39f")
const DARK := Color("#17221d")
const PANEL := Color("#202d26")

func _ready() -> void:
    _build_menu()

func _style_panel(panel: PanelContainer, fill: Color, border: Color, radius: int = 18) -> void:
    var style := StyleBoxFlat.new()
    style.bg_color = fill
    style.border_color = border
    style.set_border_width_all(2)
    style.set_corner_radius_all(radius)
    style.content_margin_left = 28
    style.content_margin_right = 28
    style.content_margin_top = 24
    style.content_margin_bottom = 24
    style.shadow_color = Color(0, 0, 0, 0.38)
    style.shadow_size = 16
    style.shadow_offset = Vector2(0, 7)
    panel.add_theme_stylebox_override("panel", style)

func _make_button(caption: String, primary: bool) -> Button:
    var button := Button.new()
    button.text = caption
    button.custom_minimum_size = Vector2(300, 58)
    button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    button.add_theme_font_size_override("font_size", 19 if primary else 16)
    button.add_theme_color_override("font_color", Color("#241d12") if primary else IVORY)
    button.add_theme_color_override("font_hover_color", Color("#17130d") if primary else GOLD)
    var normal := StyleBoxFlat.new()
    normal.bg_color = GOLD if primary else Color("#29372f")
    normal.border_color = Color("#f0d99d") if primary else Color("#7d704f")
    normal.set_border_width_all(2)
    normal.set_corner_radius_all(10)
    normal.content_margin_top = 14
    normal.content_margin_bottom = 14
    var hover := normal.duplicate() as StyleBoxFlat
    hover.bg_color = Color("#f0d99d") if primary else Color("#35483c")
    var pressed := normal.duplicate() as StyleBoxFlat
    pressed.bg_color = Color("#aa8247") if primary else Color("#1b2821")
    button.add_theme_stylebox_override("normal", normal)
    button.add_theme_stylebox_override("hover", hover)
    button.add_theme_stylebox_override("pressed", pressed)
    button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
    return button

func _build_menu() -> void:
    var background := ColorRect.new()
    background.color = DARK
    background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(background)

    var top_glow := ColorRect.new()
    top_glow.color = Color("#263b30")
    top_glow.anchor_right = 1.0
    top_glow.anchor_bottom = 0.32
    top_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(top_glow)

    var frame := PanelContainer.new()
    frame.anchor_left = 0.5
    frame.anchor_top = 0.5
    frame.anchor_right = 0.5
    frame.anchor_bottom = 0.5
    frame.offset_left = -230
    frame.offset_right = 230
    frame.offset_top = -405
    frame.offset_bottom = 405
    frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
    _style_panel(frame, PANEL, Color("#9b7945"), 22)
    add_child(frame)

    var content := VBoxContainer.new()
    content.alignment = BoxContainer.ALIGNMENT_CENTER
    content.add_theme_constant_override("separation", 10)
    frame.add_child(content)

    var emblem := TextureRect.new()
    var _icon = load("res://assets/steppe_empires_icon.svg")
    if _icon != null:
        emblem.texture = _icon
    emblem.custom_minimum_size = Vector2(100, 100)
    emblem.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
    emblem.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    emblem.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
    content.add_child(emblem)

    var eyebrow := Label.new()
    eyebrow.text = "ЛЕТОПИСЬ ВЕЛИКИХ ХАНСТВ"
    eyebrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    eyebrow.add_theme_font_size_override("font_size", 12)
    eyebrow.add_theme_color_override("font_color", GOLD)
    content.add_child(eyebrow)

    var title := Label.new()
    title.text = "СТЕПНЫЕ ИМПЕРИИ"
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    title.add_theme_font_size_override("font_size", 31)
    title.add_theme_color_override("font_color", IVORY)
    content.add_child(title)

    var subtitle := Label.new()
    subtitle.text = "Судьба народов — в твоих руках"
    subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    subtitle.add_theme_font_size_override("font_size", 15)
    subtitle.add_theme_color_override("font_color", MUTED)
    content.add_child(subtitle)

    var divider := HSeparator.new()
    divider.add_theme_color_override("separator_color", Color("#80633b"))
    content.add_child(divider)

    var campaign := _make_button("⚔  НАЧАТЬ КАМПАНИЮ", true)
    campaign.pressed.connect(_open_campaign)
    content.add_child(campaign)

    var world_3d := _make_button("3D ПОЛЕ БОЯ", false)
    world_3d.pressed.connect(func() -> void:
        CampaignRuntime.campaign_requested = false
        get_tree().change_scene_to_file("res://scenes/World3D.tscn")
    )
    content.add_child(world_3d)

    var building_showcase := _make_button("АРХИТЕКТУРА · 3D МОДЕЛИ", false)
    building_showcase.pressed.connect(func() -> void:
        CampaignRuntime.campaign_requested = false
        get_tree().change_scene_to_file("res://scenes/BuildingShowcase3D.tscn")
    )
    content.add_child(building_showcase)

    var free_play := _make_button("СВОБОДНАЯ ИГРА", false)
    free_play.pressed.connect(func() -> void:
        CampaignRuntime.campaign_requested = false
        get_tree().change_scene_to_file("res://scenes/Battle.tscn")
    )
    content.add_child(free_play)

    var help_dialog := AcceptDialog.new()
    help_dialog.title = "Как управлять"
    help_dialog.dialog_text = "ПК: ЛКМ — выбор/рамка; ПКМ — умный приказ; A — атака-марш; G — сбор; H — рабочие; Esc — сброс режима/выбора; WASD — камера.\n\nAndroid: кнопка «Армия» выбирает боевые отряды; касание — выбрать или отдать приказ; перетаскивание одним пальцем по свободному месту — двигать камеру; щипок двумя пальцами — масштабировать.\n\nСтройка: выбери крестьянина, нажми кнопку здания и укажи свободное место рядом с аилом. Для найма войск нужны казарма или конюшня.\n\nВыбери отряды и нажми «Атака-марш», затем укажи цель. Крестьяне добывают ресурсы через кнопку «Собирать»." 
    add_child(help_dialog)

    var help_button := _make_button("КАК УПРАВЛЯТЬ", false)
    help_button.pressed.connect(func() -> void:
        help_dialog.popup_centered()
    )
    content.add_child(help_button)

    var exit_button := _make_button("ВЫХОД", false)
    exit_button.pressed.connect(func() -> void:
        get_tree().quit()
    )
    content.add_child(exit_button)

    var controls := Label.new()
    controls.text = "ПК: ЛКМ/ПКМ · WASD · колесо\nAndroid: касание · перетаскивание камеры"
    controls.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    controls.add_theme_font_size_override("font_size", 12)
    controls.add_theme_color_override("font_color", MUTED)
    controls.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    content.add_child(controls)

    var footer := Label.new()
    footer.text = "✦  КАМПАНИЯ · ОТКРЫТЫЙ МИР · 3D  ✦"
    footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    footer.add_theme_font_size_override("font_size", 10)
    footer.add_theme_color_override("font_color", GOLD)
    content.add_child(footer)


func _open_campaign() -> void:
    var path := "res://data/campaign.json"
    if not FileAccess.file_exists(path):
        push_warning("campaign.json missing")
        return
    var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
    if not data is Dictionary:
        return
    var missions: Array = data.get("missions", [])
    var lines: PackedStringArray = PackedStringArray(["Кампания «Степные Империи»:"])
    for m in missions:
        lines.append("%s — %s" % [str(m.get("title", "")), str(m.get("summary", ""))])
    lines.append("")
    lines.append("В каждом сценарии действуют цели кампании, сезонные события и награды. Победа открывает следующий исторический этап.")
    var dialog := AcceptDialog.new()
    dialog.title = "Кампания"
    dialog.dialog_text = "\n".join(lines)
    add_child(dialog)
    dialog.confirmed.connect(func() -> void:
        CampaignRuntime.campaign_requested = true
        get_tree().change_scene_to_file("res://scenes/Battle.tscn")
    )
    dialog.popup_centered(Vector2i(760, 560))
