extends Control

func _ready() -> void:
    _build_menu()

func _build_menu() -> void:
    var background := ColorRect.new()
    background.color = Color("#17251f")
    background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(background)

    var accent := ColorRect.new()
    accent.color = Color("#a9874f")
    accent.anchor_left = 0.18
    accent.anchor_right = 0.82
    accent.anchor_top = 0.205
    accent.anchor_bottom = 0.212
    add_child(accent)

    var title := Label.new()
    title.text = "СТЕПНЫЕ ИМПЕРИИ"
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title.add_theme_font_size_override("font_size", 44)
    title.add_theme_color_override("font_color", Color("#f0dfb5"))
    title.anchor_left = 0.06
    title.anchor_right = 0.94
    title.anchor_top = 0.23
    title.anchor_bottom = 0.37
    add_child(title)

    var subtitle := Label.new()
    subtitle.text = "Народы и ханства Центральной Азии"
    subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    subtitle.add_theme_font_size_override("font_size", 21)
    subtitle.add_theme_color_override("font_color", Color("#c7c0a8"))
    subtitle.anchor_left = 0.08
    subtitle.anchor_right = 0.92
    subtitle.anchor_top = 0.39
    subtitle.anchor_bottom = 0.48
    add_child(subtitle)

    var play := Button.new()
    play.text = "НАЧАТЬ КАМПАНИЮ"
    play.custom_minimum_size = Vector2(280, 68)
    play.add_theme_font_size_override("font_size", 22)
    play.anchor_left = 0.5
    play.anchor_right = 0.5
    play.anchor_top = 0.58
    play.anchor_bottom = 0.58
    play.offset_left = -140
    play.offset_right = 140
    play.offset_top = 0
    play.offset_bottom = 68
    play.pressed.connect(func() -> void:
        get_tree().change_scene_to_file("res://scenes/Battle.tscn")
    )
    add_child(play)

    var sandbox := Button.new()
    sandbox.text = "ОТКРЫТЬ 3D-ПОЛИГОН"
    sandbox.custom_minimum_size = Vector2(280, 54)
    sandbox.add_theme_font_size_override("font_size", 18)
    sandbox.anchor_left = 0.5
    sandbox.anchor_right = 0.5
    sandbox.anchor_top = 0.68
    sandbox.anchor_bottom = 0.68
    sandbox.offset_left = -140
    sandbox.offset_right = 140
    sandbox.offset_top = 0
    sandbox.offset_bottom = 54
    sandbox.pressed.connect(func() -> void:
        get_tree().change_scene_to_file("res://scenes/World3D.tscn")
    )
    add_child(sandbox)

    var help := Label.new()
    help.text = "ПК: ЛКМ — выбор, ПКМ — приказ, WASD — камера.\nAndroid: касание — выбор и приказы, перетаскивание — обзор карты."
    help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    help.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    help.add_theme_font_size_override("font_size", 16)
    help.add_theme_color_override("font_color", Color("#d2d0c2"))
    help.anchor_left = 0.06
    help.anchor_right = 0.94
    help.anchor_top = 0.76
    help.anchor_bottom = 0.93
    add_child(help)
