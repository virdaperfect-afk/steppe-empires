extends SceneTree
## QA headless smoke test for Steppe Empires (Role D baseline).
## Verifies that the main battle scene loads, core Phase 3 systems
## are present, a short simulation runs without crash, and basic
## season / tribe / caravan hooks remain reachable.
## Run with:
##   godot --headless --path . --script tests/qa_headless_smoke_test.gd

var failed := false
var report: Array[String] = []

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var version := Engine.get_version_info()
	_log("Godot version: %s.%s.%s (%s)" % [version.major, version.minor, version.patch, version.status])

	var packed: PackedScene = load("res://scenes/Battle.tscn")
	if packed == null:
		_fail("Battle.tscn could not be loaded.")
		_finish()
		return

	var battle: Node = packed.instantiate()
	root.add_child(battle)
	await process_frame
	await process_frame

	# --- Core presence checks ---
	var units: Array = battle.get("units")
	if units == null or units.is_empty():
		_fail("Battle started with no units.")
	else:
		_log("Starting units: %d" % units.size())

	var tribes: Array = battle.get("tribes")
	if tribes == null or tribes.size() < 6:
		_fail("Expected at least 6 tribes from data/tribes.json, got %s" % str(tribes.size() if tribes else "null"))
	else:
		_log("Tribes loaded: %d" % tribes.size())

	var season = battle.get("season_state")
	if season == null or not season.has("name"):
		_fail("season_state missing or incomplete.")
	else:
		_log("Initial season: %s (year %s)" % [str(season.get("name")), str(season.get("year"))])

	var features = battle.get("world_features")
	if features == null:
		_fail("world_features missing.")
	else:
		_log("Feature flags present: tribes=%s seasons=%s caravans=%s" % [
			str(features.get("tribes", false)),
			str(features.get("seasons", false)),
			str(features.get("caravans", false))
		])

	# --- Short simulation (no heavy combat) ---
	var t0 := Time.get_ticks_msec()
	for i in range(30):
		await process_frame
	var elapsed := Time.get_ticks_msec() - t0
	_log("30-frame idle simulation: %d ms" % elapsed)

	# Season tick should still be consistent
	var season_after = battle.get("season_state")
	if season_after == null:
		_fail("season_state disappeared after simulation.")
	else:
		_log("Season after short run: %s" % str(season_after.get("name")))

	# Tribe option and trade UI hooks must exist (caravan path)
	var tribe_option = battle.get("tribe_option")
	var trade_resource_option = battle.get("trade_resource_option")
	if tribe_option == null:
		_fail("tribe_option (UI) missing — tribe gift / diplomacy UI broken.")
	else:
		_log("tribe_option present, items: %d" % tribe_option.item_count)

	if trade_resource_option == null:
		_log("WARNING: trade_resource_option not found (caravan UI may be gated).")
	else:
		_log("trade_resource_option present.")

	# Basic unit integrity
	var dead_or_invalid := 0
	for u in units:
		if typeof(u) != TYPE_DICTIONARY:
			dead_or_invalid += 1
			continue
		if not u.has("hp") or not u.has("pos") or not u.has("kind"):
			dead_or_invalid += 1
	if dead_or_invalid > 0:
		_fail("%d units have invalid structure after load." % dead_or_invalid)
	else:
		_log("Unit dictionary structure OK.")

	# Population / resources sanity
	var population = battle.get("population")
	var resources = battle.get("resources")
	_log("Player population: %s" % str(population))
	if resources is Dictionary:
		_log("Resources: food=%s wood=%s gold=%s" % [
			str(resources.get("food", "?")),
			str(resources.get("wood", "?")),
			str(resources.get("gold", "?"))
		])
	else:
		_fail("resources is not a Dictionary.")

	battle.queue_free()
	await process_frame
	_finish()

func _log(msg: String) -> void:
	report.append(msg)
	print("QA_SMOKE: " + msg)

func _fail(msg: String) -> void:
	failed = true
	var full := "FAIL: " + msg
	report.append(full)
	push_error("QA_SMOKE " + full)

func _finish() -> void:
	print("---------- QA HEADLESS SMOKE REPORT ----------")
	for line in report:
		print(line)
	if failed:
		print("QA_HEADLESS_SMOKE: FAILED")
		quit(1)
	else:
		print("QA_HEADLESS_SMOKE: PASSED")
		quit(0)
