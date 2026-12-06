extends RefCounted
class_name SteppeStrategy
## Strategic stances and formation recommendations (player + AI).

const STANCES := ["aggressive", "defensive", "raid", "hold"]
const FORMATIONS := ["line", "wedge", "square", "column", "skirmish", "crescent", "loose"]


static func formation_label(formation: String) -> String:
	match formation:
		"line": return "линия"
		"wedge": return "клин"
		"square": return "каре"
		"column": return "колонна"
		"skirmish": return "рассыпной"
		"crescent": return "полумесяц"
		"loose": return "свободный"
		_: return formation


static func stance_label(stance: String) -> String:
	match stance:
		"aggressive": return "наступление"
		"defensive": return "оборона"
		"raid": return "налёт"
		"hold": return "удержание"
		_: return stance


static func recommended_formation(cavalry_ratio: float, spear_ratio: float, archer_ratio: float, stance: String) -> String:
	if stance == "defensive" or stance == "hold":
		if spear_ratio >= 0.35:
			return "square"
		return "line"
	if stance == "raid" or cavalry_ratio >= 0.55:
		return "wedge"
	if archer_ratio >= 0.4:
		return "skirmish"
	if cavalry_ratio >= 0.3 and spear_ratio >= 0.25:
		return "crescent"
	if stance == "aggressive":
		return "column"
	return "line"


static func choose_ai_stance(enemy_army: int, player_army: int, palace_threatened: bool, low_resources: bool) -> String:
	if palace_threatened:
		return "defensive"
	if low_resources and enemy_army >= 4:
		return "raid"
	if enemy_army >= player_army + 3:
		return "aggressive"
	if enemy_army + 2 < player_army:
		return "hold"
	return "aggressive"


static func scan_radius_for_stance(stance: String) -> float:
	match stance:
		"defensive", "hold":
			return 140.0
		"raid":
			return 260.0
		"aggressive":
			return 220.0
		_:
			return 180.0


static func engage_distance_for_stance(stance: String) -> float:
	## How far from base AI will pursue.
	match stance:
		"hold":
			return 280.0
		"defensive":
			return 420.0
		"raid":
			return 900.0
		_:
			return 700.0


static func composition_ratios(units: Array, enemy_side: bool) -> Dictionary:
	var total := 0
	var cav := 0
	var spear := 0
	var archer := 0
	for u in units:
		if bool(u.get("enemy", false)) != enemy_side:
			continue
		if float(u.get("hp", 0.0)) <= 0.0:
			continue
		if bool(u.get("tribe_raider", false)):
			continue
		var kind := str(u.get("kind", ""))
		if kind == "peasant":
			continue
		total += 1
		if kind in ["jigit", "batyr", "tribal_rider", "horse_archer"]:
			cav += 1
		elif kind == "spear":
			spear += 1
		elif kind == "archer":
			archer += 1
	if total <= 0:
		return {"total": 0, "cavalry_ratio": 0.0, "spear_ratio": 0.0, "archer_ratio": 0.0}
	return {
		"total": total,
		"cavalry_ratio": float(cav) / float(total),
		"spear_ratio": float(spear) / float(total),
		"archer_ratio": float(archer) / float(total)
	}
