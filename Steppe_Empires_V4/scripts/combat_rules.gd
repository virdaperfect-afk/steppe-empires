extends RefCounted
class_name SteppeCombatRules
## Pure combat rules for formations, cavalry charge and flank (Role C).
## Keeps battle.gd thinner and makes the behaviour regression-testable.

const FORMATIONS := ["line", "wedge", "square", "column", "skirmish", "crescent", "loose"]
const CHARGE_METER_MAX := 180.0
const CHARGE_BONUS_THRESHOLD := 90.0
const CHARGE_DAMAGE_MULTIPLIER := 1.35
const BATYR_FLANK_MULTIPLIER := 1.30
const MELEE_RANGE := 36.0


static func is_cavalry(kind: String) -> bool:
	return kind == "jigit" or kind == "batyr"


static func formation_slot_offset(formation: String, index: int, total: int, spacing: float = 36.0) -> Vector2:
	## Returns local offset relative to the formation centre / facing (forward = +Y).
	if total <= 0:
		return Vector2.ZERO
	var i := clampi(index, 0, total - 1)
	match formation:
		"wedge":
			# Cavalry wedge: tip at front, ranks widen backward.
			var rank := 0
			var pos_in_rank := i
			var remaining := i
			while remaining > rank:
				remaining -= (rank + 1)
				rank += 1
				pos_in_rank = remaining
			var width := rank + 1
			var lateral := (float(pos_in_rank) - float(width - 1) * 0.5) * spacing
			var forward := -float(rank) * spacing
			# Preserve the existing battle convention: forward is -X, lateral is Y.
			return Vector2(forward, lateral)
		"square":
			# Spearmen square / box: roughly sqrt grid.
			var side := maxi(1, ceili(sqrt(float(total))))
			var row := int(i / side)
			var col := i % side
			var x := (float(col) - float(side - 1) * 0.5) * spacing
			var y := (float(row) - float(side - 1) * 0.5) * spacing
			return Vector2(x, y)
		"column":
			# Narrow marching column, trailing behind the lead unit.
			return Vector2(-float(i) * spacing * 0.85, 0.0)
		"skirmish":
			# Wide, loose ranks for ranged troops.
			var skirmish_cols := maxi(3, ceili(sqrt(float(total))))
			var skirmish_row := int(i / skirmish_cols)
			var skirmish_col := i % skirmish_cols
			var skirmish_x := (float(skirmish_col) - float(skirmish_cols - 1) * 0.5) * spacing * 1.35
			var skirmish_y := float(skirmish_row) * spacing * 1.1
			return Vector2(skirmish_x, skirmish_y)
		"crescent":
			# Arc with the wings pushed forward.
			var t := 0.0 if total <= 1 else float(i) / float(total - 1)
			var angle := lerpf(-1.1, 1.1, t)
			var radius := spacing * float(total) * 0.28
			return Vector2(sin(angle) * radius, -cos(angle) * radius * 0.35)
		"loose":
			var loose_cols := maxi(2, ceili(sqrt(float(total))))
			var loose_row := int(i / loose_cols)
			var loose_col := i % loose_cols
			return Vector2((float(loose_col) - float(loose_cols - 1) * 0.5) * spacing * 1.5, (float(loose_row) - 0.5) * spacing * 1.3)
		_:
			# Default line perpendicular to facing.
			var lateral := (float(i) - float(total - 1) * 0.5) * spacing
			return Vector2(0.0, lateral)


static func formation_world_positions(center: Vector2, facing: Vector2, formation: String, count: int, spacing: float = 36.0) -> Array[Vector2]:
	var positions: Array[Vector2] = []
	var forward := facing.normalized() if facing.length() > 0.01 else Vector2.DOWN
	var right := Vector2(-forward.y, forward.x)
	for i in range(count):
		var local: Vector2 = formation_slot_offset(formation, i, count, spacing)
		# The world-space helper orients the line across the facing vector;
		# the battle click-order helper separately preserves its legacy axis.
		if formation == "line":
			local = Vector2((float(i) - float(count - 1) * 0.5) * spacing, 0.0)
		var world := center + right * local.x + forward * local.y
		positions.append(world)
	return positions


static func accumulate_charge(current_meter: float, distance_moved: float, is_cav: bool) -> float:
	if not is_cav:
		return 0.0
	return minf(CHARGE_METER_MAX, maxf(0.0, current_meter) + maxf(0.0, distance_moved))


static func charge_damage_multiplier(charge_meter: float, is_cav: bool) -> float:
	if not is_cav:
		return 1.0
	if charge_meter >= CHARGE_BONUS_THRESHOLD:
		return CHARGE_DAMAGE_MULTIPLIER
	return 1.0


static func consume_charge_on_hit(charge_meter: float, is_cav: bool) -> float:
	if not is_cav:
		return 0.0
	# A successful charged hit consumes the accumulated momentum completely.
	return 0.0


static func has_flanking_ally(attacker_pos: Vector2, target_pos: Vector2, ally_positions: Array, max_distance: float = 90.0) -> bool:
	## True when at least one ally stands on the opposite side of the target from the attacker.
	var attack_dir := target_pos - attacker_pos
	if attack_dir.length() < 1.0:
		return false
	attack_dir = attack_dir.normalized()
	for raw in ally_positions:
		var ally_pos: Vector2 = raw
		var from_target: Vector2 = ally_pos - target_pos
		var dist := from_target.length()
		if dist > max_distance or dist < 1.0:
			continue
		# Ally is on the opposite side if the vector from target to ally
		# points against the attack direction.
		if attack_dir.dot(from_target.normalized()) < -0.15:
			return true
	return false


static func melee_damage(base_attack: float, target_armor: float, charge_mult: float, flank_mult: float) -> float:
	# Preserve the legacy rule: armor is subtracted before the batyr flank bonus.
	var armored_damage := maxf(1.0, base_attack * charge_mult - target_armor)
	return maxf(1.0, armored_damage * flank_mult)


static func batyr_flank_multiplier(kind: String, is_flanking: bool) -> float:
	if kind == "batyr" and is_flanking:
		return BATYR_FLANK_MULTIPLIER
	return 1.0


static func victory_by_palace(buildings: Array, enemy_combat_units_alive: int) -> bool:
	## Player wins when the enemy palace is destroyed and no enemy combat units remain.
	var palace_alive := false
	for b in buildings:
		if str(b.get("kind", "")) == "palace" and bool(b.get("enemy", false)) and float(b.get("hp", 0.0)) > 0.0:
			palace_alive = true
			break
	return (not palace_alive) and enemy_combat_units_alive <= 0


static func wall_incoming_damage_multiplier(behind_intact_wall: bool) -> float:
	return 0.75 if behind_intact_wall else 1.0
