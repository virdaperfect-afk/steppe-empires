extends SceneTree
const Fog = preload("res://scripts/fog_of_war.gd")
const Horses = preload("res://scripts/horses.gd")
var failed := false
func _initialize() -> void:
	_run()
func _run() -> void:
	_expect(Fog.vision_radius("jigit") == 300.0, "scout vision")
	_expect(Fog.vision_radius("spear") == 220.0, "default vision")
	_expect(Fog.is_visible(Vector2.ZERO, Vector2(100, 0), "spear"), "near visible")
	_expect(not Fog.is_visible(Vector2.ZERO, Vector2(500, 0), "spear"), "far hidden")
	_expect(Horses.is_cavalry_kind("jigit"), "jigit cav")
	_expect(not Horses.can_recruit_cavalry("jigit", 0), "no horses")
	var spend: Dictionary = Horses.spend_on_recruit("jigit", 2)
	_expect(bool(spend["accepted"]) and int(spend["horses"]) == 1, "spend horse")
	var tick: Dictionary = Horses.pasture_tick(19.0, 2.0, true)
	_expect(int(tick["produced"]) == 1, "pasture yield")
	if failed:
		print("FOG_HORSES TESTS FAILED"); quit(1)
	else:
		print("FOG_HORSES TESTS PASSED"); quit(0)
func _expect(c: bool, m: String) -> void:
	if not c:
		failed = true
		push_error("FH TEST FAILED: " + m)
