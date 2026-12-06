extends RefCounted
class_name SteppePrisoners
## Prisoner capture and resolution (Phase 3 feature, design doc).
## After a fight: up to 20% of defeated survivors become prisoners (max 10 per battle).
## Actions: execute, release, enslave, recruit.

const CAPTURE_RATIO := 0.20
const CAPTURE_MAX_PER_BATTLE := 10
const RECRUIT_GOLD_PER_HEAD := 20


static func feature_enabled(features: Dictionary) -> bool:
	return bool(features.get("prisoners", false))


static func capture_from_casualties(defeated_survivors: int, already_captured: int = 0) -> int:
	if defeated_survivors <= 0:
		return 0
	var raw := int(floor(float(defeated_survivors) * CAPTURE_RATIO))
	var room := maxi(0, CAPTURE_MAX_PER_BATTLE - already_captured)
	return clampi(raw, 0, room)


static func execute(prisoners: int, fear: float, respect: float) -> Dictionary:
	if prisoners <= 0:
		return {"prisoners": 0, "fear": fear, "respect": respect, "accepted": false}
	return {
		"prisoners": 0,
		"fear": clampf(fear + 5.0 * float(prisoners), -100.0, 100.0),
		"respect": clampf(respect - 5.0 * float(prisoners), -100.0, 100.0),
		"accepted": true
	}


static func release(prisoners: int, respect: float) -> Dictionary:
	if prisoners <= 0:
		return {"prisoners": 0, "respect": respect, "accepted": false}
	return {
		"prisoners": 0,
		"respect": clampf(respect + 3.0 * float(prisoners), -100.0, 100.0),
		"accepted": true
	}


static func enslave(prisoners: int, slaves: int) -> Dictionary:
	if prisoners <= 0:
		return {"prisoners": 0, "slaves": slaves, "accepted": false}
	return {
		"prisoners": 0,
		"slaves": slaves + prisoners,
		"accepted": true
	}


static func recruit_cost(prisoners: int) -> int:
	return maxi(0, prisoners) * RECRUIT_GOLD_PER_HEAD


static func recruit(prisoners: int, gold: int) -> Dictionary:
	var cost := recruit_cost(prisoners)
	if prisoners <= 0 or gold < cost:
		return {"prisoners": prisoners, "gold": gold, "recruited": 0, "accepted": false}
	return {
		"prisoners": 0,
		"gold": gold - cost,
		"recruited": prisoners,
		"morale": 50.0,
		"experience": 0,
		"accepted": true
	}
