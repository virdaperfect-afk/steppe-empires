extends SceneTree

const TradeRules = preload("res://scripts/trade_systems.gd")
var failed := false

func _initialize() -> void:
    _test_trade_requirements_and_quotes()
    _test_caravan_settlement()
    if failed:
        quit(1)
        return
    print("TRADE SYSTEMS TESTS PASSED")
    quit(0)

func _expect(condition: bool, message: String) -> void:
    if not condition:
        failed = true
        push_error("TRADE SYSTEM TEST FAILED: " + message)

func _test_trade_requirements_and_quotes() -> void:
    var friendly := {"relation":50,"at_war":false,"destroyed":false}
    _expect(TradeRules.can_trade(friendly,true), "Trade must open when a market exists and relations are friendly.")
    _expect(not TradeRules.can_trade(friendly,false), "Trade must require a completed market.")
    _expect(not TradeRules.can_trade({"relation":-10,"at_war":true},true), "Hostile tribes must block trade routes.")
    var food: Dictionary = TradeRules.quote("food",100,50)
    var wood: Dictionary = TradeRules.quote("wood",100,50)
    _expect(bool(food["accepted"]) and int(food["gold"]) == 132, "100 food must sell for 132 gold at 50 relation.")
    _expect(bool(wood["accepted"]) and int(wood["gold"]) == 198, "100 wood must sell for 198 gold at 50 relation.")
    _expect(not bool(TradeRules.quote("gold",100,50)["accepted"]), "Gold cannot be traded for itself.")

func _test_caravan_settlement() -> void:
    var resources := {"food":0,"wood":0,"gold":20}
    var result: Dictionary = TradeRules.settle_caravan(resources,"wood",100,198)
    _expect(bool(result["accepted"]) and int(result["resources"]["gold"]) == 218, "A surviving returning caravan must deposit its quoted gold.")
    _expect(int(resources["gold"]) == 20, "Caravan settlement must not mutate the source treasury.")
