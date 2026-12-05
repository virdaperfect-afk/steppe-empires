class_name RecruitmentManager
extends Node

signal training_changed(queue_size: int)
signal unit_ready(unit_type: String, unit_id: String)

const UNIT_RECIPES := {
    "spear": {"cost": {"food": 20.0, "gold": 5.0}, "duration": 8.0, "label": "Копейщик"},
    "archer": {"cost": {"food": 25.0, "wood": 10.0, "gold": 8.0}, "duration": 12.0, "label": "Лучник"},
    "cavalry": {"cost": {"food": 35.0, "wood": 15.0, "gold": 15.0}, "duration": 18.0, "label": "Конница"}
}

var economy: Node
var building_manager: Node
var training_queue: Array[Dictionary] = []
var next_unit_id := 1


func configure(economy_node: Node, buildings_node: Node) -> bool:
    if not is_instance_valid(economy_node) or not is_instance_valid(buildings_node):
        return false
    if not economy_node.get("stockpile") is Dictionary:
        return false
    economy = economy_node
    building_manager = buildings_node
    return true


func has_operational_barracks() -> bool:
    if not is_instance_valid(building_manager):
        return false
    var buildings: Dictionary = building_manager.get("buildings")
    for building in buildings.values():
        if String(building.get("type", "")) == "barracks" and String(building.get("status", "")) == "complete":
            return true
    return false


func enqueue_recruit(unit_type: String) -> bool:
    if not UNIT_RECIPES.has(unit_type) or not has_operational_barracks():
        return false
    var recipe: Dictionary = UNIT_RECIPES[unit_type]
    var costs: Dictionary = recipe["cost"]
    var stockpile: Dictionary = economy.get("stockpile")
    for resource_type in costs:
        if not stockpile.has(resource_type) or float(stockpile[resource_type]) < float(costs[resource_type]):
            return false
    for resource_type in costs:
        stockpile[resource_type] = float(stockpile[resource_type]) - float(costs[resource_type])
    economy.set("stockpile", stockpile)
    economy.emit_signal("stockpile_changed", stockpile.duplicate(true))
    training_queue.append({
        "unit_type": unit_type,
        "progress": 0.0,
        "duration": float(recipe["duration"]),
        "unit_id": "recruit_%d" % next_unit_id
    })
    next_unit_id += 1
    training_changed.emit(training_queue.size())
    return true


func advance_simulation(delta: float) -> void:
    if delta <= 0.0 or training_queue.is_empty():
        return
    var trainee: Dictionary = training_queue[0]
    trainee["progress"] = minf(float(trainee["duration"]), float(trainee["progress"]) + delta)
    if float(trainee["progress"]) >= float(trainee["duration"]):
        training_queue.pop_front()
        unit_ready.emit(String(trainee["unit_type"]), String(trainee["unit_id"]))
        training_changed.emit(training_queue.size())
    else:
        training_queue[0] = trainee


func get_training_summary() -> String:
    if training_queue.is_empty():
        return "Очередь найма: пуста"
    var trainee: Dictionary = training_queue[0]
    var recipe: Dictionary = UNIT_RECIPES[String(trainee["unit_type"])]
    var progress := clampf(float(trainee["progress"]) / maxf(0.001, float(trainee["duration"])), 0.0, 1.0)
    return "Обучение: %s · %d%% · В очереди: %d" % [String(recipe["label"]), roundi(progress * 100.0), training_queue.size()]


func get_queue_size() -> int:
    return training_queue.size()
