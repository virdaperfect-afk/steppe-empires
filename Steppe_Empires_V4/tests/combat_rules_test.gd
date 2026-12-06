extends SceneTree
## Regression tests for formations, cavalry charge and flank (Role C).

const Combat = preload("res://scripts/combat_rules.gd")

var failed := false

func _initialize() -> void:
	_run_tests()

func _run_tests() -> void:
	_test_formation_slots()
	_test_formation_world_facing()
	_test_charge_meter()
	_test_flank_and_batyr()
	_test_melee_damage()
	_test_victory_condition()
	_test_wall_cover()
	if failed:
		print("COMBAT RULES TESTS FAILED")
		quit(1)
		return
	print("COMBAT RULES TESTS PASSED")
	quit(0)

func _expect(condition: bool, message: String) -> void:
	if not condition:
		failed = true
		push_error("COMBAT RULES TEST FAILED: " + message)

func _test_formation_slots() -> void:
	var line0: Vector2 = Combat.formation_slot_offset("line", 0, 5, 40.0)
	var line2: Vector2 = Combat.formation_slot_offset("line", 2, 5, 40.0)
	var line4: Vector2 = Combat.formation_slot_offset("line", 4, 5, 40.0)
	_expect(is_equal_approx(line2.x, 0.0), "Line centre slot must sit on the axis.")
	_expect(line0.x < line2.x and line4.x > line2.x, "Line slots must spread left-to-right.")
	var wedge_tip: Vector2 = Combat.formation_slot_offset("wedge", 0, 6, 36.0)
	_expect(is_equal_approx(wedge_tip.x, 0.0), "Wedge tip must be centred.")
	var square0: Vector2 = Combat.formation_slot_offset("square", 0, 9, 36.0)
	var square8: Vector2 = Combat.formation_slot_offset("square", 8, 9, 36.0)
	_expect(square0.distance_to(square8) > 30.0, "Square must place units on a grid, not a single point.")

func _test_formation_world_facing() -> void:
	var center := Vector2(1000, 1000)
	var facing := Vector2(0, 1)  # south
	var positions: Array[Vector2] = Combat.formation_world_positions(center, facing, "line", 3, 40.0)
	_expect(positions.size() == 3, "World formation must return one point per unit.")
	_expect(is_equal_approx(positions[1].y, center.y), "Line facing south keeps Y of centre.")
	_expect(positions[0].x != positions[1].x and positions[2].x != positions[1].x, "Line spreads along X when facing south.")
	_expect(abs(positions[0].x - positions[2].x) > 30.0, "Outer line slots must be separated.")

func _test_charge_meter() -> void:
	_expect(Combat.is_cavalry("jigit") and Combat.is_cavalry("batyr"), "Jigit and batyr must be cavalry.")
	_expect(not Combat.is_cavalry("spear"), "Spearman is not cavalry.")
	var meter := Combat.accumulate_charge(0.0, 100.0, true)
	_expect(meter >= 90.0, "Cavalry moving 100 px must build charge past threshold.")
	var mult := Combat.charge_damage_multiplier(meter, true)
	_expect(is_equal_approx(mult, Combat.CHARGE_DAMAGE_MULTIPLIER), "Charged cavalry must gain damage multiplier.")
	var after_hit := Combat.consume_charge_on_hit(meter, true)
	_expect(is_equal_approx(after_hit, 0.0), "A successful charge must consume all built momentum.")
	_expect(is_equal_approx(Combat.charge_damage_multiplier(0.0, true), 1.0), "Empty meter gives no bonus.")
	_expect(is_equal_approx(Combat.accumulate_charge(50.0, 10.0, false), 0.0), "Infantry never accumulates charge.")

func _test_flank_and_batyr() -> void:
	var attacker := Vector2(0, 0)
	var target := Vector2(50, 0)
	var ally_opposite := [Vector2(-20, 5)]   # opposite hemisphere from attacker
	var ally_same_side := [Vector2(80, 5)]  # same side as attacker relative to target
	_expect(Combat.has_flanking_ally(attacker, target, ally_opposite), "Ally on the opposite side of the target is a flank.")
	_expect(not Combat.has_flanking_ally(attacker, target, ally_same_side), "Ally on the same side is not a flank.")
	_expect(is_equal_approx(Combat.batyr_flank_multiplier("batyr", true), Combat.BATYR_FLANK_MULTIPLIER), "Batyr on flank gets +30% damage.")
	_expect(is_equal_approx(Combat.batyr_flank_multiplier("batyr", false), 1.0), "Batyr without flank is normal.")
	_expect(is_equal_approx(Combat.batyr_flank_multiplier("jigit", true), 1.0), "Only batyr receives the flank multiplier.")

func _test_melee_damage() -> void:
	var dmg := Combat.melee_damage(20.0, 3.0, 1.0, 1.0)
	_expect(is_equal_approx(dmg, 17.0), "Base melee subtracts armor.")
	var charged := Combat.melee_damage(20.0, 3.0, 1.35, 1.0)
	_expect(charged > dmg, "Charge must increase damage.")
	var min_dmg := Combat.melee_damage(2.0, 10.0, 1.0, 1.0)
	_expect(is_equal_approx(min_dmg, 1.0), "Damage must never fall below 1.")

func _test_victory_condition() -> void:
	var buildings_alive := [{"kind": "palace", "enemy": true, "hp": 100.0}]
	_expect(not Combat.victory_by_palace(buildings_alive, 5), "Living palace prevents victory.")
	var buildings_dead := [{"kind": "palace", "enemy": true, "hp": 0.0}, {"kind": "wall", "enemy": true, "hp": 50.0}]
	_expect(not Combat.victory_by_palace(buildings_dead, 2), "Enemy combat units still alive prevents victory.")
	_expect(Combat.victory_by_palace(buildings_dead, 0), "Destroyed palace and no enemy combat units is victory.")

func _test_wall_cover() -> void:
	_expect(is_equal_approx(Combat.wall_incoming_damage_multiplier(true), 0.75), "Units behind intact walls take 75% damage.")
	_expect(is_equal_approx(Combat.wall_incoming_damage_multiplier(false), 1.0), "No wall cover means full damage.")
