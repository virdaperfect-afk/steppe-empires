extends Node
## Live campaign bridge for the Battle scene. Tracks objectives, rewards and unlocks.

const Director = preload("res://scripts/campaign_director.gd")
static var campaign_requested := false
const SAVE_PATH := "user://steppe_campaign_progress.cfg"
const SCENARIOS := ["ail", "two_tribes", "gorge", "council", "steppe", "bukhara_city", "finale"]
var battle: Node
var state: Dictionary = {}
var progression: Dictionary = {}
var seen_enemies: Dictionary = {}
var defeated_enemies: Dictionary = {}
var completed_caravans: Dictionary = {}
var max_stockpile := 0
var finale_wave_timer := 0.0
var finale_wave_index := 0
var timer := 0.0
var finished := false
var title_label: Label
var objectives_label: Label
var action_button: Button

func _ready() -> void:
	if not campaign_requested:
		queue_free()
		return
	campaign_requested = false
	battle = get_parent()
	progression = _load_progression()
	var starting_resources: Dictionary = battle.get("resources")
	max_stockpile = int(starting_resources.get("food", 0)) + int(starting_resources.get("wood", 0)) + int(starting_resources.get("gold", 0))
	var scenario := _next_scenario()
	if scenario.is_empty():
		finished = true
		_build_hud("КАМПАНИЯ ЗАВЕРШЕНА", "Все исторические сценарии пройдены.")
	else:
		state = Director.create_campaign_state(scenario, progression)
		if state.is_empty():
			push_error("Campaign scenario failed to initialize: " + scenario)
			return
		if scenario == "council":
			battle.set("campaign_truce_until", float(battle.get("game_time")) + 90.0)
			if battle.has_method("_set_status"):
				battle.call("_set_status", "Совет племён: действует 90-секундное перемирие. Боевые действия временно запрещены.")
		_build_hud(str(state.get("title", "Кампания")), "")
		_scan_enemies()
		_refresh_hud()

func _process(delta: float) -> void:
	if finished or state.is_empty() or bool(state.get("victory", false)):
		return
	timer += delta
	if timer < 0.25:
		return
	timer = 0.0
	var snapshot := _snapshot()
	state = Director.advance_campaign_state(state, snapshot)
	_refresh_hud()
	if bool(state.get("victory", false)):
		_finish_campaign()
		return
	if str(state.get("scenario_id", "")) == "finale" and finale_wave_index < 4:
		finale_wave_timer += delta
		if finale_wave_timer >= 45.0:
			finale_wave_timer -= 45.0
			finale_wave_index += 1
			_spawn_finale_wave()

func _snapshot() -> Dictionary:
	var current: Dictionary = {}
	var units: Array = battle.get("units")
	for unit in units:
		if not unit is Dictionary:
			continue
		var unit_id := int(unit.get("id", -1))
		if str(unit.get("kind", "")) == "caravan" and bool(unit.get("caravan_completed", false)) and unit_id >= 0:
			completed_caravans[unit_id] = true
		if not bool(unit.get("enemy", false)):
			continue
		if unit_id < 0:
			continue
		current[unit_id] = true
		seen_enemies[unit_id] = true
		if float(unit.get("hp", 0.0)) <= 0.0:
			defeated_enemies[unit_id] = true
	for unit_id in seen_enemies:
		if not current.has(unit_id):
			defeated_enemies[unit_id] = true
	var friendly_buildings := 0
	for building in battle.get("buildings"):
		if building is Dictionary and not bool(building.get("enemy", true)) and bool(building.get("completed", false)) and float(building.get("hp", 1.0)) > 0.0:
			friendly_buildings += 1
	var allied_tribes := 0
	var resolved_tribes := 0
	for tribe in battle.get("tribes"):
		if not tribe is Dictionary:
			continue
		if bool(tribe.get("alliance", false)) and not bool(tribe.get("destroyed", false)):
			allied_tribes += 1
		if bool(tribe.get("alliance", false)) or bool(tribe.get("vassal", false)) or bool(tribe.get("joined", false)) or bool(tribe.get("destroyed", false)):
			resolved_tribes += 1
	var city_state: Dictionary = battle.get("city_state")
	var current_resources: Dictionary = battle.get("resources")
	var current_stockpile := int(current_resources.get("food", 0)) + int(current_resources.get("wood", 0)) + int(current_resources.get("gold", 0))
	max_stockpile = maxi(max_stockpile, current_stockpile)
	return {
		"resources": current_resources.duplicate(true),
		"stockpile_total": max_stockpile,
		"friendly_completed_buildings": friendly_buildings,
		"enemy_units_defeated": defeated_enemies.size(),
		"completed_caravans": completed_caravans.size(),
		"tribe_alliances": allied_tribes,
		"tribes_resolved": resolved_tribes,
		"player_flanking_kills": int(battle.get("player_flanking_kills")),
		"city_captured": bool(city_state.get("captured", false)),
		"elapsed_seconds": floori(float(battle.get("game_time")))
	}

func _scan_enemies() -> void:
	for unit in battle.get("units"):
		if unit is Dictionary and bool(unit.get("enemy", false)):
			seen_enemies[int(unit.get("id", -1))] = true

func _spawn_finale_wave() -> void:
	var spear_count := 3 + finale_wave_index
	var archer_count := 1 + floori(float(finale_wave_index) / 2.0)
	for index in range(spear_count):
		var position := Vector2(2800.0 + float(index % 3) * 34.0, 1450.0 + float(index / 3) * 34.0)
		battle.call("_spawn", "spear", position, true)
	for index in range(archer_count):
		var position := Vector2(2910.0 + float(index) * 38.0, 1380.0)
		battle.call("_spawn", "archer", position, true)
	if battle.has_method("_set_status"):
		battle.call("_set_status", "Финал: к ханской ставке движется волна %d из 4." % finale_wave_index)
	_refresh_hud()


func _finish_campaign() -> void:
	if finished:
		return
	finished = true
	progression = Director.complete_campaign_scenario(progression, state)
	var claim := Director.claim_campaign_rewards(state)
	state = claim.get("state", state)
	var rewards: Dictionary = claim.get("rewards", {})
	var resources: Dictionary = battle.get("resources")
	for key in ["food", "wood", "gold"]:
		if rewards.has(key):
			resources[key] = int(resources.get(key, 0)) + int(rewards[key])
	battle.set("resources", resources)
	if rewards.has("authority"):
		battle.set("player_authority", float(battle.get("player_authority")) + float(rewards["authority"]))
	_save_progression()
	title_label.text = "ПОБЕДА · " + str(state.get("title", ""))
	var reward_text: Array[String] = []
	for key in rewards:
		reward_text.append("%s +%d" % [str(key), int(rewards[key])])
	objectives_label.text = "Все цели выполнены.\nНаграда: " + ", ".join(reward_text) + "\nПрогресс сохранён."
	if battle.has_method("_set_status"):
		battle.call("_set_status", "Победа в кампании! Награды зачислены.")
	var next_scenario := _next_scenario()
	if next_scenario.is_empty():
		action_button.text = "В главное меню"
	else:
		action_button.text = "Следующая глава"
	action_button.disabled = false

func _refresh_hud() -> void:
	var lines: Array[String] = ["ЦЕЛИ КАМПАНИИ"]
	for objective in state.get("objectives", []):
		var marker := "✓" if bool(objective.get("completed", false)) else "○"
		lines.append("%s %s: %d/%d" % [marker, str(objective.get("title", "Цель")), int(objective.get("progress", 0)), int(objective.get("target", 0))])
	if str(state.get("scenario_id", "")) == "finale":
		lines.append("ВОЛНЫ ПРОТИВНИКА: %d/4" % finale_wave_index)
	objectives_label.text = "\n".join(lines)

func _build_hud(title_text: String, details: String) -> void:
	var layer := CanvasLayer.new()
	layer.name = "CampaignHUD"
	layer.layer = 5
	add_child(layer)
	var panel := PanelContainer.new()
	panel.position = Vector2(10, 560)
	panel.custom_minimum_size = Vector2(500, 205)
	layer.add_child(panel)
	var column := VBoxContainer.new()
	panel.add_child(column)
	title_label = Label.new()
	title_label.text = title_text
	title_label.add_theme_font_size_override("font_size", 17)
	column.add_child(title_label)
	objectives_label = Label.new()
	objectives_label.text = details
	objectives_label.custom_minimum_size = Vector2(470, 115)
	objectives_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(objectives_label)
	action_button = Button.new()
	action_button.text = "В главное меню"
	action_button.pressed.connect(_on_campaign_action)
	column.add_child(action_button)
	action_button.disabled = not finished

func _on_campaign_action() -> void:
	if finished and not _next_scenario().is_empty():
		campaign_requested = true
		get_tree().change_scene_to_file("res://scenes/Battle.tscn")
	else:
		campaign_requested = false
		get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")

func _load_progression() -> Dictionary:
	var config := ConfigFile.new()
	var completed: Array[String] = []
	if config.load(SAVE_PATH) == OK:
		var saved: Variant = config.get_value("campaign", "completed_scenarios", [])
		if saved is Array:
			for item in saved:
				completed.append(str(item))
	return Director.create_campaign_progression(completed)

func _save_progression() -> void:
	var config := ConfigFile.new()
	config.set_value("campaign", "completed_scenarios", progression.get("completed_scenarios", []))
	var error := config.save(SAVE_PATH)
	if error != OK:
		push_error("Campaign save failed: %s" % error)

func _next_scenario() -> String:
	var completed: Array[String] = []
	for item in progression.get("completed_scenarios", []):
		completed.append(str(item))
	for scenario in SCENARIOS:
		if scenario not in completed and Director.is_scenario_unlocked(scenario, completed):
			return scenario
	return ""
