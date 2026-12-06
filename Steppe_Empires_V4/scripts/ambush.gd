extends RefCounted
class_name SteppeAmbush
## Ambush rules (Phase 3). Stationary hidden unit gets first-strike bonus.

const HIDDEN_SECONDS := 5.0
const DAMAGE_MULT := 1.5
const KYRGYZ_MOUNTAIN_MULT := 1.7
const MORALE_PENALTY := 15.0


static func feature_enabled(features: Dictionary) -> bool:
	return bool(features.get("ambush", false))


static func is_ambush_terrain(tag: String) -> bool:
	return tag in ["forest", "gorge", "dune", "mountain"]


static func update_hidden_timer(current: float, moving: bool, on_ambush_terrain: bool, delta: float) -> float:
	if moving or not on_ambush_terrain:
		return 0.0
	return minf(HIDDEN_SECONDS, current + delta)


static func is_ready(hidden_timer: float) -> bool:
	return hidden_timer >= HIDDEN_SECONDS


static func strike_multiplier(kind: String, on_mountain: bool, ready: bool) -> float:
	if not ready:
		return 1.0
	if kind in ["jigit", "batyr"] and on_mountain:
		return KYRGYZ_MOUNTAIN_MULT
	return DAMAGE_MULT


static func consume_ambush(ready: bool) -> float:
	return 0.0 if ready else 0.0  # always reset after strike attempt


static func target_morale_penalty(ready: bool) -> float:
	return MORALE_PENALTY if ready else 0.0
