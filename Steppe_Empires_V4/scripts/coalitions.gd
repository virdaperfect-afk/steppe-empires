extends RefCounted
class_name SteppeCoalitions
## AI coalitions against the player (Phase 3 design).

const CITY_THRESHOLD := 4
const FEAR_THRESHOLD := 60.0
const TRIBES_DESTROYED_THRESHOLD := 2
const JOIN_CHANCE := 0.30
const ATTACK_DELAY := 60.0
const BRIBE_GOLD := 300
const BRIBE_MIN_RESPECT := 20.0


static func feature_enabled(features: Dictionary) -> bool:
	return bool(features.get("coalitions", false))


static func should_consider(player_cities: int, fear: float, tribes_destroyed: int) -> bool:
	if player_cities <= CITY_THRESHOLD:
		return false
	return fear > FEAR_THRESHOLD or tribes_destroyed >= TRIBES_DESTROYED_THRESHOLD


static func nation_joins(relation: float, rng_value: float) -> bool:
	## Hostile nations (relation < 0) join with JOIN_CHANCE.
	if relation >= 0.0:
		return false
	return rng_value < JOIN_CHANCE


static func form_coalition(member_ids: Array) -> Dictionary:
	if member_ids.is_empty():
		return {"active": false, "members": [], "attack_in": 0.0}
	return {"active": true, "members": member_ids.duplicate(), "attack_in": ATTACK_DELAY}


static func tick(coalition: Dictionary, delta: float) -> Dictionary:
	var c := coalition.duplicate(true)
	if not bool(c.get("active", false)):
		return c
	c["attack_in"] = maxf(0.0, float(c.get("attack_in", 0.0)) - delta)
	return c


static func is_attack_due(coalition: Dictionary) -> bool:
	return bool(coalition.get("active", false)) and float(coalition.get("attack_in", 1.0)) <= 0.0


static func bribe_leave(member_id: String, gold: int, respect: float, members: Array) -> Dictionary:
	if gold < BRIBE_GOLD or respect <= BRIBE_MIN_RESPECT:
		return {"accepted": false, "gold": gold, "members": members}
	if member_id not in members:
		return {"accepted": false, "gold": gold, "members": members}
	var left: Array = []
	for m in members:
		if str(m) != member_id:
			left.append(m)
	return {"accepted": true, "gold": gold - BRIBE_GOLD, "members": left}


static func marriage_leave(member_id: String, members: Array) -> Array:
	var left: Array = []
	for m in members:
		if str(m) != member_id:
			left.append(m)
	return left
