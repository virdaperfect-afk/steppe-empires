extends "res://scripts/battle.gd"

func _check_victory() -> void:
    var manager := get_node_or_null("Phase2Manager")
    if manager == null:
        super._check_victory()
        return

    # Phase 2 owns the capture/consolidation victory condition; the Phase 1
    # proximity check could incorrectly award victory while defenders survived elsewhere.
    var ail_hp := 0.0
    for building in buildings:
        if int(building.id) == player_ail_id:
            ail_hp = float(building.hp)
            break
    if ail_hp <= 0.0:
        game_state = "defeat"
        _log("ПОРАЖЕНИЕ. Аил разрушен.")
