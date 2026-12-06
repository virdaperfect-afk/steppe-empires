extends SceneTree

const ASSETS := [
    "res://assets/3d/buildings/nomad_yurt.glb",
    "res://assets/3d/buildings/bukhara_palace.glb",
    "res://assets/3d/buildings/steppe_barracks.glb",
    "res://assets/3d/buildings/steppe_stable.glb",
    "res://assets/3d/buildings/silk_road_market.glb",
    "res://assets/3d/buildings/fortress_watchtower.glb"
]

func _initialize() -> void:
    var failed := false
    for path in ASSETS:
        if not FileAccess.file_exists(path):
            failed = true
            push_error("Missing 3D building asset: " + path)
        elif FileAccess.get_file_as_bytes(path).size() < 1024:
            failed = true
            push_error("3D building asset is unexpectedly small: " + path)
    if failed:
        print("BUILDING ASSET TESTS FAILED")
        quit(1)
    else:
        print("BUILDING ASSET TESTS PASSED")
        quit(0)
