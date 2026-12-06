extends RefCounted
class_name SteppeFertility
## Regional fertility / irrigation (Phase 3 design).

const MIN_FERTILITY := 50.0
const MAX_FERTILITY := 100.0
const PLUNDER_PENALTY := 8.0
const WAR_MINUTE_PENALTY := 1.0
const IRRIGATION_COST_WOOD := 400
const IRRIGATION_COST_STONE := 200
const IRRIGATION_SECONDS := 40.0
const IRRIGATION_BONUS := 15.0
const IRRIGATION_FLOOR := 70.0


static func feature_enabled(features: Dictionary) -> bool:
	return bool(features.get("fertility", false))


static func clamp_fertility(value: float) -> float:
	return clampf(value, MIN_FERTILITY, MAX_FERTILITY)


static func on_city_plundered(fertility: float) -> float:
	return clamp_fertility(fertility - PLUNDER_PENALTY)


static func on_war_minute(fertility: float) -> float:
	return clamp_fertility(fertility - WAR_MINUTE_PENALTY)


static func food_multiplier(fertility: float) -> float:
	return clamp_fertility(fertility) / 100.0


static func can_irrigate(wood: int, stone: int, already_building: bool) -> bool:
	return not already_building and wood >= IRRIGATION_COST_WOOD and stone >= IRRIGATION_COST_STONE


static func start_irrigation(wood: int, stone: int) -> Dictionary:
	if wood < IRRIGATION_COST_WOOD or stone < IRRIGATION_COST_STONE:
		return {"accepted": false, "wood": wood, "stone": stone, "timer": 0.0}
	return {
		"accepted": true,
		"wood": wood - IRRIGATION_COST_WOOD,
		"stone": stone - IRRIGATION_COST_STONE,
		"timer": IRRIGATION_SECONDS
	}


static func tick_irrigation(timer: float, fertility: float, delta: float) -> Dictionary:
	if timer <= 0.0:
		return {"timer": 0.0, "fertility": fertility, "completed": false}
	var left := timer - delta
	if left <= 0.0:
		return {
			"timer": 0.0,
			"fertility": clamp_fertility(fertility + IRRIGATION_BONUS),
			"completed": true
		}
	return {"timer": left, "fertility": fertility, "completed": false}


static func apply_irrigation_floor(fertility: float, has_regional_irrigation_wonder: bool) -> float:
	if has_regional_irrigation_wonder:
		return maxf(fertility, IRRIGATION_FLOOR)
	return fertility
