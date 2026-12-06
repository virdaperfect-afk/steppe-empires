extends RefCounted
class_name SteppeDiplomacyRules

static func initialize_nations(definitions: Array) -> Array[Dictionary]:
    var result: Array[Dictionary] = []
    for definition in definitions:
        var nation: Dictionary = definition.duplicate(true)
        nation["status"] = "war" if str(nation.get("id", "")) == "bukhara" else "peace"
        nation["secret_alliance"] = false
        nation["puppet"] = false
        nation["hostage_held"] = false
        nation["tribute_elapsed"] = 0.0
        result.append(nation)
    return result

static func change_relation(nation: Dictionary, delta: int) -> Dictionary:
    var updated := nation.duplicate(true)
    updated["relation"] = clampi(int(updated.get("relation", 0)) + delta, -100, 100)
    return updated

static func declare_war(nation: Dictionary, respect: float, hostage_active: bool) -> Dictionary:
    var updated := nation.duplicate(true)
    updated["status"] = "war"
    updated["secret_alliance"] = false
    updated["relation"] = clampi(int(updated.get("relation", 0)) - 30, -100, 100)
    return {"nation": updated, "respect": clampf(respect - (20.0 if hostage_active else 0.0), -100.0, 100.0)}

static func make_peace(nation: Dictionary) -> Dictionary:
    var updated := nation.duplicate(true)
    if str(updated.get("status", "peace")) == "war":
        updated["status"] = "peace"
        updated["relation"] = clampi(int(updated.get("relation", 0)) + 10, -100, 100)
    return updated

static func form_alliance(nation: Dictionary) -> Dictionary:
    var updated := nation.duplicate(true)
    if int(updated.get("relation", -100)) >= 40 and str(updated.get("status", "peace")) == "peace":
        updated["status"] = "alliance"
    return updated

static func demand_tribute(nation: Dictionary) -> Dictionary:
    var updated := nation.duplicate(true)
    if int(updated.get("relation", -100)) >= 60 and str(updated.get("status", "peace")) in ["peace", "alliance"]:
        updated["status"] = "tributary"
        updated["tribute_elapsed"] = 0.0
    return updated

static func make_secret_alliance(nation: Dictionary) -> Dictionary:
    var updated := nation.duplicate(true)
    if int(updated.get("relation", -100)) >= 40 and str(updated.get("status", "peace")) == "peace":
        updated["secret_alliance"] = true
    return updated

static func reveal_secret_alliance(nations: Array[Dictionary], target_id: String) -> Array[Dictionary]:
    var updated: Array[Dictionary] = []
    for source in nations:
        var nation: Dictionary = source.duplicate(true)
        if str(nation.get("id", "")) == target_id and bool(nation.get("secret_alliance", false)):
            nation["secret_alliance"] = false
            for other in nations:
                if str(other.get("id", "")) != target_id and str(other.get("status", "")) == "alliance":
                    nation["relation"] = clampi(int(nation.get("relation", 0)) - 30, -100, 100)
        updated.append(nation)
    return updated

static func create_puppet(nation: Dictionary, captured: bool) -> Dictionary:
    var updated := nation.duplicate(true)
    if captured:
        updated["puppet"] = true
        updated["status"] = "puppet"
        updated["unique_units_allowed"] = false
        updated["tribute_rate"] = 0.25
    return updated

static func puppet_rebels(nation: Dictionary, authority: float) -> bool:
    return bool(nation.get("puppet", false)) and authority < -20.0

static func sell_city(city: Dictionary, price: int) -> Dictionary:
    var updated := city.duplicate(true)
    var accepted := price >= 400 and price <= 800 and not bool(updated.get("sold", false))
    if accepted:
        updated["sold"] = true
        updated["owner"] = "buyer"
    return {"city": updated, "gold": price if accepted else 0, "accepted": accepted}

static func hostage_action(active_hostage_id: String, selected_nation_id: String) -> Dictionary:
    if active_hostage_id == selected_nation_id:
        return {"hostage_id": "", "accepted": true}
    if active_hostage_id != "":
        return {"hostage_id": active_hostage_id, "accepted": false}
    return {"hostage_id": selected_nation_id, "accepted": true}
