extends RefCounted
class_name SteppeFame
## Fame and epithets (Phase 3 design doc).

const EPITHETS := {
	"bloody": {"need_fear": 50.0, "label": "Кровавый"},
	"just": {"need_respect": 50.0, "label": "Справедливый"},
	"scourge": {"need_cav_wins": 20, "label": "Бич степей"},
	"patron": {"need_quarters": 3, "label": "Покровитель"}
}


static func feature_enabled(features: Dictionary) -> bool:
	return bool(features.get("fame", false))


static func add_field_victory(fame: float) -> float:
	return fame + 5.0


static func add_city_capture(fame: float) -> float:
	return fame + 10.0


static func add_hunt(fame: float) -> float:
	return fame + 8.0


static func pick_epithet(fear: float, respect: float, cav_wins: int, craft_quarters: int, current: String = "") -> String:
	# Last achieved wins; check in design order of priority for "last reached".
	var chosen := current
	if fear >= 50.0:
		chosen = "bloody"
	if respect >= 50.0:
		chosen = "just"
	if cav_wins >= 20:
		chosen = "scourge"
	if craft_quarters >= 3:
		chosen = "patron"
	return chosen


static func epithet_label(key: String) -> String:
	return str(EPITHETS.get(key, {}).get("label", ""))


static func damage_opening_bonus(epithet: String, combat_seconds: float) -> float:
	# Bloody: +10% damage in first 5 seconds of a fight.
	if epithet == "bloody" and combat_seconds <= 5.0:
		return 1.10
	return 1.0


static func loyalty_growth_multiplier(epithet: String) -> float:
	return 1.15 if epithet == "just" else 1.0


static func cavalry_speed_bonus(epithet: String) -> float:
	return 1.08 if epithet == "scourge" else 1.0


static func market_gold_bonus(epithet: String) -> float:
	return 1.15 if epithet == "patron" else 1.0


static func fear_cap(epithet: String) -> float:
	# Just: fear does not grow above 20.
	return 20.0 if epithet == "just" else 100.0


static func respect_cap(epithet: String) -> float:
	# Bloody: respect does not grow above 20.
	return 20.0 if epithet == "bloody" else 100.0
