extends RefCounted
class_name SteppeFog
## Fog of war (Phase 3 design). Units visible within vision radius.

const DEFAULT_VISION := 220.0
const SCOUT_VISION := 300.0
const RECON_REVEAL := 400.0


static func feature_enabled(features: Dictionary) -> bool:
	return bool(features.get("fog_of_war", false))


static func vision_radius(kind: String) -> float:
	if kind in ["jigit", "batyr", "horse_archer", "tribal_rider", "scout"]:
		return SCOUT_VISION
	return DEFAULT_VISION


static func is_visible(observer_pos: Vector2, target_pos: Vector2, observer_kind: String, bonus_radius: float = 0.0) -> bool:
	var r := vision_radius(observer_kind) + bonus_radius
	return observer_pos.distance_to(target_pos) <= r


static func any_observer_sees(observers: Array, target_pos: Vector2, bonus_radius: float = 0.0) -> bool:
	for obs in observers:
		if float(obs.get("hp", 0.0)) <= 0.0:
			continue
		if is_visible(Vector2(obs.get("pos", Vector2.ZERO)), target_pos, str(obs.get("kind", "")), bonus_radius):
			return true
	return false


static func remembered_building_visible(_building_pos: Vector2, ever_seen: bool) -> bool:
	## Buildings stay remembered as grey once seen.
	return ever_seen
