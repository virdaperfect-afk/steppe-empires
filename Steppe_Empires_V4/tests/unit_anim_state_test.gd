extends SceneTree
const Anim = preload("res://scripts/presentation/unit_anim_state.gd")
const Vis = preload("res://scripts/presentation/unit_visual_registry.gd")
var failed := false
func _initialize() -> void:
	_run()
func _run() -> void:
	_expect(Anim.resolve({"hp": 0}) == "death", "death")
	_expect(Anim.resolve({"hp": 10, "order": "idle"}) == "idle", "idle")
	_expect(Anim.resolve({"hp": 10, "order": "move", "speed": 90}) == "walk", "walk")
	_expect(Anim.resolve({"hp": 10, "order": "move", "speed": 150}) == "run", "run")
	_expect(Anim.resolve({"hp": 10, "order": "gather"}) == "work", "work")
	var atk: Dictionary = Anim.on_deal_attack({"hp": 10, "order": "idle"})
	_expect(str(atk.get("anim_state")) == "attack", "attack")
	var hit: Dictionary = Anim.on_take_hit({"hp": 10})
	_expect(str(hit.get("anim_state")) == "hit", "hit")
	var entry: Dictionary = Vis.unit_entry("jigit")
	_expect(not entry.is_empty(), "registry jigit")
	_expect(Vis.animation_set_name("jigit") == "cavalry_basic", "cav set")
	var c: Color = Vis.silhouette_color("batyr")
	_expect(c.r > 0.0, "color parse")
	if failed:
		print("UNIT_ANIM_STATE TESTS FAILED"); quit(1)
	else:
		print("UNIT_ANIM_STATE TESTS PASSED"); quit(0)
func _expect(c: bool, m: String) -> void:
	if not c:
		failed = true
		push_error("UAS TEST FAILED: " + m)
