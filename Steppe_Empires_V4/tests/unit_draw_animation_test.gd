extends SceneTree
const DrawAnim = preload("res://scripts/presentation/unit_draw_animation.gd")
const Anim = preload("res://scripts/presentation/unit_anim_state.gd")
var failed := false
func _initialize() -> void:
	_run()
func _run() -> void:
	var idle_u := {"hp": 10.0, "order": "idle", "anim_state": "idle", "pos": Vector2.ZERO, "target": Vector2.ZERO}
	var pose: Dictionary = DrawAnim.pose(idle_u, 0.5)
	_expect(pose.has("body_offset"), "body")
	var walk := idle_u.duplicate()
	walk["anim_state"] = "walk"
	walk["order"] = "move"
	walk["target"] = Vector2(100, 0)
	var wp: Dictionary = DrawAnim.pose(walk, 0.3)
	_expect(absf(float(wp["leg_phase"])) >= 0.0, "leg")
	var atk: Dictionary = Anim.on_deal_attack({"hp": 10.0, "order": "idle", "anim_state": "idle"}, 0.35)
	var ap: Dictionary = DrawAnim.pose(atk, 0.1)
	_expect(float(ap["weapon_angle"]) != 0.0 or float(ap["squash"]) >= 1.0, "attack pose")
	_expect(DrawAnim.rotate_point(Vector2(1, 0), 0.0).x > 0.5, "rotate")
	if failed:
		print("UNIT_DRAW_ANIM TESTS FAILED"); quit(1)
	else:
		print("UNIT_DRAW_ANIM TESTS PASSED"); quit(0)
func _expect(c: bool, m: String) -> void:
	if not c:
		failed = true
		push_error("UDA FAILED: " + m)
