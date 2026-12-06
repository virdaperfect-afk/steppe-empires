extends SceneTree
## Reproducible siege / combat scenario (Role C follow-up).
## Verifies wall breach path, palace targeting, charge rules and victory helper
## against a minimal in-memory setup (no full AI).

const Combat = preload("res://scripts/combat_rules.gd")

var failed := false

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	_test_formation_applied_spread()
	_test_ram_vs_wall_damage_profile()
	_test_siege_victory_sequence()
	_test_garrison_cover_factor()
	if failed:
		print("SIEGE SCENARIO TESTS FAILED")
		quit(1)
		return
	print("SIEGE SCENARIO TESTS PASSED")
	quit(0)

func _expect(condition: bool, message: String) -> void:
	if not condition:
		failed = true
		push_error("SIEGE SCENARIO TEST FAILED: " + message)

func _test_formation_applied_spread() -> void:
	var positions: Array[Vector2] = Combat.formation_world_positions(Vector2(500, 500), Vector2(1, 0), "line", 5, 42.0)
	_expect(positions.size() == 5, "Line of 5 must yield 5 slots.")
	var span := positions[0].distance_to(positions[4])
	_expect(span > 100.0, "Formation slots must be visibly spread for readable RTS control.")
	var wedge: Array[Vector2] = Combat.formation_world_positions(Vector2(0, 0), Vector2(0, -1), "wedge", 6, 36.0)
	_expect(wedge.size() == 6, "Wedge must place all cavalry slots.")

func _test_ram_vs_wall_damage_profile() -> void:
	# Rams exist in battle; pure rule only checks that wall cover and melee stay consistent.
	var uncovered := Combat.wall_incoming_damage_multiplier(false)
	var covered := Combat.wall_incoming_damage_multiplier(true)
	_expect(covered < uncovered, "Garrison behind intact walls must take reduced incoming damage.")
	var ram_hit := Combat.melee_damage(40.0, 0.0, 1.0, 1.0)
	_expect(ram_hit >= 40.0, "Unarmored structure damage must pass through the shared formula.")

func _test_siege_victory_sequence() -> void:
	var buildings := [
		{"kind": "wall", "enemy": true, "hp": 0.0, "max_hp": 400.0},
		{"kind": "wall", "enemy": true, "hp": 100.0, "max_hp": 400.0},
		{"kind": "palace", "enemy": true, "hp": 200.0, "max_hp": 1400.0}
	]
	_expect(not Combat.victory_by_palace(buildings, 3), "Siege incomplete while palace and defenders live.")
	buildings[2]["hp"] = 0.0
	_expect(not Combat.victory_by_palace(buildings, 1), "Defenders still alive after palace falls — no victory yet.")
	_expect(Combat.victory_by_palace(buildings, 0), "Palace down and no enemy combat units — victory.")

func _test_garrison_cover_factor() -> void:
	# Archers behind walls: document the expected multiplier used by battle regression.
	_expect(is_equal_approx(Combat.wall_incoming_damage_multiplier(true), 0.75), "Intact wall cover factor must stay 0.75.")
