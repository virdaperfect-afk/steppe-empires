extends SceneTree

const Prisoners = preload("res://scripts/prisoners.gd")

var failed := false

func _initialize() -> void:
	_run()

func _run() -> void:
	_test_feature_flag()
	_test_capture_ratio()
	_test_execute_release()
	_test_enslave_recruit()
	if failed:
		print("PRISONERS TESTS FAILED")
		quit(1)
		return
	print("PRISONERS TESTS PASSED")
	quit(0)

func _expect(c: bool, m: String) -> void:
	if not c:
		failed = true
		push_error("PRISONERS TEST FAILED: " + m)

func _test_feature_flag() -> void:
	_expect(not Prisoners.feature_enabled({}), "Default off.")
	_expect(Prisoners.feature_enabled({"prisoners": true}), "Flag enables system.")

func _test_capture_ratio() -> void:
	_expect(Prisoners.capture_from_casualties(0) == 0, "No survivors → no prisoners.")
	_expect(Prisoners.capture_from_casualties(10) == 2, "20% of 10 = 2.")
	_expect(Prisoners.capture_from_casualties(100) == 10, "Cap at 10 per battle.")
	_expect(Prisoners.capture_from_casualties(50, 8) == 2, "Respect remaining room under cap.")

func _test_execute_release() -> void:
	var ex: Dictionary = Prisoners.execute(2, 0.0, 0.0)
	_expect(bool(ex["accepted"]) and int(ex["prisoners"]) == 0, "Execute clears prisoners.")
	_expect(float(ex["fear"]) >= 10.0 and float(ex["respect"]) <= -10.0, "Execute raises fear and lowers respect.")
	var rel: Dictionary = Prisoners.release(3, 10.0)
	_expect(bool(rel["accepted"]) and float(rel["respect"]) >= 19.0, "Release raises respect.")

func _test_enslave_recruit() -> void:
	var en: Dictionary = Prisoners.enslave(4, 1)
	_expect(bool(en["accepted"]) and int(en["slaves"]) == 5, "Enslave adds to slave pool.")
	_expect(Prisoners.recruit_cost(3) == 60, "Recruit costs 20 gold each.")
	var bad: Dictionary = Prisoners.recruit(3, 40)
	_expect(not bool(bad["accepted"]), "Insufficient gold rejects recruit.")
	var ok: Dictionary = Prisoners.recruit(2, 50)
	_expect(bool(ok["accepted"]) and int(ok["recruited"]) == 2 and int(ok["gold"]) == 10, "Recruit spends gold and clears prisoners.")
	_expect(is_equal_approx(float(ok["morale"]), 50.0), "Recruits start at morale 50.")
