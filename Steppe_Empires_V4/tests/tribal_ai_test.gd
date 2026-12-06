extends SceneTree

var failed := false

func _initialize() -> void:
    _run_tests()

func _run_tests() -> void:
    var packed: PackedScene = load("res://scenes/Battle.tscn")
    if packed == null:
        _fail("Battle scene could not be loaded.")
        quit(1)
        return
    var battle: Node = packed.instantiate()
    root.add_child(battle)
    await process_frame
    await process_frame
    var tribes: Array = battle.get("tribes")
    if tribes.size() != 6:
        _fail("The battle must initialize all six independent tribes.")
        battle.queue_free()
        quit(1)
        return
    var units: Array = battle.get("units")
    var raiders := 0
    var raider_target_is_set := false
    for unit in units:
        if str(unit.get("tribe_id", "")) == "kipchak" and bool(unit.get("tribe_raider", false)) and float(unit.get("hp", 0.0)) > 0.0:
            raiders += 1
            raider_target_is_set = raider_target_is_set or str(unit.get("order", "")) == "attack_move"
    if raiders < 4 or raiders > 6 or not raider_target_is_set:
        _fail("Hostile Kipchaks must launch a four-to-six rider attack-move raid toward player workers.")
        battle.queue_free()
        quit(1)
        return
    var tribe_picker: OptionButton = battle.get("tribe_option")
    tribe_picker.select(2)
    battle.call("_on_tribe_gift")
    await process_frame
    await process_frame
    units = battle.get("units")
    var neutralized := 0
    for unit in units:
        if str(unit.get("tribe_id", "")) == "kipchak" and bool(unit.get("tribe_raider", false)) and float(unit.get("hp", 0.0)) > 0.0 and bool(unit.get("neutral", false)):
            neutralized += 1
    if neutralized != raiders:
        _fail("A gift that restores relations above the hostility threshold must make raiders withdraw neutrally.")
        battle.queue_free()
        quit(1)
        return
    battle.queue_free()
    print("TRIBAL AI TESTS PASSED")
    quit(0)

func _fail(message: String) -> void:
    failed = true
    push_error("TRIBAL AI TEST FAILED: " + message)
