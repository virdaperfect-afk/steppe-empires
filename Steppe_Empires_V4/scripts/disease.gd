extends RefCounted
class_name SteppeDisease
## Disease from overcrowding + low food (Phase 3).

const CLUSTER_UNITS := 25
const CLUSTER_RADIUS := 100.0
const CLUSTER_SECONDS := 40.0
const INFECTION_CHANCE := 0.05
const CHECK_INTERVAL := 10.0
const SICK_SPEED_MULT := 0.80
const SICK_DPS := 2.0
const SICK_DURATION := 15.0


static func feature_enabled(features: Dictionary) -> bool:
	return bool(features.get("disease", false))


static func cluster_risk(unit_count_in_radius: int, seconds_packed: float, food_low: bool) -> bool:
	return food_low and unit_count_in_radius >= CLUSTER_UNITS and seconds_packed >= CLUSTER_SECONDS


static func infection_roll(rng_value: float) -> bool:
	return rng_value < INFECTION_CHANCE


static func apply_sickness(unit: Dictionary) -> Dictionary:
	var u := unit.duplicate(true)
	u["sick"] = true
	u["sick_timer"] = SICK_DURATION
	return u


static func tick_sickness(unit: Dictionary, delta: float) -> Dictionary:
	var u := unit.duplicate(true)
	if not bool(u.get("sick", false)):
		return u
	u["sick_timer"] = float(u.get("sick_timer", 0.0)) - delta
	u["hp"] = maxf(0.0, float(u.get("hp", 0.0)) - SICK_DPS * delta)
	if float(u["sick_timer"]) <= 0.0:
		u["sick"] = false
		u["sick_timer"] = 0.0
	return u


static func speed_multiplier(unit: Dictionary) -> float:
	return SICK_SPEED_MULT if bool(unit.get("sick", false)) else 1.0
