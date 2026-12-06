extends RefCounted
class_name SteppeHorses
## Horse resource for cavalry recruitment (full design).

const PASTURE_INTERVAL := 20.0
const PASTURE_YIELD := 1


static func is_cavalry_kind(kind: String) -> bool:
	return kind in ["jigit", "batyr", "horse_archer", "medium_cav", "heavy_cav", "tribal_rider", "camel_rider"]


static func can_recruit_cavalry(kind: String, horses: int) -> bool:
	if not is_cavalry_kind(kind):
		return true
	return horses >= 1


static func spend_on_recruit(kind: String, horses: int) -> Dictionary:
	if not is_cavalry_kind(kind):
		return {"accepted": true, "horses": horses}
	if horses < 1:
		return {"accepted": false, "horses": horses}
	return {"accepted": true, "horses": horses - 1}


static func pasture_tick(timer: float, delta: float, has_pasture: bool) -> Dictionary:
	if not has_pasture:
		return {"timer": 0.0, "produced": 0}
	var t := timer + delta
	var produced := 0
	while t >= PASTURE_INTERVAL:
		t -= PASTURE_INTERVAL
		produced += PASTURE_YIELD
	return {"timer": t, "produced": produced}
