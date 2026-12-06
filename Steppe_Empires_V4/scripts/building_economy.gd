extends RefCounted
class_name SteppeBuildingEconomy
## Pure rules for the city construction / economy loop (Role B).
## Keeps placement → construction → production → damage → repair
## testable without the full battle scene.

const REPAIR_COST_FRACTION := 0.35  # fraction of original wood cost to fully repair
const REPAIR_HP_PER_SECOND := 25.0


static func is_constructible(kind: String, building_defs: Dictionary) -> bool:
	return building_defs.has(kind) and str(kind) != "palace" and str(kind) != "wall"


static func can_place(kind: String, position: Vector2, buildings: Array, aul_pos: Vector2, max_distance: float = 1050.0) -> Dictionary:
	if not is_constructible(kind, {"house": {}, "barracks": {}, "stable": {}, "smithy": {}, "market": {}, "watchtower": {}}):
		return {"ok": false, "reason": "unknown_or_forbidden_kind"}
	if position.distance_to(aul_pos) > max_distance:
		return {"ok": false, "reason": "outside_territory"}
	for building in buildings:
		if Vector2(building.get("pos", Vector2.ZERO)).distance_to(position) < 115.0:
			return {"ok": false, "reason": "occupied"}
	return {"ok": true, "reason": ""}


static func start_construction(kind: String, position: Vector2, enemy: bool, building_defs: Dictionary, next_id: int) -> Dictionary:
	var data: Dictionary = building_defs.get(kind, {})
	if data.is_empty():
		return {}
	var hp := float(data.get("hp", 300.0))
	return {
		"id": next_id,
		"kind": kind,
		"name": str(data.get("name", kind)),
		"pos": position,
		"hp": 1.0,
		"max_hp": hp,
		"enemy": enemy,
		"completed": false,
		"progress": 0.0,
		"build_time": float(data.get("build_time", 18.0)),
		"builder_id": -1,
		"defense_cooldown": 0.0,
		"rotation": 0.0
	}


static func advance_construction(building: Dictionary, delta: float, builder_present: bool) -> Dictionary:
	var updated := building.duplicate(true)
	if bool(updated.get("completed", false)) or float(updated.get("hp", 0.0)) <= 0.0:
		return updated
	if not builder_present:
		return updated
	var construction_time := maxf(1.0, float(updated.get("build_time", 18.0)))
	updated["progress"] = minf(1.0, float(updated.get("progress", 0.0)) + delta / construction_time)
	updated["hp"] = maxf(1.0, float(updated["max_hp"]) * float(updated["progress"]))
	if float(updated["progress"]) >= 1.0:
		updated["completed"] = true
		updated["progress"] = 1.0
		updated["hp"] = float(updated["max_hp"])
	return updated


static func population_limit_bonus(kind: String, completed: bool, enemy: bool) -> int:
	if completed and not enemy and kind == "house":
		return 10
	return 0


static func can_repair(building: Dictionary) -> bool:
	if not bool(building.get("completed", false)):
		return false
	if float(building.get("hp", 0.0)) <= 0.0:
		return false
	return float(building.get("hp", 0.0)) < float(building.get("max_hp", 1.0)) - 0.5


static func repair_wood_cost(building: Dictionary, building_defs: Dictionary) -> int:
	var kind := str(building.get("kind", ""))
	var data: Dictionary = building_defs.get(kind, {})
	var base_cost: Array = data.get("cost", [0, 0, 0])
	var wood := int(base_cost[1]) if base_cost.size() > 1 else 0
	var missing_ratio := 1.0 - clampf(float(building.get("hp", 0.0)) / maxf(1.0, float(building.get("max_hp", 1.0))), 0.0, 1.0)
	return maxi(1, ceili(float(wood) * REPAIR_COST_FRACTION * missing_ratio))


static func apply_repair(building: Dictionary, delta: float, worker_present: bool) -> Dictionary:
	var updated := building.duplicate(true)
	if not can_repair(updated) or not worker_present:
		return updated
	var max_hp := float(updated.get("max_hp", 1.0))
	updated["hp"] = minf(max_hp, float(updated.get("hp", 0.0)) + REPAIR_HP_PER_SECOND * delta)
	if float(updated["hp"]) >= max_hp - 0.01:
		updated["hp"] = max_hp
	return updated


static func apply_damage(building: Dictionary, amount: float) -> Dictionary:
	var updated := building.duplicate(true)
	updated["hp"] = maxf(0.0, float(updated.get("hp", 0.0)) - maxf(0.0, amount))
	return updated


## Simple operational production for completed non-enemy buildings.
## Market generates a small passive gold trickle; other buildings are markers for recruitment.
static func production_tick(buildings: Array, delta: float, remainders: Dictionary) -> Dictionary:
	var updated_remainders := remainders.duplicate(true)
	var produced := {"food": 0, "wood": 0, "gold": 0}
	var market_rate := 0.08  # gold per second per completed market
	for building in buildings:
		if not bool(building.get("completed", false)) or bool(building.get("enemy", true)):
			continue
		if float(building.get("hp", 0.0)) <= 0.0:
			continue
		if str(building.get("kind", "")) == "market":
			var acc := float(updated_remainders.get("market_gold", 0.0)) + market_rate * delta
			var whole := floori(acc)
			updated_remainders["market_gold"] = acc - float(whole)
			produced["gold"] += whole
	return {"produced": produced, "remainders": updated_remainders}
