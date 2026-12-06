extends SceneTree
const Spies = preload("res://scripts/spies.gd")
const Night = preload("res://scripts/night_cycle.gd")
const Disease = preload("res://scripts/disease.gd")
var failed := false
func _initialize() -> void:
	_run()
func _run() -> void:
	# Spies
	_expect(not Spies.feature_enabled({}), "spies off")
	var hire := Spies.hire(100)
	_expect(bool(hire["accepted"]) and int(hire["gold"]) == 20, "hire 80 gold")
	_expect(Spies.mission_roll(0.3), "success roll")
	_expect(not Spies.mission_roll(0.1), "fail roll")
	var recon := Spies.recon(true)
	_expect(bool(recon["accepted"]) and float(recon["reveal_radius"]) == 400.0, "recon ok")
	var fail := Spies.recon(false)
	_expect(bool(fail["caught"]), "fail caught")
	var prov := Spies.provoke(true, 50.0)
	_expect(is_equal_approx(float(prov["loyalty"]), 35.0), "provoke -15 loyalty")
	var bribe := Spies.bribe_governor(true, 70.0)
	_expect(is_equal_approx(float(bribe["fidelity"]), 45.0), "bribe -25 fidelity")
	# Night
	_expect(Night.is_night(10.0), "night first 40s")
	_expect(not Night.is_night(50.0), "day after 40s")
	_expect(is_equal_approx(Night.archer_accuracy(true), 0.75), "night accuracy")
	_expect(is_equal_approx(Night.night_march_speed(true, true, true), 1.10), "night march cav")
	_expect(is_equal_approx(Night.surprise_morale_penalty(true, true), 10.0), "surprise")
	# Disease
	_expect(Disease.cluster_risk(30, 45.0, true), "cluster risk")
	_expect(not Disease.cluster_risk(10, 45.0, true), "too few units")
	var sick := Disease.apply_sickness({"hp": 50.0, "kind": "spear"})
	_expect(bool(sick["sick"]), "marked sick")
	var ticked := Disease.tick_sickness(sick, 5.0)
	_expect(float(ticked["hp"]) < 50.0, "dps while sick")
	_expect(is_equal_approx(Disease.speed_multiplier(sick), 0.80), "slow when sick")
	if failed:
		print("SPIES_NIGHT_DISEASE TESTS FAILED"); quit(1)
	else:
		print("SPIES_NIGHT_DISEASE TESTS PASSED"); quit(0)
func _expect(c: bool, m: String) -> void:
	if not c:
		failed = true
		push_error("SND TEST FAILED: " + m)
