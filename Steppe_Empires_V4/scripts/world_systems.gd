extends RefCounted
class_name SteppeWorldRules

const SEASON_LENGTH := 240.0
const TRIBUTE_INTERVAL := 180.0

static func initialize_tribes(definitions: Array) -> Array[Dictionary]:
    var result: Array[Dictionary] = []
    for definition in definitions:
        var tribe: Dictionary = definition.duplicate(true)
        tribe["leader_alive"] = true
        tribe["quest_completed"] = false
        tribe["quest_hold_progress"] = 0.0
        tribe["alliance"] = false
        tribe["vassal"] = false
        tribe["joined"] = false
        tribe["at_war"] = false
        tribe["tribute_elapsed"] = 0.0
        result.append(tribe)
    return result

static func gift(tribe: Dictionary, gold: int) -> Dictionary:
    var updated := tribe.duplicate(true)
    if gold < 100:
        return {"tribe": updated, "gold": gold, "accepted": false}
    updated["relation"] = clampi(int(updated.get("relation", 0)) + 15, -100, 100)
    updated["at_war"] = int(updated["relation"]) < -20 and not bool(updated.get("alliance", false))
    return {"tribe": updated, "gold": gold - 100, "accepted": true}

static func can_alliance(tribe: Dictionary) -> bool:
    return int(tribe.get("relation", -100)) >= 40 and not bool(tribe.get("joined", false))

static func form_alliance(tribe: Dictionary) -> Dictionary:
    var updated := tribe.duplicate(true)
    if can_alliance(updated):
        updated["alliance"] = true
        updated["at_war"] = false
    return updated

static func can_vassalize(tribe: Dictionary) -> bool:
    return int(tribe.get("relation", -100)) >= 60 and bool(tribe.get("quest_completed", false)) and not bool(tribe.get("joined", false))

static func make_vassal(tribe: Dictionary) -> Dictionary:
    var updated := tribe.duplicate(true)
    if can_vassalize(updated):
        updated["vassal"] = true
        updated["alliance"] = true
        updated["tribute_elapsed"] = 0.0
    return updated

static func can_annex(tribe: Dictionary, authority: float, peace_seconds: float) -> bool:
    return int(tribe.get("relation", -100)) >= 80 and bool(tribe.get("leader_alive", true)) and bool(tribe.get("quest_completed", false)) and authority >= 30.0 and peace_seconds >= 180.0 and not bool(tribe.get("joined", false))

static func annex(tribe: Dictionary, authority: float, peace_seconds: float) -> Dictionary:
    var updated := tribe.duplicate(true)
    var accepted := can_annex(updated, authority, peace_seconds)
    if accepted:
        updated["joined"] = true
        updated["vassal"] = false
        updated["alliance"] = false
        updated["relation"] = 100
    return {"tribe": updated, "authority": authority + (15.0 if accepted else 0.0), "accepted": accepted}

static func complete_food_quest(tribe: Dictionary, food: int) -> Dictionary:
    var updated := tribe.duplicate(true)
    if str(updated.get("quest", "")) != "deliver_food" or bool(updated.get("quest_completed", false)) or food < 200:
        return {"tribe": updated, "food": food, "completed": false}
    updated["quest_completed"] = true
    updated["relation"] = clampi(int(updated.get("relation", 0)) + 20, -100, 100)
    return {"tribe": updated, "food": food - 200, "completed": true}

static func advance_pasture_quests(tribes: Array[Dictionary], player_positions: Array[Vector2], delta: float) -> Array[Dictionary]:
    var updated: Array[Dictionary] = []
    for source in tribes:
        var tribe: Dictionary = source.duplicate(true)
        if str(tribe.get("quest", "")) == "hold_pasture" and not bool(tribe.get("quest_completed", false)) and not bool(tribe.get("joined", false)):
            var position_data: Array = tribe.get("position", [0.0, 0.0])
            var camp := Vector2(float(position_data[0]), float(position_data[1]))
            var held := false
            for position in player_positions:
                if position.distance_to(camp) <= 170.0:
                    held = true
                    break
            tribe["quest_hold_progress"] = minf(90.0, float(tribe.get("quest_hold_progress", 0.0)) + delta) if held else 0.0
            if float(tribe["quest_hold_progress"]) >= 90.0:
                tribe["quest_completed"] = true
                tribe["relation"] = clampi(int(tribe.get("relation", 0)) + 20, -100, 100)
        updated.append(tribe)
    return updated

static func destroy_tribe(tribes: Array[Dictionary], destroyed_index: int, authority: float) -> Dictionary:
    var updated: Array[Dictionary] = []
    for index in range(tribes.size()):
        var tribe: Dictionary = tribes[index].duplicate(true)
        if index == destroyed_index:
            tribe["leader_alive"] = false
            tribe["joined"] = false
            tribe["vassal"] = false
            tribe["alliance"] = false
            tribe["destroyed"] = true
        else:
            tribe["relation"] = clampi(int(tribe.get("relation", 0)) - 10, -100, 100)
        updated.append(tribe)
    return {"tribes": updated, "authority": authority - 20.0}

static func advance_season(state: Dictionary, delta: float) -> Dictionary:
    var updated := state.duplicate(true)
    updated["elapsed"] = float(updated.get("elapsed", 0.0)) + delta
    var season_index := int(updated.get("index", 0))
    var year := int(updated.get("year", 1))
    var changed := false
    while float(updated["elapsed"]) >= SEASON_LENGTH:
        updated["elapsed"] = float(updated["elapsed"]) - SEASON_LENGTH
        season_index = (season_index + 1) % 4
        if season_index == 0:
            year += 1
        changed = true
    updated["index"] = season_index
    updated["year"] = year
    updated["name"] = ["Зима", "Весна", "Лето", "Осень"][season_index]
    updated["changed"] = changed
    return updated

static func unit_speed_multiplier(season: String, kind: String, nation: String = "kyrgyz") -> float:
    var cavalry := kind in ["jigit", "batyr", "tribal_rider", "horse_archer", "camel_rider"]
    if season == "Зима":
        if cavalry and nation in ["kyrgyz", "kazakh"]:
            return 1.1
        if not cavalry:
            return 0.85
    elif season == "Весна":
        return 0.9
    return 1.0

static func food_gather_multiplier(season: String) -> float:
    return 1.3 if season == "Осень" else 1.0

static func winter_city_food_drain(season: String, base_drain: float) -> float:
    return base_drain * 1.3 if season == "Зима" else base_drain

static func court_feast(court: Dictionary, resources: Dictionary, respect: float) -> Dictionary:
    var updated_court := court.duplicate(true)
    var updated_resources := resources.duplicate(true)
    if int(updated_resources.get("food", 0)) < 200 or int(updated_resources.get("gold", 0)) < 100:
        return {"court": updated_court, "resources": updated_resources, "respect": respect, "accepted": false}
    updated_resources["food"] = int(updated_resources["food"]) - 200
    updated_resources["gold"] = int(updated_resources["gold"]) - 100
    for group in updated_court.keys():
        updated_court[group] = mini(100, int(updated_court[group]) + 8)
    return {"court": updated_court, "resources": updated_resources, "respect": clampf(respect + 3.0, -100.0, 100.0), "accepted": true}

static func religion_tick(religion: Dictionary, respect: float, delta: float) -> Dictionary:
    var updated := religion.duplicate(true)
    var updated_respect := respect
    if float(updated.get("sufism", 0.0)) >= 60.0:
        var current_bonus := float(updated.get("respect_bonus", 0.0))
        var bonus_gain := minf(maxf(0.0, 10.0 - current_bonus), 0.05 * delta)
        updated["respect_bonus"] = current_bonus + bonus_gain
        updated_respect = clampf(updated_respect + bonus_gain, -100.0, 100.0)
    if float(updated.get("islam", 0.0)) >= 60.0:
        updated["settled_loyalty_bonus"] = 0.01
    if float(updated.get("steppe", 0.0)) >= 60.0:
        updated["cavalry_speed_bonus"] = 0.05
        updated["settled_loyalty_penalty"] = 0.005
    return {"religion": updated, "respect": updated_respect}

static func blessing(resources: Dictionary, morale: float) -> Dictionary:
    var updated := resources.duplicate(true)
    if int(updated.get("gold", 0)) < 50:
        return {"resources": updated, "morale": morale, "accepted": false}
    updated["gold"] = int(updated["gold"]) - 50
    return {"resources": updated, "morale": minf(100.0, morale + 10.0), "accepted": true}


static func court_recruitment_multiplier(court: Dictionary) -> float:
    return 0.9 if int(court.get("military", 50)) < 15 else 1.0

static func court_gold_multiplier(court: Dictionary) -> float:
    return 0.9 if int(court.get("merchants", 50)) < 15 else 1.0

static func court_cavalry_multiplier(court: Dictionary) -> float:
    return 0.95 if int(court.get("nomad_nobility", 50)) < 15 else 1.0

static func court_building_cost_multiplier(court: Dictionary) -> float:
    return 1.1 if int(court.get("bureaucrats", 50)) < 15 else 1.0
