class_name WorkerEconomy
extends Node

signal stockpile_changed(stockpile: Dictionary)

const STOCKPILE_POSITION := Vector2.ZERO
const ARRIVAL_DISTANCE := 0.12

var stockpile: Dictionary = {
    "wood": 100.0,
    "food": 100.0,
    "stone": 100.0,
    "gold": 50.0
}
var resource_nodes: Dictionary = {}
var workers: Dictionary = {}


func register_resource_node(node_id: String, resource_type: String, amount: float, position: Vector2) -> bool:
    if node_id.is_empty() or not stockpile.has(resource_type) or amount <= 0.0 or resource_nodes.has(node_id):
        return false
    resource_nodes[node_id] = {
        "resource_type": resource_type,
        "amount": amount,
        "position": position
    }
    return true


func add_worker(worker_id: String, position: Vector2, capacity: float = 10.0, gather_rate: float = 2.0, move_speed: float = 4.0) -> bool:
    if worker_id.is_empty() or workers.has(worker_id) or capacity <= 0.0 or gather_rate <= 0.0 or move_speed <= 0.0:
        return false
    workers[worker_id] = {
        "position": position,
        "capacity": capacity,
        "gather_rate": gather_rate,
        "move_speed": move_speed,
        "node_id": "",
        "state": "idle",
        "cargo_type": "",
        "cargo": 0.0
    }
    return true


func assign_worker(worker_id: String, node_id: String) -> bool:
    if not workers.has(worker_id) or not resource_nodes.has(node_id):
        return false
    var worker: Dictionary = workers[worker_id]
    if float(worker["cargo"]) > 0.0 and String(worker["cargo_type"]) != String(resource_nodes[node_id]["resource_type"]):
        return false
    worker["node_id"] = node_id
    worker["state"] = "to_node"
    workers[worker_id] = worker
    return true


func advance_simulation(delta: float) -> void:
    if delta <= 0.0:
        return
    for worker_id in workers.keys():
        var worker: Dictionary = workers[worker_id]
        var node_id := String(worker["node_id"])
        if not resource_nodes.has(node_id):
            worker["state"] = "return_to_stockpile" if float(worker["cargo"]) > 0.0 else "idle"
        match String(worker["state"]):
            "to_node":
                if not resource_nodes.has(node_id):
                    worker["state"] = "idle"
                else:
                    var node: Dictionary = resource_nodes[node_id]
                    if float(node["amount"]) <= 0.0:
                        worker["state"] = "return_to_stockpile" if float(worker["cargo"]) > 0.0 else "idle"
                    else:
                        var worker_position: Vector2 = worker["position"]
                        var node_position: Vector2 = node["position"]
                        worker_position = worker_position.move_toward(node_position, float(worker["move_speed"]) * delta)
                        worker["position"] = worker_position
                        if worker_position.distance_to(node_position) <= ARRIVAL_DISTANCE:
                            worker["state"] = "gathering"
            "gathering":
                if not resource_nodes.has(node_id):
                    worker["state"] = "return_to_stockpile"
                else:
                    var node: Dictionary = resource_nodes[node_id]
                    var available := maxf(0.0, float(node["amount"]))
                    var free_capacity := maxf(0.0, float(worker["capacity"]) - float(worker["cargo"]))
                    var gathered := minf(float(worker["gather_rate"]) * delta, minf(available, free_capacity))
                    node["amount"] = available - gathered
                    resource_nodes[node_id] = node
                    if gathered > 0.0:
                        worker["cargo_type"] = String(node["resource_type"])
                        worker["cargo"] = float(worker["cargo"]) + gathered
                    if float(worker["cargo"]) >= float(worker["capacity"]) - 0.0001 or float(node["amount"]) <= 0.0001:
                        worker["state"] = "return_to_stockpile" if float(worker["cargo"]) > 0.0 else "idle"
            "return_to_stockpile":
                var return_position: Vector2 = worker["position"]
                return_position = return_position.move_toward(STOCKPILE_POSITION, float(worker["move_speed"]) * delta)
                worker["position"] = return_position
                if return_position.distance_to(STOCKPILE_POSITION) <= ARRIVAL_DISTANCE:
                    var cargo_type := String(worker["cargo_type"])
                    var cargo_amount := float(worker["cargo"])
                    if stockpile.has(cargo_type) and cargo_amount > 0.0:
                        stockpile[cargo_type] = float(stockpile[cargo_type]) + cargo_amount
                        worker["cargo"] = 0.0
                        worker["cargo_type"] = ""
                        stockpile_changed.emit(stockpile.duplicate(true))
                    if resource_nodes.has(node_id) and float(resource_nodes[node_id]["amount"]) > 0.0:
                        worker["state"] = "to_node"
                    else:
                        worker["state"] = "idle"
        workers[worker_id] = worker


func get_stockpile_summary() -> String:
    return "Дерево %d  ·  Еда %d  ·  Камень %d  ·  Золото %d" % [
        int(stockpile["wood"]),
        int(stockpile["food"]),
        int(stockpile["stone"]),
        int(stockpile["gold"])
    ]


func get_worker_state(worker_id: String) -> String:
    if not workers.has(worker_id):
        return "missing"
    return String(workers[worker_id]["state"])
