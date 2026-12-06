extends Control

const GOLD := Color("#d8b46c")
const GOLD_LIGHT := Color("#f0d99d")
const IVORY := Color("#f0e2c2")
const MUTED := Color("#b8b39f")
const NIGHT := Color("#101a18")
const DEEP_GREEN := Color("#172720")
const PANEL := Color("#1b2b25")
const PANEL_EDGE := Color("#8f7045")
const MIN_PANEL_WIDTH := 340.0
const MAX_PANEL_WIDTH := 560.0

var frame: PanelContainer
var title_label: Label
var subtitle_label: Label
var buttons: Array[Button] = []

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_resized_menu()
	_build_menu()
	resized.connect(_resized_menu)

func _draw() -> void:
	var viewport := size
	if viewport.x <= 0.0 or viewport.y <= 0.0:
		return

	# Layered dusk sky, painted procedurally so the menu has no external asset dependency.
	var bands := 28
	for i in range(bands):
		var t := float(i) / float(maxi(1, bands - 1))
		var band_color := NIGHT.lerp(Color("#344538"), t * 0.78)
		draw_rect(Rect2(0.0, viewport.y * t, viewport.x, viewport.y / bands + 2.0), band_color)

	# Distant mountain silhouettes and a warm horizon.
	var horizon := viewport.y * 0.72
	draw_rect(Rect2(0.0, horizon, viewport.x, viewport.y - horizon), Color("#17251f"))
	var ridge_a := PackedVector2Array([
		Vector2(0, horizon + 24), Vector2(viewport.x * 0.12, horizon - 45),
		Vector2(viewport.x * 0.24, horizon + 8), Vector2(viewport.x * 0.40, horizon - 72),
		Vector2(viewport.x * 0.58, horizon + 10), Vector2(viewport.x * 0.75, horizon - 52),
		Vector2(viewport.x, horizon + 20), Vector2(viewport.x, viewport.y),
		Vector2(0, viewport.y)
	])
	draw_colored_polygon(ridge_a, Color("#24362b"))
	var ridge_b := PackedVector2Array([
		Vector2(0, horizon + 72), Vector2(viewport.x * 0.18, horizon + 18),
		Vector2(viewport.x * 0.36, horizon + 80), Vector2(viewport.x * 0.57, horizon + 28),
		Vector2(viewport.x * 0.78, horizon + 82), Vector2(viewport.x, horizon + 34),
		Vector2(viewport.x, viewport.y), Vector2(0, viewport.y)
	])
	draw_colored_polygon(ridge_b, Color("#172720"))

	# A restrained field of stars and ornamental geometry.
	for i in range(46):
		var x := fposmod(float(i * 173 + 41), viewport.x)
		var y := fposmod(float(i * 97 + 23), maxf(1.0, horizon - 35.0))
		var alpha := 0.22 + float(i % 4) * 0.12
		draw_circle(Vector2(x, y), 1.0 if i % 5 else 1.7, Color(0.95, 0.83, 0.58, alpha))
	var ornament_color := Color(GOLD_LIGHT, 0.26)
	draw_line(Vector2(24, 28), Vector2(viewport.x - 24, 28), ornament_color, 1.0)
	draw_line(Vector2(24, 34), Vector2(viewport.x - 24, 34), Color(GOLD, 0.12), 1.0)
	draw_line(Vector2(24, viewport.y - 28), Vector2(viewport.x - 24, viewport.y - 28), ornament_color, 1.0)
	for x in [24.0, viewport.x - 24.0]:
		draw_colored_polygon(PackedVector2Array([
			Vector2(x, 28), Vector2(x + (8 if x < viewport.x * 0.5 else -8), 36),
			Vector2(x, 44), Vector2(x + (8 if x < viewport.x * 0.5 else -8), 36)
		]), Color(GOLD, 0.5))

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and is_inside_tree():
		queue_redraw()

func _resized_menu() -> void:
	if frame == null:
		return
	var viewport := get_viewport_rect().size
	var available_width := maxf(1.0, viewport.x - 24.0)
	var available_height := maxf(1.0, viewport.y - 24.0)
	var panel_width := clampf(available_width, minf(MIN_PANEL_WIDTH, available_width), minf(MAX_PANEL_WIDTH, available_width))
	var panel_height := clampf(available_height, minf(300.0, available_height), minf(690.0, available_height))
	frame.position = Vector2((viewport.x - panel_width) * 0.5, (viewport.y - panel_height) * 0.5)
	frame.size = Vector2(panel_width, panel_height)

func _style_panel(panel: PanelContainer, fill: Color, border: Color, radius: int = 18) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(2)
	style.set_corner_radius_all(radius)
	style.content_margin_left = 28
	style.content_margin_right = 28
	style.content_margin_top = 22
	style.content_margin_bottom = 22
	style.shadow_color = Color(0, 0, 0, 0.48)
	style.shadow_size = 22
	style.shadow_offset = Vector2(0, 9)
	panel.add_theme_stylebox_override("panel", style)

func _make_button(caption: String, primary: bool) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size = Vector2(0, 58 if primary else 52)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 19 if primary else 16)
	button.add_theme_color_override("font_color", Color("#241d12") if primary else IVORY)
	button.add_theme_color_override("font_hover_color", Color("#17130d") if primary else GOLD_LIGHT)
	button.add_theme_color_override("font_pressed_color", GOLD_LIGHT if not primary else Color("#241d12"))
	button.focus_mode = Control.FOCUS_ALL
	var normal := StyleBoxFlat.new()
	normal.bg_color = GOLD if primary else Color("#293a31")
	normal.border_color = GOLD_LIGHT if primary else Color("#756747")
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(11)
	normal.content_margin_top = 13
	normal.content_margin_bottom = 13
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color("#f0d99d") if primary else Color("#3a5143")
	hover.shadow_color = Color(0, 0, 0, 0.28)
	hover.shadow_size = 8
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color("#aa8247") if primary else Color("#1b2821")
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("focus", _focus_style())
	buttons.append(button)
	return button

func _focus_style() -> StyleBoxFlat:
	var focus := StyleBoxFlat.new()
	focus.bg_color = Color(0, 0, 0, 0)
	focus.border_color = GOLD_LIGHT
	focus.set_border_width_all(2)
	focus.set_corner_radius_all(12)
	return focus

func _build_menu() -> void:
	frame = PanelContainer.new()
	frame.mouse_filter = Control.MOUSE_FILTER_STOP
	_style_panel(frame, Color(PANEL, 0.96), PANEL_EDGE, 22)
	add_child(frame)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	frame.add_child(scroll)

	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_theme_constant_override("separation", 10)
	scroll.add_child(content)

	var emblem := TextureRect.new()
	emblem.texture = load("res://assets/steppe_empires_icon.svg")
	emblem.custom_minimum_size = Vector2(96, 96)
	emblem.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
	emblem.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	emblem.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	content.add_child(emblem)

	var eyebrow := _make_label("ЛЕТОПИСЬ ВЕЛИКИХ ХАНСТВ", 12, GOLD, true)
	content.add_child(eyebrow)

	title_label = _make_label("СТЕПНЫЕ ИМПЕРИИ", 31, IVORY, true)
	title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(title_label)

	subtitle_label = _make_label("Судьба народов — в твоих руках", 15, MUTED, true)
	content.add_child(subtitle_label)

	var ornament := HBoxContainer.new()
	ornament.alignment = BoxContainer.ALIGNMENT_CENTER
	ornament.add_theme_constant_override("separation", 8)
	var left_line := HSeparator.new()
	left_line.custom_minimum_size.x = 48
	ornament.add_child(left_line)
	var diamond := _make_label("◆", 12, GOLD, true)
	ornament.add_child(diamond)
	var right_line := HSeparator.new()
	right_line.custom_minimum_size.x = 48
	ornament.add_child(right_line)
	content.add_child(ornament)

	var campaign := _make_button("⚔   НАЧАТЬ КАМПАНИЮ", true)
	campaign.pressed.connect(func() -> void:
		get_tree().change_scene_to_file("res://scenes/Battle.tscn")
	)
	content.add_child(campaign)

	var help_dialog := AcceptDialog.new()
	help_dialog.title = "Как управлять"
	help_dialog.dialog_text = "ПК: ЛКМ — выбрать отряд или протянуть рамку; Shift — добавить к выбору; ПКМ — приказ, двойной ПКМ — атака-марш; WASD — камера; колесо — масштаб.\n\nAndroid: кнопка «Армия» выбирает боевые отряды; касание — выбрать или отдать приказ; перетаскивание одним пальцем по свободному месту — двигать камеру; щипок двумя пальцами — масштабировать.\n\nСтройка: выбери крестьянина, нажми кнопку здания и укажи свободное место рядом с аилом. Для найма войск нужны казарма или конюшня.\n\nВыбери отряды и нажми «Атака-марш», затем укажи цель. Крестьяне добывают ресурсы через кнопку «Собирать»."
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

	var controls := _make_label("ПК: ЛКМ/ПКМ · WASD · колесо\nAndroid: касание · перетаскивание камеры", 12, MUTED, true)
	controls.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(controls)

	var footer := _make_label("✦   ФАЗА 1 · ВЕРСИЯ 0.6   ✦", 10, GOLD, true)
	content.add_child(footer)
	_resized_menu()

func _make_label(caption: String, font_size: int, color: Color, centered: bool) -> Label:
	var label := Label.new()
	label.text = caption
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if centered else HORIZONTAL_ALIGNMENT_LEFT
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label
