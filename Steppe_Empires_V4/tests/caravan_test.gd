extends SceneTree

var failed := false

func _initialize() -> void:
    _run_tests()

func _run_tests() -> void:
    var packed: PackedScene = load("res://scenes/Battle.tscn")
    var battle: Node = packed.instantiate()
    root.add_child(battle)
    await create_timer(0.6).timeout
    var tribe_picker: OptionButton = battle.get("tribe_option")
    var resource_picker: OptionButton = battle.get("trade_resource_option")
    tribe_picker.select(1)
    resource_picker.select(0)
    var units: Array = battle.get("units")
    var before_without_market := units.size()
    battle.call("_on_send_trade_caravan")
    units = battle.get("units")
    _expect(units.size() == before_without_market, "A caravan must not depart before a market is completed.")
    battle.call("_add_building","market",Vector2(700.0,3000.0),false,true)
    var resources_before: Dictionary = (battle.get("resources") as Dictionary).duplicate(true)
    battle.call("_on_send_trade_caravan")
    units = battle.get("units")
    var caravan_index := -1
    for index in range(units.size()):
        if str(units[index].get("kind", "")) == "caravan" and bool(units[index].get("caravan_active", false)):
            caravan_index = index
    _expect(caravan_index >= 0, "A friendly trade route must spawn a live caravan.")
    if caravan_index < 0:
        battle.queue_free()
        quit(1)
        return
    _expect(int(battle.get("resources")["food"]) == int(resources_before["food"]) - 100, "Dispatching a caravan must reserve 100 food.")
    var destination := Vector2(units[caravan_index].get("caravan_destination", Vector2.ZERO))
    var origin := Vector2(units[caravan_index].get("caravan_origin", Vector2.ZERO))
    units[caravan_index]["pos"] = destination
    battle.set("units",units)
    battle.call("_update_caravans")
    units = battle.get("units")
    _expect(str(units[caravan_index].get("caravan_stage", "")) == "return", "A caravan must turn back after selling cargo at its destination.")
    units[caravan_index]["pos"] = origin
    battle.set("units",units)
    var gold_before_return := int(battle.get("resources")["gold"])
    battle.call("_update_caravans")
    _expect(int(battle.get("resources")["gold"]) == gold_before_return + 123, "A returning 100-food caravan at relation 15 must deposit 123 gold.")
    _expect(not bool(battle.get("units")[caravan_index].get("caravan_active", true)), "A completed caravan route must become inactive.")

    var gold_before_loss := int(battle.get("resources")["gold"])
    battle.call("_on_send_trade_caravan")
    units = battle.get("units")
    var lost_index := units.size() - 1
    units[lost_index]["hp"] = 0.0
    battle.set("units",units)
    battle.call("_update_caravans")
    _expect(int(battle.get("resources")["gold"]) == gold_before_loss, "A destroyed caravan must not pay out its cargo.")
    tribe_picker.select(2)
    var units_before_hostile := (battle.get("units") as Array).size()
    battle.call("_on_send_trade_caravan")
    _expect((battle.get("units") as Array).size() == units_before_hostile, "A hostile Kipchak route must not dispatch a caravan.")
    battle.queue_free()
    if failed:
        quit(1)
        return
    print("CARAVAN TRADE TESTS PASSED")
    quit(0)

func _expect(condition: bool, message: String) -> void:
    if not condition:
        failed = true
        push_error("CARAVAN TEST FAILED: " + message)
