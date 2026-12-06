extends RefCounted
class_name SteppeNight
## Day/night cycle (Phase 3). Night 40s every 160s.

const CYCLE_SECONDS := 160.0
const NIGHT_LENGTH := 40.0
const ARCHER_ACCURACY_MULT := 0.75
const SURPRISE_MORALE := 10.0
const NIGHT_MARCH_SPEED := 1.10
const NIGHT_MARCH_DETECT_MULT := 0.80


static func feature_enabled(features: Dictionary) -> bool:
	return bool(features.get("night", false))


static func is_night(elapsed: float) -> bool:
	var t := fposmod(elapsed, CYCLE_SECONDS)
	return t < NIGHT_LENGTH


static func archer_accuracy(is_night_time: bool) -> float:
	return ARCHER_ACCURACY_MULT if is_night_time else 1.0


static func surprise_morale_penalty(is_night_time: bool, sudden_contact: bool) -> float:
	if is_night_time and sudden_contact:
		return SURPRISE_MORALE
	return 0.0


static func night_march_speed(is_night_time: bool, using_night_march: bool, is_cavalry: bool) -> float:
	if is_night_time and using_night_march and is_cavalry:
		return NIGHT_MARCH_SPEED
	return 1.0


static func detection_radius_mult(is_night_time: bool, using_night_march: bool) -> float:
	if is_night_time and using_night_march:
		return NIGHT_MARCH_DETECT_MULT
	return 1.0
