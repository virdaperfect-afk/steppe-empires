extends SceneTree

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    var packed: PackedScene = load("res://scenes/Battle.tscn")
    if packed == null:
        push_error("Mobile input regression: Battle scene failed to load")
        quit(1)
        return
    var battle = packed.instantiate()
    root.add_child(battle)
    await process_frame

    battle.set("camera_pos", Vector2(2048, 2048))
    battle.set("camera_zoom", 0.85)
    var anchor_screen := Vector2(720, 390)
    var anchor_before: Vector2 = battle.call("_screen_to_world", anchor_screen)
    battle.call("_set_zoom_at_screen_point", 1.25, anchor_screen)
    var anchor_after: Vector2 = battle.call("_screen_to_world", anchor_screen)
    if anchor_before.distance_to(anchor_after) > 0.05:
        push_error("Mobile input regression: zoom moved the world point under the cursor")
        quit(1)
        return

    battle.call("_set_zoom_at_screen_point", 9.0, anchor_screen)
    if not is_equal_approx(float(battle.get("camera_zoom")), 1.6):
        push_error("Mobile input regression: zoom-in limit was not enforced")
        quit(1)
        return
    battle.call("_set_zoom_at_screen_point", 0.01, anchor_screen)
    if not is_equal_approx(float(battle.get("camera_zoom")), 0.6):
        push_error("Mobile input regression: zoom-out limit was not enforced")
        quit(1)
        return

    battle.set("camera_pos", Vector2(-5000, 9000))
    battle.call("_clamp_camera")
    var camera: Vector2 = battle.get("camera_pos")
    var half := battle.get_viewport_rect().size * 0.5 / float(battle.get("camera_zoom"))
    if camera.x < half.x - 0.01 or camera.x > 4096.0 - half.x + 0.01:
        push_error("Mobile input regression: camera escaped horizontal world bounds")
        quit(1)
        return
    if camera.y < half.y - 0.01 or camera.y > 4096.0 - half.y + 0.01:
        push_error("Mobile input regression: camera escaped vertical world bounds")
        quit(1)
        return

    print("MOBILE_INPUT_REGRESSION_OK: anchored zoom, zoom limits and camera bounds")
    quit(0)
