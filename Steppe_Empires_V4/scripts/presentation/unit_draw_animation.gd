extends RefCounted
class_name SteppeUnitDrawAnimation
## Procedural 2D silhouette animation driven by anim_state.
## Ready for ChatGPT to replace with sprites/GLB later using the same states.

static func facing_from_unit(unit: Dictionary) -> float:
	var order := str(unit.get("order", "idle"))
	var pos: Vector2 = unit.get("pos", Vector2.ZERO)
	var target: Vector2 = unit.get("target", pos)
	if order in ["move", "attack_move", "retreat", "attack_building"] and pos.distance_to(target) > 4.0:
		return (target - pos).angle()
	var combat_idx := int(unit.get("combat_target_index", -1))
	return float(unit.get("facing", 0.0))


static func bob(time_s: float, speed: float, amp: float) -> float:
	return sin(time_s * speed) * amp


static func stride(time_s: float, rate: float) -> float:
	return sin(time_s * rate)


static func pose(unit: Dictionary, time_s: float) -> Dictionary:
	## Returns drawing helpers: body_offset, weapon_angle, leg_phase, squash, alpha, facing
	var state := str(unit.get("anim_state", "idle"))
	var facing := facing_from_unit(unit)
	var body := Vector2.ZERO
	var weapon_angle := 0.0
	var leg := 0.0
	var squash := 1.0
	var alpha := 1.0
	match state:
		"idle":
			body = Vector2(0.0, bob(time_s, 2.2, 1.2))
			leg = 0.0
		"walk":
			leg = stride(time_s, 10.0)
			body = Vector2(leg * 2.0, bob(time_s, 10.0, 1.5))
		"run":
			leg = stride(time_s, 16.0)
			body = Vector2(leg * 3.0, bob(time_s, 16.0, 2.2))
		"attack":
			var t := float(unit.get("attack_anim_timer", 0.0))
			# 0.35 → wind-up then strike
			var phase := 1.0 - clampf(t / 0.35, 0.0, 1.0)
			weapon_angle = lerpf(-0.9, 1.1, phase)
			body = Vector2(cos(facing) * phase * 6.0, sin(facing) * phase * 4.0)
			squash = lerpf(1.0, 1.12, phase)
		"hit":
			var ht := float(unit.get("hit_flash", 0.0))
			body = Vector2(-cos(facing) * 4.0, -2.0)
			alpha = 0.55 + 0.45 * sin(ht * 40.0)
			squash = 0.9
		"death":
			body = Vector2(0.0, 6.0)
			alpha = 0.35
			squash = 0.75
			weapon_angle = 1.4
		"work":
			leg = stride(time_s, 8.0)
			body = Vector2(0.0, bob(time_s, 8.0, 2.5))
			weapon_angle = sin(time_s * 8.0) * 0.5
		_:
			body = Vector2.ZERO
	return {
		"body_offset": body,
		"weapon_angle": weapon_angle,
		"leg_phase": leg,
		"squash": squash,
		"alpha": alpha,
		"facing": facing
	}


static func rotate_point(point: Vector2, angle: float) -> Vector2:
	var c := cos(angle)
	var s := sin(angle)
	return Vector2(point.x * c - point.y * s, point.x * s + point.y * c)
