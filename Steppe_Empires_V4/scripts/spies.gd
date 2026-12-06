extends RefCounted
class_name SteppeSpies
## Espionage missions (Phase 3 design).

const HIRE_GOLD := 80
const FAIL_CHANCE := 0.25
const REVEAL_RADIUS := 400.0
const REVEAL_SECONDS := 30.0
const PROVOKE_LOYALTY := 15.0
const BRIBE_FIDELITY := 25.0


static func feature_enabled(features: Dictionary) -> bool:
	return bool(features.get("spies", false))


static func can_hire(gold: int, already_has_spy: bool) -> bool:
	return gold >= HIRE_GOLD and not already_has_spy


static func hire(gold: int) -> Dictionary:
	if gold < HIRE_GOLD:
		return {"accepted": false, "gold": gold, "has_spy": false}
	return {"accepted": true, "gold": gold - HIRE_GOLD, "has_spy": true}


static func mission_roll(rng_value: float) -> bool:
	## rng_value in [0,1). Success if above fail chance.
	return rng_value >= FAIL_CHANCE


static func recon(success: bool) -> Dictionary:
	if not success:
		return {"accepted": false, "caught": true, "reveal_radius": 0.0, "reveal_seconds": 0.0}
	return {"accepted": true, "caught": false, "reveal_radius": REVEAL_RADIUS, "reveal_seconds": REVEAL_SECONDS}


static func provoke(success: bool, city_loyalty: float) -> Dictionary:
	if not success:
		return {"accepted": false, "caught": true, "loyalty": city_loyalty}
	return {"accepted": true, "caught": false, "loyalty": maxf(0.0, city_loyalty - PROVOKE_LOYALTY)}


static func bribe_governor(success: bool, fidelity: float) -> Dictionary:
	if not success:
		return {"accepted": false, "caught": true, "fidelity": fidelity}
	return {"accepted": true, "caught": false, "fidelity": maxf(0.0, fidelity - BRIBE_FIDELITY)}


static func steal_tech(success: bool, enemy_has_tech: bool) -> Dictionary:
	if not success:
		return {"accepted": false, "caught": true, "tech_gained": false}
	if not enemy_has_tech:
		return {"accepted": true, "caught": false, "tech_gained": false}
	return {"accepted": true, "caught": false, "tech_gained": true}


static func on_enemy_spy_executed(fear: float) -> float:
	return clampf(fear + 5.0, -100.0, 100.0)
