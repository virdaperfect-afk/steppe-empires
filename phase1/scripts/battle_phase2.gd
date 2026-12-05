extends "res://scripts/battle.gd"

func _check_victory() -> void:
    var manager := get_node_or_null("Phase2Manager")
    if manager != null and bool(manager.get("city_captured")):
        return
    super._check_victory()
