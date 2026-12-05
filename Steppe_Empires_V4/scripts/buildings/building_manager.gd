class_name BuildingManager
extends Node

signal construction_changed(building_id: String, status: String)

const BUILDING_RECIPES := {
    "house": {"cost": {"wood": 40.0, "stone": 20.0}, "duration": 12.0, "label": "Жилой дом"},
    "barracks": {"cost": {"wood": 80.0, "stone": 60.0, "gold": 20.0}, "duration": 24.0, "label": "Казармы"},
    "watchtower": {"cost": {"wood": 55.0, "stone": 35.0}, "duration": 18.0, "label": "Сторожевая башня"}
}

var economy: Node
var buildings: Dictionary = {}


func configure(economy_node: Node) -> bool:
    if not is_instance_valid(economy_node) or not economy_node.get("stockpile") is Dictionary:
        return false
    economy = economy_node
    return true


func start_construction(building_id: String, building_type: String, position: Vector2) -> bool:
    if building_id.is_empty() or buildings.has(building_id) or not BUILDING_RECIPES.has(building_type):
        return false
    if not is_instance_valid(economy):
        return false

    var recipe: Dictionary = BUILDING_RECIPES[building_type]
    var costs: Dictionary = recipe["cost"]
    var stockpile: Dictionary = economy.get("stockpile")
    for resource_type in costs:
        if not stockpile.has(resource_type) or float(stockpile[resource_type]) < float(costs[resource_type]):
            return false

    for resource_type in costs:
        stockpile[resource_type] = float(stockpile[resource_type]) - float(costs[resource_type])
    economy.set("stockpile", stockpile)
    economy.emit_signal("stockpile_changed", stockpile.duplicate(true))
    buildings[building_id] = {
        "type": building_type,
        "position": position,
        "progress": 0.0,
        "duration": float(recipe["duration"]),
        "status": "constructing",
        "label": String(recipe["label"])
    }
    construction_changed.emit(building_id, "constructing")
    return true


func advance_simulation(delta: float) -> void:
    if delta <= 0.0:
        return
    for building_id in buildings.keys():
        var building: Dictionary = buildings[building_id]
        if String(building["status"]) != "constructing":
            continue
        building["progress"] = minf(float(building["duration"]), float(building["progress"]) + delta)
        if float(building["progress"]) >= float(building["duration"]):
            building["status"] = "complete"
            construction_changed.emit(String(building_id), "complete")
        buildings[building_id] = building


func get_construction_summary() -> String:
    var active_count := 0
    var completed_count := 0
    for building in buildings.values():
        if String(building["status"]) == "constructing":
            active_count += 1
        elif String(building["status"]) == "complete":
            completed_count += 1
    return "Стройки: %d  ·  Построено: %d" % [active_count, completed_count]


func get_building_progress(building_id: String) -> float:
    if not buildings.has(building_id):
        return 0.0
    var building: Dictionary = buildings[building_id]
    return clampf(float(building["progress"]) / maxf(0.001, float(building["duration"])), 0.0, 1.0)
