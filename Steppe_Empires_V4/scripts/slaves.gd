extends RefCounted
class_name SteppeSlaves
## Slave labour economy (Phase 3 design).

const PLUNDER_SLAVES := 10
const SLAVES_PER_GOLD := 5  # 5 slaves → +1 gold/s on mine
const LOYALTY_PENALTY_PER_SEC := 0.01
const RELEASE_RESPECT := 5.0


static func feature_enabled(features: Dictionary) -> bool:
	return bool(features.get("slaves", false))


static func from_plunder(current_slaves: int) -> int:
	return current_slaves + PLUNDER_SLAVES


static func mine_gold_per_second(slaves_on_mine: int) -> float:
	if slaves_on_mine <= 0:
		return 0.0
	return float(slaves_on_mine) / float(SLAVES_PER_GOLD)


static func loyalty_penalty(slaves_working_in_city: int) -> float:
	return LOYALTY_PENALTY_PER_SEC if slaves_working_in_city > 0 else 0.0


static func release_all(slaves: int, respect: float) -> Dictionary:
	if slaves <= 0:
		return {"slaves": 0, "respect": respect, "accepted": false}
	return {
		"slaves": 0,
		"respect": clampf(respect + RELEASE_RESPECT, -100.0, 100.0),
		"accepted": true
	}


static func assign_to_mine(slaves: int, assign: int) -> Dictionary:
	var n := clampi(assign, 0, slaves)
	return {"on_mine": n, "idle": slaves - n}
