extends Node3D
## First 3D campaign-map foundation for Steppe Empires Phase 3.
## This is a new 3D scene; the existing 2D prototype remains available separately.

const FACTION_COLORS := [
    Color("#c79b42"), Color("#5d8aaf"), Color("#9b704d"),
    Color("#789a72"), Color("#a56b70"), Color("#b5a16b"), Color("#8071a8")
]

var simulation: Node

func _ready() -> void:
    _create_environment()
    _create_terrain()
    _create_camera()
    _create_settlements()
    simulation = preload("res://scripts/phase3_simulation.gd").new()
    simulation.name = "CampaignSimulation"
    add_child(simulation)

func _create_environment() -> void:
    var world_environment := WorldEnvironment.new()
    var environment := Environment.new()
    environment.background_mode = Environment.BG_SKY
    environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    environment.ambient_light_color = Color("#d5c9ad")
    environment.ambient_light_energy = 0.65
    world_environment.environment = environment
    add_child(world_environment)
    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-48.0, -32.0, 0.0)
    sun.light_energy = 1.2
    sun.shadow_enabled = true
    add_child(sun)

func _create_terrain() -> void:
    var ground := MeshInstance3D.new()
    var plane := PlaneMesh.new()
    plane.size = Vector2(180.0, 180.0)
    ground.mesh = plane
    var material := StandardMaterial3D.new()
    material.albedo_color = Color("#8e875c")
    material.roughness = 1.0
    ground.material_override = material
    ground.position.y = -0.5
    add_child(ground)
    for i in range(9):
        var ridge := MeshInstance3D.new()
        var mesh := BoxMesh.new()
        mesh.size = Vector3(2.5, 1.2 + float(i % 3) * 0.4, 34.0)
        ridge.mesh = mesh
        var ridge_material := StandardMaterial3D.new()
        ridge_material.albedo_color = Color("#77745c")
        ridge.material_override = ridge_material
        ridge.position = Vector3(-65.0 + i * 16.0, 0.0, -58.0 + float(i % 3) * 10.0)
        ridge.rotation_degrees.y = float(i * 13)
        add_child(ridge)

func _create_camera() -> void:
    var camera := Camera3D.new()
    camera.position = Vector3(0.0, 58.0, 68.0)
    camera.rotation_degrees = Vector3(-38.0, 0.0, 0.0)
    camera.current = true
    camera.fov = 52.0
    add_child(camera)

func _create_settlements() -> void:
    for i in range(7):
        var settlement := Node3D.new()
        settlement.name = "Settlement_" + str(i + 1)
        settlement.position = Vector3(-60.0 + float(i) * 20.0, 0.0, sin(float(i) * 0.8) * 17.0)
        add_child(settlement)
        var keep := MeshInstance3D.new()
        var mesh := CylinderMesh.new()
        mesh.top_radius = 1.2
        mesh.bottom_radius = 1.8
        mesh.height = 3.2
        keep.mesh = mesh
        var mat := StandardMaterial3D.new()
        mat.albedo_color = FACTION_COLORS[i]
        mat.roughness = 0.8
        keep.material_override = mat
        keep.position.y = 1.6
        settlement.add_child(keep)
        var tower := MeshInstance3D.new()
        var tower_mesh := BoxMesh.new()
        tower_mesh.size = Vector3(1.0, 4.5, 1.0)
        tower.mesh = tower_mesh
        tower.material_override = mat
        tower.position = Vector3(0.0, 3.6, 0.0)
        settlement.add_child(tower)
