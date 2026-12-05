extends Control

var menu_buttons: Array[Button] = []
var touch_press_position := Vector2.ZERO
var touch_press_active := false

func _input(event: InputEvent) -> void:
    # Godot does not automatically turn screen touches into mouse clicks
    # when emulate_mouse_from_touch is disabled. Route taps to menu buttons
    # directly, without changing global input behaviour in the battle scene.
    if event is InputEventScreenTouch:
        if event.pressed:
            touch_press_position = event.position
            touch_press_active = true
        elif touch_press_active:
            touch_press_active = false
            if touch_press_position.distance_to(event.position) <= 32.0:
                for button in menu_buttons:
                    if is_instance_valid(button) and button.is_visible_in_tree() and button.get_global_rect().has_point(event.position):
                        button.emit_signal("pressed")
                        get_viewport().set_input_as_handled()
                        break

func _ready() -> void:
    var bg := ColorRect.new()
    bg.color = Color("#17251f")
    bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
    bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(bg)

    var art := Control.new()
    art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    art.mouse_filter = Control.MOUSE_FILTER_IGNORE
    bg.add_child(art)
    art.draw.connect(func():
        for i in range(18):
            var x := float(i) * 90.0
            art.draw_line(Vector2(x, 0), Vector2(x + 420, 720), Color(0.7,0.61,0.4,0.06), 2.0)
    )

    var content := VBoxContainer.new()
    content.set_anchors_preset(Control.PRESET_CENTER)
    content.anchor_left = 0.5
    content.anchor_right = 0.5
    content.anchor_top = 0.5
    content.anchor_bottom = 0.5
    var viewport_size := get_viewport_rect().size
    var panel_width := minf(520.0, viewport_size.x * 0.90)
    var panel_height := minf(500.0, viewport_size.y * 0.88)
    content.offset_left = -panel_width * 0.5
    content.offset_right = panel_width * 0.5
    content.offset_top = -panel_height * 0.5
    content.offset_bottom = panel_height * 0.5
    content.add_theme_constant_override("separation", 14)
    add_child(content)

    var title := Label.new()
    title.text = "СТЕПНЫЕ ИМПЕРИИ"
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title.add_theme_font_size_override("font_size", int(clampf(viewport_size.x * 0.075, 24.0, 42.0)))
    title.add_theme_color_override("font_color", Color("#e8d3a0"))
    content.add_child(title)

    var subtitle := Label.new()
    subtitle.text = "Средняя Азия • конец XIV — начало XVI века"
    subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    subtitle.add_theme_font_size_override("font_size", 17)
    content.add_child(subtitle)

    var spacer := Control.new()
    spacer.custom_minimum_size = Vector2(0, 12)
    content.add_child(spacer)

    _add_menu_button(content, "НАЧАТЬ БОЙ", func(): get_tree().change_scene_to_file("res://scenes/Battle_Phase2.tscn"))
    _add_menu_button(content, "КАМПАНИЯ 3D — ФАЗА 3", func(): get_tree().change_scene_to_file("res://scenes/Campaign3D.tscn"))
    _add_menu_button(content, "КАК УПРАВЛЯТЬ", _show_help)
    _add_menu_button(content, "ВЫХОД", func(): get_tree().quit())

    var footer := Label.new()
    footer.text = "Одиночная стратегия • Бой, осады и кампания • Windows / Android"
    footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    footer.add_theme_font_size_override("font_size", 13)
    content.add_child(footer)

func _add_menu_button(parent: VBoxContainer, caption: String, action: Callable) -> void:
    var button := Button.new()
    button.text = caption
    var viewport_width := get_viewport_rect().size.x
    var viewport_height := get_viewport_rect().size.y
    button.custom_minimum_size = Vector2(minf(420.0, viewport_width * 0.82), clampf(viewport_height * 0.065, 46.0, 60.0))
    button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
    button.pressed.connect(action)
    parent.add_child(button)
    menu_buttons.append(button)

func _show_help() -> void:
    var dialog := AcceptDialog.new()
    dialog.title = "Как управлять"
    dialog.dialog_text = "ПК: ЛКМ — выбрать, рамка — выделить отряд, Shift — добавить, ПКМ — идти, двойной ПКМ — атака-марш, WASD — камера, колесо — масштаб, Ctrl+1…9 — сохранить группу.\n\nAndroid: касание — выбор, перетаскивание — камера, щипок — масштаб. Нижняя панель содержит приказы, стройку и найм.\n\nДля добычи выбери крестьян и нажми на поле, рощу или рудник. Для строительства выбери здание на панели и коснись свободного места рядом с аилом."
    add_child(dialog)
    var viewport_size := get_viewport_rect().size
    dialog.popup_centered(Vector2i(int(minf(640.0, viewport_size.x * 0.90)), int(minf(380.0, viewport_size.y * 0.80))))
