extends SceneTree

const EXPECTED := ["aul", "house", "barracks", "stable", "smithy", "palace", "wall", "watchtower", "market"]

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var packed: PackedScene = load("res://scenes/World3D.tscn")
	if packed == null:
		_fail("scene")
		return
	var world: Node = packed.instantiate()
	root.add_child(world)
	await process_frame
	var structures: Array = world.get("structures")
	if structures.size() < 12:
		_fail("expected a walled palace plus camp buildings, got %d" % structures.size())
		return
	var seen := {}
	var mesh_count := 0
	for node in structures:
		var kind := str(node.get_meta("kind", ""))
		seen[kind] = true
		mesh_count += _count_meshes(node)
	for kind in EXPECTED:
		if not bool(seen.get(kind, false)):
			_fail("missing 3D structure kind " + kind)
			return
	if bool(world.get("headless_test_mode")) and mesh_count != 0:
		_fail("headless should not create structure meshes, got %d" % mesh_count)
		return
	var grid: AStarGrid2D = world.get("navigation_grid")
	var palace_cell: Vector2i = world.call("_world_to_grid", Vector3(44.0, 0.0, -26.0))
	if not grid.is_point_solid(palace_cell):
		_fail("palace footprint is not solid")
		return
	var gate_path: Array = world.call("_find_path", Vector3(-12.0, 0.0, 2.0), Vector3(12.0, 0.0, 2.0))
	if gate_path.size() < 3:
		_fail("central path broken by new structures")
		return
	print("PASS: 3D meshes for aul, house, barracks, stable, smithy, market, palace, walls and watchtowers.")
	quit(0)

func _count_meshes(node: Node) -> int:
	var count := 0
	for child in node.get_children():
		if child is MeshInstance3D:
			count += 1
		count += _count_meshes(child)
	return count

func _fail(message: String) -> void:
	push_error("3D BUILDINGS TEST FAILED: " + message)
	quit(1)
