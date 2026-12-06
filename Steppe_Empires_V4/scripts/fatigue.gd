extends RefCounted
class_name SteppeFatigue
## Unit fatigue 0–100 (Phase 3 design).

const MARCH_PER_10S := 1.0
const COMBAT_ADD := 5.0
const WINTER_NO_FOOD := 10.0
const REST_PER_SEC := 5.0
const HIGH_THRESHOLD := 60.0
const DAMAGE_MULT_HIGH := 0.85
const MORALE_PENALTY_HIGH := 10.0


static func on_march(fatigue: float, seconds: float) -> float:
	return clampf(fatigue + MARCH_PER_10S * (seconds / 10.0), 0.0, 100.0)


static func on_combat(fatigue: float) -> float:
	return clampf(fatigue + COMBAT_ADD, 0.0, 100.0)


static func on_winter_combat_no_food(fatigue: float, winter: bool, food_ok: bool) -> float:
	if winter and not food_ok:
		return clampf(fatigue + WINTER_NO_FOOD, 0.0, 100.0)
	return fatigue


static func rest_in_city(fatigue: float, delta: float) -> float:
	return clampf(fatigue - REST_PER_SEC * delta, 0.0, 100.0)


static func is_high(fatigue: float) -> bool:
	return fatigue > HIGH_THRESHOLD


static func damage_multiplier(fatigue: float) -> float:
	return DAMAGE_MULT_HIGH if is_high(fatigue) else 1.0


static func morale_penalty(fatigue: float) -> float:
	return MORALE_PENALTY_HIGH if is_high(fatigue) else 0.0
