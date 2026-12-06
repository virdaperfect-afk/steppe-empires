extends RefCounted
class_name SteppeExperience
## Unit/squad experience 0–3 (Phase 3 design).

const KILLS_PER_LEVEL := 4
const MAX_LEVEL := 3


static func level_from_kills(kills: int) -> int:
	return clampi(int(kills / KILLS_PER_LEVEL), 0, MAX_LEVEL)


static func damage_multiplier(level: int) -> float:
	match clampi(level, 0, MAX_LEVEL):
		1: return 1.05
		2: return 1.10
		3: return 1.15
		_: return 1.0


static func hp_multiplier(level: int) -> float:
	match clampi(level, 0, MAX_LEVEL):
		2: return 1.05
		3: return 1.10
		_: return 1.0


static func morale_loss_multiplier(level: int) -> float:
	# Level 3: morale falls 25% slower → loss ×0.75
	return 0.75 if clampi(level, 0, MAX_LEVEL) >= 3 else 1.0


static func register_kill(kills: int) -> Dictionary:
	var new_kills := kills + 1
	return {"kills": new_kills, "level": level_from_kills(new_kills)}
