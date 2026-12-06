extends SceneTree

const Diplomacy = preload("res://scripts/diplomacy.gd")
var failed := false

func _initialize() -> void:
    _test_nation_definitions()
    _test_war_and_hostage()
    _test_peace_alliance_and_tribute()
    _test_secret_alliance_and_puppet()
    _test_city_sale_and_hostage_slot()
    if failed:
        quit(1)
        return
    print("DIPLOMACY TESTS PASSED")
    quit(0)

func _expect(condition: bool, message: String) -> void:
    if not condition:
        failed = true
        push_error("DIPLOMACY TEST FAILED: " + message)

func _test_nation_definitions() -> void:
    var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/nations.json"))
    _expect(parsed is Dictionary and parsed.has("nations"), "Nation data must be valid JSON with a nations collection.")
    if not parsed is Dictionary or not parsed.has("nations"):
        return
    var definitions: Array = parsed["nations"]
    _expect(definitions.size() == 7, "The world must define seven playable nations.")
    var initialized: Array[Dictionary] = Diplomacy.initialize_nations(definitions)
    _expect(initialized.size() == 7 and str(initialized[1].get("status", "")) == "war", "All seven nations must initialize and Bukhara must start at war in the siege scenario.")
    for nation in definitions:
        _expect(bool(nation.get("playable", false)) and (nation.get("unique_units", []) as Array).size() == 2, "Every playable nation must declare two unique units.")

func _test_war_and_hostage() -> void:
    var result: Dictionary = Diplomacy.declare_war({"id":"khiva","relation":20,"status":"peace"},0.0,true)
    _expect(str(result["nation"]["status"]) == "war" and int(result["nation"]["relation"]) == -10, "Declaring war must reduce relation by 30 and change status.")
    _expect(float(result["respect"]) == -20.0, "Declaring war while holding a hostage must cost 20 respect.")

func _test_peace_alliance_and_tribute() -> void:
    var peace: Dictionary = Diplomacy.make_peace({"relation":-30,"status":"war"})
    _expect(str(peace["status"]) == "peace" and int(peace["relation"]) == -20, "Making peace must add 10 relation.")
    var alliance: Dictionary = Diplomacy.form_alliance({"relation":40,"status":"peace"})
    _expect(str(alliance["status"]) == "alliance", "Alliance requires 40 relation.")
    var tribute: Dictionary = Diplomacy.demand_tribute({"relation":60,"status":"alliance"})
    _expect(str(tribute["status"]) == "tributary", "Tribute requires 60 relation.")

func _test_secret_alliance_and_puppet() -> void:
    var secret: Dictionary = Diplomacy.make_secret_alliance({"relation":40,"status":"peace"})
    _expect(bool(secret["secret_alliance"]), "Secret alliance requires 40 relation.")
    var nations: Array[Dictionary] = [
        {"id":"ally","status":"alliance","relation":10},
        {"id":"secret","status":"peace","relation":50,"secret_alliance":true}
    ]
    var revealed: Array[Dictionary] = Diplomacy.reveal_secret_alliance(nations,"secret")
    _expect(int(revealed[1]["relation"]) == 20 and not bool(revealed[1]["secret_alliance"]), "Revealing a secret pact must reduce relation by 30 with the exposed ally.")
    var puppet: Dictionary = Diplomacy.create_puppet({"id":"khiva"},true)
    _expect(bool(puppet["puppet"]) and not bool(puppet["unique_units_allowed"]) and is_equal_approx(float(puppet["tribute_rate"]),0.25), "A puppet must pay 25% tribute and cannot train unique units.")
    _expect(Diplomacy.puppet_rebels(puppet,-21.0), "Puppets must rebel below -20 authority.")

func _test_city_sale_and_hostage_slot() -> void:
    var sale: Dictionary = Diplomacy.sell_city({"owner":"player"},600)
    _expect(bool(sale["accepted"]) and int(sale["gold"]) == 600 and str(sale["city"]["owner"]) == "buyer", "Selling a city for 400-800 gold must transfer ownership.")
    _expect(not bool(Diplomacy.sell_city({"owner":"player"},900)["accepted"]), "City sale must reject prices above 800 gold.")
    var first: Dictionary = Diplomacy.hostage_action("","khiva")
    var second: Dictionary = Diplomacy.hostage_action(str(first["hostage_id"]),"kokand")
    var released: Dictionary = Diplomacy.hostage_action(str(first["hostage_id"]),"khiva")
    _expect(bool(first["accepted"]) and not bool(second["accepted"]) and str(released["hostage_id"]) == "", "Only one hostage slot may be active and the holder may be released.")
