extends Control

func _ready() -> void:
    var bg := ColorRect.new()
    bg.color = Color("#17251f")
    bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(bg)

    var title := Label.new()
    title.text = "СТЕПНЫЕ ИМПЕРИИ"
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title.add_theme_font_size_override("font_size", 44)
    title.anchor_left = 0.08
    title.anchor_right = 0.92
    title.anchor_top = 0.20
    title.anchor_bottom = 0.34
    add_child(title)

    var subtitle := Label.new()
    subtitle.text = "Средняя Азия • конец XIV — начало XVI века"
    subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    subtitle.add_theme_font_size_override("font_size", 20)
    subtitle.anchor_left = 0.08
    subtitle.anchor_right = 0.92
    subtitle.anchor_top = 0.35
    subtitle.anchor_bottom = 0.43
    add_child(subtitle)

    var play := Button.new()
    play.text = "НАЧАТЬ ИГРУ"
    play.custom_minimum_size = Vector2(280, 64)
    play.anchor_left = 0.5
    play.anchor_right = 0.5
    play.anchor_top = 0.55
    play.offset_left = -140
    play.offset_right = 140
    play.offset_bottom = 64
    play.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/Battle.tscn"))
    add_child(play)

    var help := Button.new()
    help.text = "КАК УПРАВЛЯТЬ"
    help.custom_minimum_size = Vector2(280, 56)
    help.anchor_left = 0.5
    help.anchor_right = 0.5
    help.anchor_top = 0.66
    help.offset_left = -140
    help.offset_right = 140
    help.offset_bottom = 56
    help.pressed.connect(_show_help)
    add_child(help)

    var footer := Label.new()
    footer.text = "Фаза 1 • Играбельное ядро • Windows и Android"
    footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    footer.anchor_left = 0.05
    footer.anchor_right = 0.95
    footer.anchor_top = 0.88
    footer.anchor_bottom = 0.96
    add_child(footer)

func _show_help() -> void:
    var dialog := AcceptDialog.new()
    dialog.title = "Управление"
    dialog.dialog_text = "ПК: ЛКМ — выбрать, рамка — выделить отряд, Shift — добавить, ПКМ — приказ, WASD — камера, колесо — масштаб.\nAndroid: касание — выбор, перетаскивание двумя пальцами — камера, кнопки приказов — внизу экрана."
    add_child(dialog)
    dialog.popup_centered(Vector2i(560, 260))