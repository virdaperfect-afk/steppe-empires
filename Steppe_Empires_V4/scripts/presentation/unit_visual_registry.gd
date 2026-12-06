extends RefCounted
class_name SteppeUnitVisualRegistry
## Loads data/unit_visuals.json — shared contract between Grok systems and ChatGPT art.

static var _cache: Dictionary = {}


static func load_registry(path: String = "res://data/unit_visuals.json") -> Dictionary:
	if not _cache.is_empty():
		return _cache
	if not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed is Dictionary:
		_cache = parsed
	return _cache


static func unit_entry(kind: String) -> Dictionary:
	var reg := load_registry()
	var units: Dictionary = reg.get("units", {})
	if units.has(kind):
		return units[kind]
	return {}


static func silhouette_color(kind: String) -> Color:
	var entry := unit_entry(kind)
	var hex := str(entry.get("silhouette_color", "#888888"))
	return Color.html(hex)


static func preferred_scene_3d(kind: String) -> String:
	return str(unit_entry(kind).get("scene_3d", ""))


static func animation_set_name(kind: String) -> String:
	return str(unit_entry(kind).get("animation_set", "human_basic"))


static func has_3d_asset(kind: String) -> bool:
	var path := preferred_scene_3d(kind)
	return path != "" and ResourceLoader.exists(path)
