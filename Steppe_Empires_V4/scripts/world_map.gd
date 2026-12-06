extends RefCounted
class_name SteppeWorldMap
## Open-world region layout for the steppe campaign map.
## Coordinates match battle.gd WORLD_SIZE (default 6144).

const DEFAULT_SIZE := Vector2(6144.0, 6144.0)
const CELL := 64.0


static func regions() -> Array[Dictionary]:
	## Biome bands and named locations (open world).
	return [
		{"id": "home_steppe", "name": "Родная степь", "rect": Rect2(0, 2400, 2000, 2200), "color": Color("#82964f"), "speed": 1.05},
		{"id": "pasture_north", "name": "Северные пастбища", "rect": Rect2(200, 200, 2200, 1400), "color": Color("#91a45d"), "speed": 1.08},
		{"id": "river_corridor", "name": "Речной коридор", "rect": Rect2(1600, 0, 500, 6144), "color": Color("#7199a8"), "speed": 0.92},
		{"id": "ford", "name": "Брод", "rect": Rect2(1690, 1940, 480, 250), "color": Color("#d9c58f"), "speed": 1.0},
		{"id": "ridge", "name": "Каменистый хребет", "rect": Rect2(2420, 900, 500, 720), "color": Color("#827b70"), "speed": 0.75},
		{"id": "ridge_pass", "name": "Перевал", "rect": Rect2(2600, 1450, 180, 170), "color": Color("#b8a47a"), "speed": 0.95},
		{"id": "bukhara_lands", "name": "Земли Бухары", "rect": Rect2(3000, 200, 2800, 2000), "color": Color("#d5bd8c"), "speed": 1.0},
		{"id": "oasis_east", "name": "Восточный оазис", "rect": Rect2(4800, 2800, 1100, 1200), "color": Color("#6f9e6a"), "speed": 1.02},
		{"id": "desert_south", "name": "Южные барханы", "rect": Rect2(2200, 4800, 2800, 1200), "color": Color("#c9a86c"), "speed": 0.88},
		{"id": "tribal_west", "name": "Западные кочевья", "rect": Rect2(50, 3200, 900, 1600), "color": Color("#9aab5c"), "speed": 1.06},
		{"id": "silk_road", "name": "Шёлковый путь", "rect": Rect2(800, 2100, 4200, 180), "color": Color("#cdbb8a"), "speed": 1.1},
	]


static func resource_layout() -> Array[Dictionary]:
	## Index 0–2 near player aul (regression), 3–5 Bukhara workers, rest open world.
	return [
		{"type": "food", "pos": Vector2(900, 3450), "amount": 1800.0, "radius": 42.0, "region": "home_steppe"},
		{"type": "wood", "pos": Vector2(300, 2650), "amount": 1800.0, "radius": 48.0, "region": "home_steppe"},
		{"type": "gold", "pos": Vector2(1250, 2450), "amount": 1400.0, "radius": 42.0, "region": "home_steppe"},
		{"type": "food", "pos": Vector2(2600, 1700), "amount": 1400.0, "radius": 42.0, "region": "silk_road"},
		{"type": "wood", "pos": Vector2(3100, 2500), "amount": 1500.0, "radius": 48.0, "region": "bukhara_lands"},
		{"type": "gold", "pos": Vector2(3700, 1800), "amount": 1400.0, "radius": 42.0, "region": "bukhara_lands"},
		{"type": "food", "pos": Vector2(900, 800), "amount": 1600.0, "radius": 44.0, "region": "pasture_north"},
		{"type": "wood", "pos": Vector2(1600, 500), "amount": 1500.0, "radius": 48.0, "region": "pasture_north"},
		{"type": "gold", "pos": Vector2(5200, 3200), "amount": 1200.0, "radius": 40.0, "region": "oasis_east"},
		{"type": "food", "pos": Vector2(5000, 3400), "amount": 1700.0, "radius": 46.0, "region": "oasis_east"},
		{"type": "wood", "pos": Vector2(400, 4000), "amount": 1400.0, "radius": 48.0, "region": "tribal_west"},
		{"type": "gold", "pos": Vector2(2800, 5200), "amount": 1100.0, "radius": 40.0, "region": "desert_south"},
		{"type": "food", "pos": Vector2(3500, 5000), "amount": 1300.0, "radius": 42.0, "region": "desert_south"},
		{"type": "wood", "pos": Vector2(4500, 1200), "amount": 1200.0, "radius": 46.0, "region": "bukhara_lands"},
	]


static func region_at(pos: Vector2) -> Dictionary:
	var best: Dictionary = {}
	for r in regions():
		if Rect2(r["rect"]).has_point(pos):
			# Prefer smaller / more specific rects by area
			if best.is_empty() or Rect2(r["rect"]).get_area() < Rect2(best["rect"]).get_area():
				best = r
	return best


static func terrain_speed_at(pos: Vector2) -> float:
	var r := region_at(pos)
	if r.is_empty():
		return 1.0
	return float(r.get("speed", 1.0))


static func grid_size(world: Vector2 = DEFAULT_SIZE) -> Vector2i:
	return Vector2i(maxi(1, int(world.x / CELL)), maxi(1, int(world.y / CELL)))


static func landmark_labels() -> Array[Dictionary]:
	return [
		{"text": "Аил", "pos": Vector2(560, 2860)},
		{"text": "Бухара", "pos": Vector2(3500, 820)},
		{"text": "Северные пастбища", "pos": Vector2(900, 400)},
		{"text": "Восточный оазис", "pos": Vector2(5100, 3000)},
		{"text": "Южные барханы", "pos": Vector2(3200, 5300)},
		{"text": "Западные кочевья", "pos": Vector2(200, 3800)},
		{"text": "Шёлковый путь", "pos": Vector2(2500, 2080)},
		{"text": "Хребет", "pos": Vector2(3000, 1100)},
	]
