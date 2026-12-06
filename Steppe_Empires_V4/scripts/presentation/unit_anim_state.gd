extends RefCounted
class_name SteppeUnitAnimState
## Pure animation state resolver for 2D silhouettes and future AnimationTree.
## ChatGPT / art pipeline can map these states to clips without touching combat logic.

const IDLE := "idle"
const WALK := "walk"
const RUN := "run"
const ATTACK := "attack"
const HIT := "hit"
const DEATH := "death"
const WORK := "work"


static func resolve(unit: Dictionary, delta: float = 0.0) -> String:
	if float(unit.get("hp", 0.0)) <= 0.0:
		return DEATH
	if float(unit.get("hit_flash", 0.0)) > 0.0:
		return HIT
	if float(unit.get("attack_anim_timer", 0.0)) > 0.0:
		return ATTACK
	var order := str(unit.get("order", "idle"))
	if order == "gather" or order == "build" or order == "repair":
		return WORK
	if order in ["move", "attack_move", "retreat", "attack_building"]:
		var speed := float(unit.get("speed", 80.0))
		return RUN if speed >= 120.0 else WALK
	if bool(unit.get("morale_fleeing", false)):
		return RUN
	return IDLE


static func tick_timers(unit: Dictionary, delta: float) -> Dictionary:
	var u := unit.duplicate(true)
	u["hit_flash"] = maxf(0.0, float(u.get("hit_flash", 0.0)) - delta)
	u["attack_anim_timer"] = maxf(0.0, float(u.get("attack_anim_timer", 0.0)) - delta)
	u["anim_state"] = resolve(u, delta)
	return u


static func on_deal_attack(unit: Dictionary, duration: float = 0.35) -> Dictionary:
	var u := unit.duplicate(true)
	u["attack_anim_timer"] = duration
	u["anim_state"] = ATTACK
	return u


static func on_take_hit(unit: Dictionary, duration: float = 0.2) -> Dictionary:
	var u := unit.duplicate(true)
	u["hit_flash"] = duration
	u["anim_state"] = HIT
	return u
