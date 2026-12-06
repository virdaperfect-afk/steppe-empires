extends SceneTree
const M = preload("res://scripts/world_map.gd")
var failed := false
func _initialize() -> void:
	_run()
func _run() -> void:
	_expect(M.DEFAULT_SIZE.x >= 6000.0, "size")
	_expect(M.regions().size() >= 8, "regions")
	_expect(M.resource_layout().size() >= 10, "resources")
	var home: Dictionary = M.region_at(Vector2(600, 3000))
	_expect(str(home.get("id", "")) == "home_steppe" or str(home.get("id", "")) == "tribal_west", "home region")
	var gs: Vector2i = M.grid_size(M.DEFAULT_SIZE)
	_expect(gs.x == 96 and gs.y == 96, "grid 96")
	_expect(M.terrain_speed_at(Vector2(3200, 5300)) < 1.0, "desert slow")
	_expect(M.landmark_labels().size() >= 5, "labels")
	_expect(M.settlements().size() >= 11, "settlements")
	_expect(M.roads().size() >= 5, "roads")
	_expect(M.scenery().size() >= 20, "scenery")
	_expect(M.on_road(Vector2(1450, 2180)), "silk road")
	_expect(str(M.nearest_settlement(Vector2(3600, 5450)).get("id", "")) == "khiva", "khiva")
	_expect(M.terrain_speed_at(Vector2(1450, 2180)) > 1.0, "road speed")
	if failed:
		print("WORLD_MAP TESTS FAILED"); quit(1)
	else:
		print("WORLD_MAP TESTS PASSED"); quit(0)
func _expect(c: bool, m: String) -> void:
	if not c:
		failed = true
		push_error("WM FAIL: " + m)
