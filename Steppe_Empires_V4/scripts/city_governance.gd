extends RefCounted
class_name CityGovernance

const LOYALTY_MIN := 0.0
const LOYALTY_MAX := 100.0
const REBELLION_CHECK_INTERVAL := 30.0

const GOVERNORS := {
    "relative": {"bonus": 0.015, "loyalty": 70.0},
    "local_noble": {"bonus": 0.030, "loyalty": 55.0},
    "warrior": {"bonus": 0.010, "loyalty": 70.0},
    "strict": {"bonus": 0.005, "loyalty": 70.0},
    "just": {"bonus": 0.028, "loyalty": 70.0}
}


static func loyalty_delta(city: Dictionary, authority: float = 0.0, elapsed: float = 1.0) -> float:
    var delta := 0.01
    var garrison_strength := float(city.get("garrison_strength", 0.0))
    var recommended_strength := maxf(1.0, float(city.get("recommended_garrison", 150.0)))
    if garrison_strength >= recommended_strength:
        delta += 0.02
    elif garrison_strength < recommended_strength * 0.4:
        delta -= 0.01

    var governor_type := str(city.get("governor_type", ""))
    if GOVERNORS.has(governor_type):
        delta += float(GOVERNORS[governor_type]["bonus"])
    if governor_type == "local_noble":
        delta -= float(city.get("culture_penalty", 0.012)) * 0.5
    else:
        delta -= float(city.get("culture_penalty", 0.0))

    delta += 0.008 if float(city.get("food", 1.0)) > 0.0 else -0.05
    delta -= 0.015 if bool(city.get("high_tax", false)) else 0.0
    delta -= 0.01 if float(city.get("wall_integrity", 1.0)) < 0.7 else 0.0
    delta -= float(city.get("cruelty_penalty", 0.0))
    delta += authority / 5000.0
    delta += 0.008 if bool(city.get("mosque_intact", false)) else 0.0
    return delta * maxf(0.0, elapsed)


static func advance_loyalty(city: Dictionary, authority: float = 0.0, elapsed: float = 1.0) -> Dictionary:
    var result := city.duplicate(true)
    # Keep fractional progress internally. Rounding every tick discards small per-second
    # rates (for example +0.01), preventing loyalty from ever changing.
    result["loyalty"] = clampf(float(result.get("loyalty", 50.0)) + loyalty_delta(result, authority, elapsed), LOYALTY_MIN, LOYALTY_MAX)
    return result


static func production_multiplier(loyalty: float) -> float:
    if loyalty >= 85.0: return 1.2
    if loyalty >= 70.0: return 1.1
    if loyalty >= 55.0: return 1.0
    if loyalty >= 40.0: return 0.85
    if loyalty >= 25.0: return 0.7
    if loyalty >= 10.0: return 0.5
    return 0.0


static func production_yield(base_rate_per_second: float, loyalty: float, elapsed: float, remainder: float = 0.0) -> Dictionary:
    var accumulated := maxf(0.0, base_rate_per_second) * production_multiplier(loyalty) * maxf(0.0, elapsed) + maxf(0.0, remainder)
    var whole_amount := floori(accumulated)
    return {"amount": whole_amount, "remainder": accumulated - float(whole_amount)}


static func apply_production(city: Dictionary, treasury: Dictionary, resource_type: String, amount: int) -> Dictionary:
    var next_city := city.duplicate(true)
    var next_treasury := treasury.duplicate(true)
    var safe_amount := maxi(0, amount)
    if resource_type == "food":
        next_city["food"] = maxf(0.0, float(next_city.get("food", 0.0)) + float(safe_amount))
    elif resource_type == "wood" or resource_type == "gold":
        next_treasury[resource_type] = mini(9999, int(next_treasury.get(resource_type, 0)) + safe_amount)
    return {"city": next_city, "treasury": next_treasury}


static func rebellion_chance(loyalty: float) -> float:
    if loyalty >= 70.0: return 0.0
    if loyalty >= 50.0: return 0.02
    if loyalty >= 30.0: return 0.15
    if loyalty >= 15.0: return 0.40
    return 0.80


static func should_rebel(loyalty: float, random_roll: float, respect: float = 0.0, governor_type: String = "") -> bool:
    var chance := rebellion_chance(loyalty)
    if respect > 40.0:
        chance *= 0.8
    if governor_type == "just":
        chance *= 0.7
    return random_roll >= 0.0 and random_roll < chance


static func surrender_eligible(city: Dictionary) -> bool:
    var initial_defenders := maxf(1.0, float(city.get("initial_defenders", 1.0)))
    var current_defenders := float(city.get("defenders", 0.0))
    var initial_citadel_hp := maxf(1.0, float(city.get("initial_citadel_hp", 1.0)))
    var current_citadel_hp := float(city.get("citadel_hp", initial_citadel_hp))
    var attacker_strength := float(city.get("attacker_strength", 0.0))
    var garrison_strength := maxf(1.0, float(city.get("garrison_strength", 1.0)))
    var wall_segments_total := int(city.get("wall_segments_total", 0))
    var required_breaches := maxi(3, ceili(float(wall_segments_total) * 0.75)) if wall_segments_total > 0 else 3
    return (
        float(city.get("morale", 100.0)) < 30.0
        or current_citadel_hp / initial_citadel_hp < 0.4
        or int(city.get("breached_segments", 0)) >= required_breaches
        or float(city.get("food", 1.0)) <= 0.0
        or current_defenders / initial_defenders < 0.25
        or attacker_strength >= 4.0 * garrison_strength
    )


static func surrender_terms(city: Dictionary, honourable: bool, plunder: bool = false) -> Dictionary:
    var result := {"captured": true, "neutral_escape_fraction": 0.0, "loyalty": 20, "authority_delta": 0, "gold_delta": 0, "plunder_allowed": true}
    if honourable:
        result["neutral_escape_fraction"] = 0.5
        result["loyalty"] = 65
        result["plunder_allowed"] = false
        result["respect_delta"] = 10
    elif bool(city.get("food_and_morale_below_threshold", false)):
        result["authority_delta"] = -15
    else:
        result["loyalty"] = 35
        if plunder:
            result["loyalty"] = 10
            result["gold_delta"] = 300
            result["authority_delta"] = -25
            result["fear_delta"] = 10
    return result


static func unconditional_surrender_terms(city: Dictionary) -> Dictionary:
    return {
        "captured": true,
        "loyalty": 20,
        "authority_delta": -15 if bool(city.get("food_and_morale_below_threshold", false)) else 0,
        "plunder_allowed": false
    }


static func assign_governor(city: Dictionary, governor_type: String) -> Dictionary:
    if not GOVERNORS.has(governor_type):
        return city.duplicate(true)
    var result := city.duplicate(true)
    var old_type := str(result.get("governor_type", ""))
    result["loyalty"] = maxi(0, int(result.get("loyalty", 50)) - (20 if old_type == "local_noble" and governor_type == "relative" else 10))
    result["governor_type"] = governor_type
    result["governor_fidelity"] = float(GOVERNORS[governor_type]["loyalty"])
    return result
