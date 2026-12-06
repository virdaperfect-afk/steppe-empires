extends RefCounted
class_name SteppeTradeRules

static func can_trade(tribe: Dictionary, market_built: bool) -> bool:
    return market_built and int(tribe.get("relation", -100)) >= 0 and not bool(tribe.get("at_war", false)) and not bool(tribe.get("destroyed", false))

static func quote(resource_type: String, amount: int, relation: int) -> Dictionary:
    if amount <= 0 or resource_type not in ["food", "wood"]:
        return {"accepted": false, "resource": resource_type, "amount": 0, "gold": 0}
    var base_price := 1.2 if resource_type == "food" else 1.8
    var relation_bonus := 1.0 + clampf(float(relation), 0.0, 100.0) / 500.0
    var payout := floori(float(amount) * base_price * relation_bonus)
    return {"accepted": true, "resource": resource_type, "amount": amount, "gold": payout}

static func settle_caravan(resources: Dictionary, cargo_type: String, cargo_amount: int, payout: int) -> Dictionary:
    var updated := resources.duplicate(true)
    if cargo_amount <= 0 or payout <= 0 or cargo_type not in ["food", "wood"]:
        return {"resources": updated, "accepted": false}
    updated["gold"] = int(updated.get("gold", 0)) + payout
    return {"resources": updated, "accepted": true}
