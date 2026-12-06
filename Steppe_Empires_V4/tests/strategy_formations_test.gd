extends SceneTree
const S = preload("res://scripts/strategy_tactics.gd")
const C = preload("res://scripts/combat_rules.gd")
var failed := false
func _initialize() -> void:
	_run()
func _run() -> void:
	_expect(S.recommended_formation(0.7, 0.1, 0.1, "raid") == "wedge", "raid wedge")
	_expect(S.recommended_formation(0.1, 0.5, 0.2, "defensive") == "square", "def square")
	_expect(S.recommended_formation(0.1, 0.1, 0.5, "aggressive") == "skirmish", "arch skirmish")
	_expect(S.choose_ai_stance(10, 4, false, false) == "aggressive", "outnumber")
	_expect(S.choose_ai_stance(3, 10, false, false) == "hold", "outnumbered")
	_expect(S.choose_ai_stance(5, 5, true, false) == "defensive", "palace")
	_expect(S.choose_ai_stance(6, 5, false, true) == "raid", "raid low res")
	_expect(C.formation_slot_offset("column", 0, 5).x == 0.0, "column")
	_expect(C.formation_slot_offset("crescent", 0, 5).x < 0.0, "crescent left wing")
	_expect(C.formation_slot_offset("skirmish", 1, 6).x != 0.0 or C.formation_slot_offset("skirmish", 0, 6).x != 0.0, "skirmish")
	_expect("loose" in S.FORMATIONS, "list")
	if failed:
		print("STRATEGY_FORMATIONS TESTS FAILED"); quit(1)
	else:
		print("STRATEGY_FORMATIONS TESTS PASSED"); quit(0)
func _expect(c: bool, m: String) -> void:
	if not c:
		failed = true
		push_error("SF FAIL: " + m)
