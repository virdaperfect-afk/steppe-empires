extends SceneTree
const Coalitions = preload("res://scripts/coalitions.gd")
var failed := false
func _initialize() -> void:
	_run()
func _run() -> void:
	_expect(not Coalitions.should_consider(3, 80.0, 0), "few cities")
	_expect(Coalitions.should_consider(5, 70.0, 0), "fear path")
	_expect(Coalitions.should_consider(5, 10.0, 2), "tribes path")
	_expect(not Coalitions.nation_joins(10.0, 0.0), "friendly never joins")
	_expect(Coalitions.nation_joins(-5.0, 0.1), "hostile joins on roll")
	var c := Coalitions.form_coalition(["a", "b"])
	_expect(bool(c["active"]) and float(c["attack_in"]) == 60.0, "form")
	c = Coalitions.tick(c, 60.0)
	_expect(Coalitions.is_attack_due(c), "attack due")
	var bribe := Coalitions.bribe_leave("a", 300, 25.0, ["a", "b"])
	_expect(bool(bribe["accepted"]) and bribe["members"] == ["b"], "bribe leave")
	_expect(Coalitions.marriage_leave("b", ["a", "b"]) == ["a"], "marriage leave")
	if failed:
		print("COALITIONS TESTS FAILED"); quit(1)
	else:
		print("COALITIONS TESTS PASSED"); quit(0)
func _expect(c: bool, m: String) -> void:
	if not c:
		failed = true
		push_error("COALITIONS TEST FAILED: " + m)
