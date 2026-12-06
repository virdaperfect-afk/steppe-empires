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


## terrain_speed_at defined below with roads and lakes.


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


static func settlements() -> Array[Dictionary]:
	## Khanate capitals and tribal winter camps. Player aul and Bukhara stay in battle buildings.
	return [
		{"id": "kyrgyz", "name": "Кыргызский аил", "kind": "khanate", "pos": Vector2(560, 2920), "color": "#557e55"},
		{"id": "bukhara", "name": "Бухара", "kind": "khanate", "pos": Vector2(3500, 820), "color": "#a77b45"},
		{"id": "khiva", "name": "Хива", "kind": "khanate", "pos": Vector2(3600, 5450), "color": "#5e8e91"},
		{"id": "kokand", "name": "Коканд", "kind": "khanate", "pos": Vector2(5300, 3180), "color": "#7186a8"},
		{"id": "timurids", "name": "Самарканд", "kind": "khanate", "pos": Vector2(4300, 520), "color": "#9d4c3f"},
		{"id": "kazakh", "name": "Орда жузов", "kind": "khanate", "pos": Vector2(1350, 550), "color": "#82984e"},
		{"id": "turkmen", "name": "Стойбище туркмен", "kind": "tribe", "pos": Vector2(1050, 760), "color": "#b77b45"},
		{"id": "karakalpak", "name": "Стойбище каракалпаков", "kind": "tribe", "pos": Vector2(1450, 1250), "color": "#5f91a5"},
		{"id": "kipchak", "name": "Стойбище кыпчаков", "kind": "tribe", "pos": Vector2(900, 1750), "color": "#a65b48"},
		{"id": "karluk", "name": "Стойбище карлуков", "kind": "tribe", "pos": Vector2(2250, 2900), "color": "#9b7da8"},
		{"id": "oghuz", "name": "Стойбище огузов", "kind": "tribe", "pos": Vector2(3000, 3200), "color": "#b69a52"},
	]


static func roads() -> Array:
	## Packed polylines linking khanates, tribes, fords and the silk road.
	var silk := [
		Vector2(560, 2180), Vector2(1450, 2180), Vector2(2250, 2180),
		Vector2(3100, 2180), Vector2(4300, 2100), Vector2(5300, 2500)
	]
	var north_steppe := [
		Vector2(560, 2920), Vector2(900, 2200), Vector2(900, 1750),
		Vector2(1050, 760), Vector2(1350, 550), Vector2(2500, 600), Vector2(3500, 820)
	]
	var river_ford := [
		Vector2(1450, 1250), Vector2(1900, 2060), Vector2(2600, 1530), Vector2(3500, 820)
	]
	var east_oasis := [
		Vector2(3500, 820), Vector2(4300, 520), Vector2(4800, 1600), Vector2(5300, 3180)
	]
	var south_khiva := [
		Vector2(2250, 2900), Vector2(3000, 3200), Vector2(3200, 4300), Vector2(3600, 5450)
	]
	var west_link := [
		Vector2(400, 4000), Vector2(560, 2920), Vector2(2250, 2900)
	]
	return [silk, north_steppe, river_ford, east_oasis, south_khiva, west_link]


static func scenery() -> Array[Dictionary]:
	var items: Array[Dictionary] = []
	# Groves near wood nodes
	var groves := [Vector2(300, 2650), Vector2(1600, 500), Vector2(400, 4000), Vector2(4500, 1200), Vector2(3100, 2500)]
	for g in groves:
		for i in range(7):
			var ang := float(i) * 0.9
			items.append({
				"kind": "tree",
				"pos": g + Vector2(cos(ang), sin(ang)) * (28.0 + float(i % 3) * 16.0),
				"scale": 0.8 + float(i % 2) * 0.35
			})
	# Hills
	var hills := [Vector2(700, 3100), Vector2(1100, 3600), Vector2(2400, 3600), Vector2(4800, 3600), Vector2(800, 900), Vector2(2000, 700)]
	for h in hills:
		items.append({"kind": "hill", "pos": h, "scale": 1.2})
		items.append({"kind": "hill", "pos": h + Vector2(70, 30), "scale": 0.7})
	# Lakes
	items.append({"kind": "lake", "pos": Vector2(5050, 3350), "scale": 2.4})
	items.append({"kind": "lake", "pos": Vector2(700, 2100), "scale": 1.6})
	items.append({"kind": "lake", "pos": Vector2(4100, 4700), "scale": 1.8})
	# Mines
	for mpos in [Vector2(1250, 2450), Vector2(3700, 1800), Vector2(5200, 3200), Vector2(2800, 5200)]:
		items.append({"kind": "mine", "pos": mpos, "scale": 1.0})
	# Extra ridge peaks away from the siege gate
	for i in range(5):
		items.append({"kind": "mountain", "pos": Vector2(2480 + i * 70, 980 + (i % 2) * 90), "scale": 1.0})
	# Desert dunes
	for i in range(8):
		items.append({"kind": "dune", "pos": Vector2(2500 + i * 180, 5100 + (i % 3) * 40), "scale": 1.1})
	return items


static func nearest_settlement(pos: Vector2, radius: float = 70.0) -> Dictionary:
	var best: Dictionary = {}
	var best_d := radius
	for s in settlements():
		var d: float = pos.distance_to(Vector2(s["pos"]))
		if d < best_d:
			best_d = d
			best = s
	return best


static func _dist_to_segment(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var len2 := ab.length_squared()
	if len2 < 0.001:
		return p.distance_to(a)
	var t := clampf((p - a).dot(ab) / len2, 0.0, 1.0)
	return p.distance_to(a + ab * t)


static func on_road(pos: Vector2, width: float = 34.0) -> bool:
	for road in roads():
		var pts: Array = road
		for i in range(pts.size() - 1):
			if _dist_to_segment(pos, pts[i], pts[i + 1]) <= width:
				return true
	return false


static func terrain_speed_at(pos: Vector2) -> float:
	var r := region_at(pos)
	var base := 1.0 if r.is_empty() else float(r.get("speed", 1.0))
	# Lakes slow movement.
	for item in scenery():
		if str(item.get("kind", "")) == "lake" and pos.distance_to(Vector2(item["pos"])) < 70.0 * float(item.get("scale", 1.0)):
			base *= 0.82
			break
	if on_road(pos):
		base *= 1.12
	return base
