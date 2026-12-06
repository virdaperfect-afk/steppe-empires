extends RefCounted
class_name SteppeCampaignDirector
## Campaign objective and world-event rules (Role E).
## Deterministic campaign rules consumed by campaign_runtime.gd in the live Battle scene.

const OBJECTIVE_TYPES := ["stockpile", "own_buildings", "survive", "defeat_units", "hold_positions", "capture_city", "complete_caravans", "tribe_alliances", "tribes_resolved", "flank_kills", "alliances_at_time"]
const SEASONS := ["Зима", "Весна", "Лето", "Осень"]

const TERRAIN_FERTILITY := {
	"grassland": 100.0,
	"river_valley": 120.0,
	"steppe": 85.0,
	"forest": 65.0,
	"desert": 20.0,
	"mountain": 35.0
}

static func pasture_capacity(terrain: String, fertility: float, domain_size: int, stewardship: float = 0.0) -> float:
	if not TERRAIN_FERTILITY.has(terrain) or domain_size <= 0:
		return 0.0
	var terrain_factor: float = TERRAIN_FERTILITY[terrain] / 100.0
	var domain_factor := sqrt(float(domain_size))
	var skill_factor := clampf(1.0 + stewardship * 0.005, 0.75, 1.5)
	return maxf(0.0, fertility) * terrain_factor * domain_factor * skill_factor

static func update_pasture_fertility(fertility: float, herd: int, grazing_rate: float, recovery_rate: float, delta: float) -> float:
	if delta <= 0.0:
		return clampf(fertility, 0.0, 100.0)
	var grazing := maxf(0.0, float(herd)) * maxf(0.0, grazing_rate) * delta
	var recovery := maxf(0.0, recovery_rate) * delta
	return clampf(fertility - grazing + recovery, 0.0, 100.0)

static func migration_route_cost(distance: float, terrain_sequence: Array[String]) -> float:
	if distance < 0.0:
		return INF
	var terrain_cost := 0.0
	for terrain in terrain_sequence:
		match terrain:
			"grassland", "river_valley":
				terrain_cost += 1.0
			"steppe":
				terrain_cost += 1.1
			"forest":
				terrain_cost += 1.35
			"mountain":
				terrain_cost += 2.0
			"desert":
				terrain_cost += 2.4
			_:
				terrain_cost += 1.5
	return distance * (1.0 + terrain_cost / maxf(1.0, float(terrain_sequence.size())) * 0.25)

static func choose_migration_destination(candidates: Array[Dictionary], herd: int) -> Dictionary:
	var best: Dictionary = {}
	var best_score := -INF
	if herd <= 0:
		return best
	for candidate in candidates:
		if bool(candidate.get("occupied", false)) or bool(candidate.get("hostile", false)):
			continue
		var fertility := clampf(float(candidate.get("fertility", 0.0)), 0.0, 100.0)
		var capacity := maxf(0.0, float(candidate.get("capacity", 0.0)))
		var distance := maxf(0.0, float(candidate.get("route_cost", INF)))
		if capacity < float(herd) or distance == INF:
			continue
		var score := fertility * 0.7 + minf(capacity / float(herd), 3.0) * 10.0 - distance * 0.05
		if score > best_score:
			best_score = score
			best = candidate.duplicate(true)
	return best

static func should_migrate(fertility: float, herd: int, capacity: float, low_fertility_threshold: float = 25.0) -> bool:
	return herd > 0 and (capacity < float(herd) or fertility <= clampf(low_fertility_threshold, 0.0, 100.0))

static func subject_obedience_score(relation: float, friendship: float, granted_position: bool, intimidation: float = 0.0) -> float:
	var score := relation * 0.55 + friendship * 0.25 + clampf(intimidation, 0.0, 100.0) * 0.20
	if granted_position:
		score += 10.0
	return clampf(score, 0.0, 100.0)

static func follows_migration(obedience: float, threshold: float = 50.0) -> bool:
	return obedience >= clampf(threshold, 0.0, 100.0)

static func scenario_definition(scenario_id: String) -> Dictionary:
	## Historical-inspired campaign briefs; rewards are granted by the caller after victory.
	var scenarios := {
		"ail": {
			"title": "Аил",
			"era": "Средняя Азия, конец XIV века",
			"description": "Освойте бой кыргызской конницы и нанесите первый фланговый удар батыров.",
			"objectives": [
				create_objective("defeat_units", 3, "Разбить первый вражеский отряд"),
				create_objective("flank_kills", 1, "Уничтожить врага фланговой атакой батыров")
			],
			"rewards": {"gold": 80, "food": 100}
		},
		"two_tribes": {
			"title": "Два племени",
			"era": "Средняя Азия, конец XIV века",
			"description": "Добейтесь подчинения двух соседних племён: союзом, вассалитетом или военной победой.",
			"objectives": [
				create_objective("tribes_resolved", 2, "Разрешить судьбу двух племён")
			],
			"rewards": {"gold": 120, "authority": 5}
		},
		"gorge": {
			"title": "Ущелье",
			"era": "Горные проходы Тянь-Шаня",
			"description": "Перехватите вражескую колонну и используйте батыров для ударов с фланга.",
			"objectives": [
				create_objective("defeat_units", 6, "Разбить вражескую колонну"),
				create_objective("flank_kills", 3, "Провести три результативные фланговые атаки")
			],
			"rewards": {"gold": 150, "authority": 8}
		},
		"council": {
			"title": "Совет",
			"era": "Степные ставки",
			"description": "Удержите перемирие и добейтесь союза двух племён дипломатией.",
			"objectives": [
				create_objective("survive", 90, "Выдержать первые 90 секунд совета"),
				create_objective("alliances_at_time", 2, "Иметь два союза к концу совета")
			],
			"rewards": {"gold": 180, "authority": 12}
		},
		"steppe": {
			"title": "Степь",
			"era": "Северные кочевья",
			"description": "Решите судьбу степного племени: склоните его к союзу или одержите победу над ставкой.",
			"objectives": [
				create_objective("tribes_resolved", 1, "Подчинить одно степное племя")
			],
			"rewards": {"gold": 160, "food": 120}
		},
		"bukhara_city": {
			"title": "Бухарский город",
			"era": "Центральная Азия, XV век",
			"description": "Сломите оборону Бухары и возьмите дворец штурмом или примите почётную сдачу.",
			"objectives": [
				create_objective("stockpile", 1200, "Подготовить припасы"),
				create_objective("defeat_units", 12, "Разбить защитников"),
				create_objective("own_buildings", 4, "Развернуть укреплённый лагерь"),
				create_objective("capture_city", 1, "Взять дворец или принять почётную сдачу")
			],
			"rewards": {"gold": 250, "authority": 10}
		},
		"finale": {
			"title": "Финал",
			"era": "Степная конфедерация",
			"description": "Удержите ханскую ставку под натиском противника и сохраните союз двух племён.",
			"objectives": [
				create_objective("survive", 240, "Удерживать ставку четыре минуты"),
				create_objective("alliances_at_time", 2, "Сохранить два союза до конца обороны", 240)
			],
			"rewards": {"gold": 400, "authority": 25}
		}
	}
	if not scenarios.has(scenario_id):
		return {}
	return scenarios[scenario_id].duplicate(true)

const SCENARIO_PREREQUISITES := {
	"ail": [],
	"two_tribes": ["ail"],
	"gorge": ["two_tribes"],
	"council": ["gorge"],
	"steppe": ["council"],
	"bukhara_city": ["steppe"],
	"finale": ["bukhara_city"]
}

static func create_campaign_progression(completed_scenarios: Array[String] = []) -> Dictionary:
	var completed: Array[String] = []
	for scenario_id in completed_scenarios:
		if SCENARIO_PREREQUISITES.has(scenario_id) and scenario_id not in completed:
			completed.append(scenario_id)
	var unlocked: Array[String] = []
	for scenario_id in SCENARIO_PREREQUISITES:
		if is_scenario_unlocked(scenario_id, completed):
			unlocked.append(scenario_id)
	return {"completed_scenarios": completed, "unlocked_scenarios": unlocked}

static func is_scenario_unlocked(scenario_id: String, completed_scenarios: Array[String] = []) -> bool:
	if not SCENARIO_PREREQUISITES.has(scenario_id):
		return false
	for prerequisite in SCENARIO_PREREQUISITES[scenario_id]:
		if prerequisite not in completed_scenarios:
			return false
	return true

static func complete_campaign_scenario(progression: Dictionary, campaign_state: Dictionary) -> Dictionary:
	var updated := progression.duplicate(true)
	var scenario_id := str(campaign_state.get("scenario_id", ""))
	if not bool(campaign_state.get("victory", false)) or not SCENARIO_PREREQUISITES.has(scenario_id):
		return create_campaign_progression(_string_array(updated.get("completed_scenarios", [])))
	var completed := _string_array(updated.get("completed_scenarios", []))
	if scenario_id not in completed:
		completed.append(scenario_id)
	return create_campaign_progression(completed)

static func _string_array(values: Array) -> Array[String]:
	var result: Array[String] = []
	for value in values:
		result.append(str(value))
	return result

static func create_campaign_state(scenario_id: String, progression: Dictionary = {}) -> Dictionary:
	if not progression.is_empty() and not is_scenario_unlocked(scenario_id, _string_array(progression.get("completed_scenarios", []))):
		return {}
	var scenario := scenario_definition(scenario_id)
	if scenario.is_empty():
		return {}
	return {
		"scenario_id": scenario_id,
		"title": str(scenario.get("title", "")),
		"objectives": scenario.get("objectives", []).duplicate(true),
		"rewards": scenario.get("rewards", {}).duplicate(true),
		"elapsed_seconds": 0,
		"victory": false,
		"rewards_claimed": false
	}

static func advance_campaign_state(state: Dictionary, snapshot: Dictionary) -> Dictionary:
	var updated := state.duplicate(true)
	if updated.is_empty() or bool(updated.get("victory", false)):
		return updated
	var safe_snapshot := snapshot.duplicate(true)
	safe_snapshot["elapsed_seconds"] = maxi(int(updated.get("elapsed_seconds", 0)), int(snapshot.get("elapsed_seconds", 0)))
	var objective_list: Array[Dictionary] = []
	for objective in updated.get("objectives", []):
		if objective is Dictionary:
			objective_list.append(objective)
	var evaluation := evaluate_campaign(objective_list, safe_snapshot)
	updated["objectives"] = evaluation.get("objectives", []).duplicate(true)
	updated["elapsed_seconds"] = int(safe_snapshot["elapsed_seconds"])
	updated["victory"] = bool(evaluation.get("victory", false))
	return updated

static func claim_campaign_rewards(state: Dictionary) -> Dictionary:
	var updated := state.duplicate(true)
	if updated.is_empty() or not bool(updated.get("victory", false)) or bool(updated.get("rewards_claimed", false)):
		return {"state": updated, "rewards": {}}
	updated["rewards_claimed"] = true
	return {
		"state": updated,
		"rewards": updated.get("rewards", {}).duplicate(true)
	}

static func create_objective(kind: String, target: int, title: String = "", duration_seconds: int = 90) -> Dictionary:
	if kind not in OBJECTIVE_TYPES or target <= 0:
		return {}
	var objective := {
		"kind": kind,
		"target": target,
		"title": title if not title.is_empty() else kind,
		"progress": 0,
		"completed": false
	}
	if kind == "alliances_at_time":
		objective["duration_seconds"] = maxi(1, duration_seconds)
	return objective

static func objective_progress(objective: Dictionary, snapshot: Dictionary) -> Dictionary:
	var updated := objective.duplicate(true)
	if updated.is_empty() or bool(updated.get("completed", false)):
		return updated
	var kind := str(updated.get("kind", ""))
	var target := maxi(1, int(updated.get("target", 1)))
	var progress := 0
	match kind:
		"stockpile":
			var resources: Dictionary = snapshot.get("resources", {})
			var current_stockpile := int(resources.get("food", 0)) + int(resources.get("wood", 0)) + int(resources.get("gold", 0))
			progress = mini(target, int(snapshot.get("stockpile_total", current_stockpile)))
		"own_buildings":
			progress = mini(target, int(snapshot.get("friendly_completed_buildings", 0)))
		"survive":
			progress = mini(target, int(snapshot.get("elapsed_seconds", 0)))
		"defeat_units":
			progress = mini(target, int(snapshot.get("enemy_units_defeated", 0)))
		"hold_positions":
			progress = mini(target, int(snapshot.get("held_objectives", 0)))
		"capture_city":
			progress = target if bool(snapshot.get("city_captured", false)) else 0
		"complete_caravans":
			progress = mini(target, int(snapshot.get("completed_caravans", 0)))
		"tribe_alliances":
			progress = mini(target, int(snapshot.get("tribe_alliances", 0)))
		"tribes_resolved":
			progress = mini(target, int(snapshot.get("tribes_resolved", 0)))
		"flank_kills":
			progress = mini(target, int(snapshot.get("player_flanking_kills", 0)))
		"alliances_at_time":
			progress = target if int(snapshot.get("elapsed_seconds", 0)) >= int(updated.get("duration_seconds", 90)) and int(snapshot.get("tribe_alliances", 0)) >= target else 0
	updated["progress"] = maxi(0, progress)
	updated["completed"] = int(updated["progress"]) >= target
	return updated

static func evaluate_campaign(objectives: Array[Dictionary], snapshot: Dictionary) -> Dictionary:
	var updated: Array[Dictionary] = []
	var completed := 0
	for objective in objectives:
		var result := objective_progress(objective, snapshot)
		updated.append(result)
		if bool(result.get("completed", false)):
			completed += 1
	return {
		"objectives": updated,
		"completed_count": completed,
		"total_count": updated.size(),
		"victory": not updated.is_empty() and completed == updated.size()
	}

static func world_event_for_season(season: String, year: int, cycle: int) -> Dictionary:
	## Stable event rotation: same inputs always produce the same event.
	var season_index := SEASONS.find(season)
	if season_index < 0:
		return {}
	var events := {
		"Зима": [
			{"id": "deep_snow", "title": "Глубокий снег", "food_modifier": 1.25, "cavalry_modifier": 0.9},
			{"id": "clear_frost", "title": "Ясный мороз", "food_modifier": 1.0, "cavalry_modifier": 1.05}
		],
		"Весна": [
			{"id": "muddy_roads", "title": "Размытые дороги", "food_modifier": 0.95, "cavalry_modifier": 0.85},
			{"id": "spring_rains", "title": "Весенние дожди", "food_modifier": 1.1, "cavalry_modifier": 0.95}
		],
		"Лето": [
			{"id": "caravan_season", "title": "Сезон караванов", "food_modifier": 1.0, "cavalry_modifier": 1.0},
			{"id": "dry_heat", "title": "Знойная засуха", "food_modifier": 0.85, "cavalry_modifier": 1.0}
		],
		"Осень": [
			{"id": "great_harvest", "title": "Большой урожай", "food_modifier": 1.3, "cavalry_modifier": 1.0},
			{"id": "early_winds", "title": "Ранние ветра", "food_modifier": 1.05, "cavalry_modifier": 0.95}
		]
	}
	var options: Array = events[season]
	var index := posmod(year + cycle + season_index, options.size())
	var result: Dictionary = options[index].duplicate(true)
	result["season"] = season
	result["year"] = maxi(1, year)
	return result

static func apply_event_to_food(base_amount: int, event: Dictionary) -> int:
	if base_amount <= 0:
		return 0
	return maxi(0, roundi(float(base_amount) * clampf(float(event.get("food_modifier", 1.0)), 0.0, 2.0)))

static func apply_event_to_cavalry_speed(base_speed: float, event: Dictionary) -> float:
	if base_speed <= 0.0:
		return 0.0
	return base_speed * clampf(float(event.get("cavalry_modifier", 1.0)), 0.5, 1.5)
