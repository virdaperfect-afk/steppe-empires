extends Node
## Phase 3 campaign simulation foundation: seven factions, seasons, diplomacy,
## trade, dynastic succession, religion, espionage and coalitions.

signal season_changed(season_name: String, year: int)
signal diplomacy_changed(faction_id: String, relation: int)
signal trade_completed(from_id: String, to_id: String, resource: String, amount: int)
signal ruler_changed(faction_id: String, ruler: String, heir: String)

const SEASONS := ["Весна", "Лето", "Осень", "Зима"]
const SEASON_LENGTH_DAYS := 30
const FACTION_DATA := [
    {"id":"steppe_union","name":"Степной союз","culture":"Кочевники","faith":"Тенгрианство","gold":500,"food":700,"population":1200},
    {"id":"bukhara","name":"Бухарский эмират","culture":"Городская","faith":"Ислам","gold":900,"food":600,"population":1800},
    {"id":"khwarezm","name":"Хорезм","culture":"Оазисная","faith":"Ислам","gold":750,"food":800,"population":1500},
    {"id":"rus_principalities","name":"Русские княжества","culture":"Лесная","faith":"Православие","gold":650,"food":700,"population":1400},
    {"id":"persia","name":"Персия","culture":"Персидская","faith":"Ислам","gold":1000,"food":650,"population":2100},
    {"id":"nomad_horde","name":"Кочевая орда","culture":"Кочевники","faith":"Тенгрианство","gold":420,"food":900,"population":1100},
    {"id":"eastern_khanate","name":"Восточный ханат","culture":"Степная","faith":"Буддизм","gold":580,"food":720,"population":1300}
]

var year: int = 1
var season_index: int = 0
var day: int = 1
var factions: Dictionary = {}
var coalitions: Dictionary = {}
var trade_routes: Array[Dictionary] = []
var spies: Dictionary = {}
var dynasty: Dictionary = {}
var faith_influence: Dictionary = {}

func _ready() -> void:
    for source in FACTION_DATA:
        var faction: Dictionary = source.duplicate(true)
        faction["relations"] = {}
        faction["at_war"] = []
        faction["ruler"] = "Правитель " + str(faction["name"])
        faction["heir"] = "Наследник " + str(faction["name"])
        faction["legitimacy"] = 75
        faction["religious_influence"] = 50
        faction["spy_network"] = {}
        factions[str(faction["id"])] = faction
        dynasty[str(faction["id"])] = {"ruler":faction["ruler"],"heir":faction["heir"],"legitimacy":75}
        faith_influence[str(faction["id"])] = {"faith":faction["faith"],"influence":50}
    for id in factions:
        for other_id in factions:
            if id != other_id:
                factions[id]["relations"][other_id] = 0

func advance_day() -> void:
    day += 1
    if day > SEASON_LENGTH_DAYS:
        day = 1
        season_index += 1
        if season_index >= SEASONS.size():
            season_index = 0
            year += 1
        _apply_season_economy()
        season_changed.emit(SEASONS[season_index], year)

func current_season() -> String:
    return SEASONS[season_index]

func _apply_season_economy() -> void:
    var food_factor := 1.0
    match current_season():
        "Весна": food_factor = 1.15
        "Лето": food_factor = 1.35
        "Осень": food_factor = 1.55
        "Зима": food_factor = 0.55
    for id in factions:
        var f: Dictionary = factions[id]
        # Seasonal production must cover a real food upkeep; winter can now cause shortages.
        f["food"] = maxi(0, int(f["food"]) + int(float(f["population"]) * 0.08 * food_factor) - int(float(f["population"]) * 0.06))
        f["gold"] = maxi(0, int(f["gold"]) + int(float(f["population"]) * 0.015))

func set_relation(faction_id: String, other_id: String, value: int) -> bool:
    if faction_id == other_id or not factions.has(faction_id) or not factions.has(other_id):
        return false
    var relation: int = clampi(value, -100, 100)
    factions[faction_id]["relations"][other_id] = relation
    factions[other_id]["relations"][faction_id] = relation
    diplomacy_changed.emit(faction_id, relation)
    return true

func trade(from_id: String, to_id: String, resource: String, amount: int) -> bool:
    if amount <= 0 or not factions.has(from_id) or not factions.has(to_id) or from_id == to_id:
        return false
    if resource not in ["gold", "food"]:
        return false
    var sender: Dictionary = factions[from_id]
    var receiver: Dictionary = factions[to_id]
    if int(sender[resource]) < amount:
        return false
    sender[resource] = int(sender[resource]) - amount
    receiver[resource] = int(receiver[resource]) + amount
    trade_routes.append({"from":from_id,"to":to_id,"resource":resource,"amount":amount,"year":year,"season":current_season()})
    trade_completed.emit(from_id, to_id, resource, amount)
    return true

func establish_spy_network(owner_id: String, target_id: String, strength: int = 10) -> bool:
    if owner_id == target_id or not factions.has(owner_id) or not factions.has(target_id):
        return false
    factions[owner_id]["spy_network"][target_id] = clampi(strength, 0, 100)
    spies[owner_id + ":" + target_id] = clampi(strength, 0, 100)
    return true

func create_coalition(name: String, members: Array[String]) -> bool:
    if name.strip_edges().is_empty() or members.size() < 2 or coalitions.has(name):
        return false
    var unique_members: Array[String] = []
    for id in members:
        if not factions.has(id) or unique_members.has(id):
            return false
        unique_members.append(id)
    coalitions[name] = {"members":unique_members,"created_year":year}
    return true

func add_to_coalition(name: String, faction_id: String) -> bool:
    if not coalitions.has(name) or not factions.has(faction_id):
        return false
    var members: Array = coalitions[name]["members"]
    if not members.has(faction_id):
        members.append(faction_id)
    return true

func succession(faction_id: String) -> bool:
    if not factions.has(faction_id):
        return false
    var f: Dictionary = factions[faction_id]
    var old_ruler: String = str(f["ruler"])
    f["ruler"] = str(f["heir"])
    f["heir"] = "Новый наследник " + str(f["name"])
    f["legitimacy"] = maxi(0, int(f["legitimacy"]) - 5)
    dynasty[faction_id] = {"ruler":f["ruler"],"heir":f["heir"],"legitimacy":f["legitimacy"]}
    ruler_changed.emit(faction_id, str(f["ruler"]), str(f["heir"]))
    return old_ruler != str(f["ruler"])

func change_religious_influence(faction_id: String, delta: int) -> bool:
    if not factions.has(faction_id):
        return false
    var f: Dictionary = factions[faction_id]
    f["religious_influence"] = clampi(int(f["religious_influence"]) + delta, 0, 100)
    faith_influence[faction_id]["influence"] = f["religious_influence"]
    return true

func get_faction_summary(faction_id: String) -> Dictionary:
    if not factions.has(faction_id):
        return {}
    return factions[faction_id].duplicate(true)
