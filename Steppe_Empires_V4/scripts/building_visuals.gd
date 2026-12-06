class_name SteppeBuildingVisuals
extends RefCounted
## Procedural isometric-style building painter for the 2D RTS world.
## All geometry is drawn in world coordinates and remains independent of gameplay state.

const STONE := Color("#b99b70")
const STONE_LIGHT := Color("#e0c99a")
const STONE_DARK := Color("#594632")
const MORTAR := Color("#6f5a43")
const ROOF_RED := Color("#8d4030")
const ROOF_BLUE := Color("#286f70")
const ROOF_GREEN := Color("#526b43")
const GOLD := Color("#e2c17c")
const WINDOW := Color("#30251c")
const TEAM_BLUE := Color("#347ca0")
const TEAM_RED := Color("#a84439")

static func draw_building(canvas: CanvasItem, building: Dictionary) -> void:
	var p: Vector2 = building.get("pos", Vector2.ZERO)
	var kind := str(building.get("kind", "house"))
	var enemy := bool(building.get("enemy", false))
	var hp := float(building.get("hp", 1.0))
	var max_hp := maxf(1.0, float(building.get("max_hp", 1.0)))
	var completed := bool(building.get("completed", true))
	var team := TEAM_RED if enemy else TEAM_BLUE
	if kind == "wall":
		_draw_wall(canvas, p, building, team, hp, max_hp)
		return
	if hp <= 0.0:
		_draw_ruins(canvas, p, kind)
		return

	# Soft ground shadow and stone foundation.
	var footprint := _footprint(kind)
	canvas.draw_colored_polygon(_ellipse_points(p + Vector2(0, footprint.y * 0.69), Vector2(footprint.x * 1.24, footprint.y * 0.42)), Color(0.12, 0.10, 0.07, 0.32))
	canvas.draw_colored_polygon(PackedVector2Array([
		p + Vector2(-footprint.x, 8), p + Vector2(-footprint.x * 0.78, footprint.y * 0.55),
		p + Vector2(0, footprint.y * 0.78), p + Vector2(footprint.x * 0.78, footprint.y * 0.55),
		p + Vector2(footprint.x, 8), p + Vector2(0, -footprint.y * 0.25)
	]), STONE_DARK)
	canvas.draw_colored_polygon(PackedVector2Array([
		p + Vector2(-footprint.x, 0), p + Vector2(0, -footprint.y * 0.34),
		p + Vector2(footprint.x, 0), p + Vector2(footprint.x * 0.82, footprint.y * 0.48),
		p + Vector2(0, footprint.y * 0.68), p + Vector2(-footprint.x * 0.82, footprint.y * 0.48)
	]), STONE)
	_draw_brick_courses(canvas, p, footprint)
	match kind:
		"aul":
			_draw_aul(canvas, p, enemy, team)
		"palace":
			_draw_palace(canvas, p, enemy, team)
		"house":
			_draw_house(canvas, p, team)
		"barracks":
			_draw_barracks(canvas, p, team)
		"stable":
			_draw_stable(canvas, p, team)
		"smithy":
			_draw_smithy(canvas, p, team)
		"market":
			_draw_market(canvas, p, team)
		"watchtower":
			_draw_watchtower(canvas, p, team)
		_:
			_draw_house(canvas, p, team)
	if not completed:
		_draw_scaffolding(canvas, p, footprint, float(building.get("progress", 0.0)))
	if hp < max_hp:
		_draw_health(canvas, p, footprint, hp / max_hp)
		if hp / max_hp < 0.48:
			_draw_cracks(canvas, p, footprint)

static func _footprint(kind: String) -> Vector2:
	match kind:
		"aul": return Vector2(88, 66)
		"palace": return Vector2(104, 88)
		"barracks", "stable", "market": return Vector2(68, 52)
		"smithy": return Vector2(60, 48)
		"watchtower": return Vector2(34, 48)
		_: return Vector2(48, 38)

static func _draw_brick_courses(canvas: CanvasItem, p: Vector2, footprint: Vector2) -> void:
	var width := footprint.x * 1.55
	for row in range(3):
		var y := -8.0 + float(row) * 13.0
		canvas.draw_line(p + Vector2(-width * 0.45, y), p + Vector2(width * 0.45, y), Color(MORTAR, 0.62), 1.5)
		for col in range(5):
			var x := -width * 0.38 + float(col) * width * 0.19 + (width * 0.095 if row % 2 else 0.0)
			canvas.draw_line(p + Vector2(x, y - 5), p + Vector2(x, y + 5), Color(MORTAR, 0.42), 1.0)

static func _draw_house(canvas: CanvasItem, p: Vector2, team: Color) -> void:
	canvas.draw_colored_polygon(PackedVector2Array([p + Vector2(-42, -4), p + Vector2(0, -43), p + Vector2(42, -4), p + Vector2(34, 17), p + Vector2(-34, 17)]), ROOF_RED)
	canvas.draw_line(p + Vector2(-42, -4), p + Vector2(0, -43), Color("#e2a56d"), 3)
	canvas.draw_line(p + Vector2(0, -43), p + Vector2(42, -4), Color("#5d3028"), 3)
	canvas.draw_rect(Rect2(p + Vector2(-8, -2), Vector2(16, 29)), STONE_DARK)
	canvas.draw_rect(Rect2(p + Vector2(-5, 2), Vector2(10, 25)), Color("#785638"))
	for x in [-25.0, 25.0]:
		canvas.draw_rect(Rect2(p + Vector2(x - 5, -2), Vector2(10, 10)), WINDOW)
		canvas.draw_line(p + Vector2(x, -2), p + Vector2(x, 8), GOLD, 1.5)
	canvas.draw_line(p + Vector2(-35, 18), p + Vector2(35, 18), STONE_LIGHT, 3)

static func _draw_aul(canvas: CanvasItem, p: Vector2, enemy: bool, team: Color) -> void:
	# Large felt yurt with lattice base, felt walls and a crown ring.
	canvas.draw_colored_polygon(_ellipse_points(p + Vector2(0, 1), Vector2(136, 74)), Color("#a58a61"))
	canvas.draw_rect(Rect2(p + Vector2(-65, -12), Vector2(130, 35)), Color("#d0b98b"))
	for x in range(-56, 57, 14):
		canvas.draw_line(p + Vector2(x, -9), p + Vector2(x + 13, 20), Color("#76563b"), 2)
		canvas.draw_line(p + Vector2(x, 20), p + Vector2(x + 13, -9), Color("#76563b"), 2)
	canvas.draw_colored_polygon(PackedVector2Array([p + Vector2(-68, -12), p + Vector2(-48, -42), p + Vector2(0, -58), p + Vector2(48, -42), p + Vector2(68, -12)]), Color("#e2d0aa"))
	canvas.draw_arc(p + Vector2(0, -40), 48, PI, TAU, 28, Color("#876a45"), 3)
	canvas.draw_circle(p + Vector2(0, -56), 7, ROOF_BLUE)
	canvas.draw_rect(Rect2(p + Vector2(-10, 3), Vector2(20, 32)), Color("#61452f"))
	canvas.draw_line(p + Vector2(-62, -5), p + Vector2(62, -5), ROOF_RED if enemy else ROOF_BLUE, 5)
	canvas.draw_line(p + Vector2(-48, 27), p + Vector2(48, 27), GOLD, 2)

static func _draw_palace(canvas: CanvasItem, p: Vector2, enemy: bool, team: Color) -> void:
	# Bukhara-inspired courtyard palace, iwans and turquoise domes.
	canvas.draw_rect(Rect2(p + Vector2(-70, -5), Vector2(140, 62)), Color("#b77e4d"))
	canvas.draw_rect(Rect2(p + Vector2(-62, -15), Vector2(124, 56)), Color("#d4b17b"))
	for x in [-48.0, -16.0, 16.0, 48.0]:
		canvas.draw_rect(Rect2(p + Vector2(x - 6, 9), Vector2(12, 32)), Color("#68452f"))
		canvas.draw_arc(p + Vector2(x, 10), 6, PI, TAU, 12, GOLD, 2)
	canvas.draw_colored_polygon(PackedVector2Array([p + Vector2(-80, -13), p + Vector2(-54, -52), p + Vector2(-28, -13)]), ROOF_RED)
	canvas.draw_colored_polygon(PackedVector2Array([p + Vector2(28, -13), p + Vector2(54, -52), p + Vector2(80, -13)]), ROOF_RED)
	_draw_dome(canvas, p + Vector2(0, -39), 30, ROOF_BLUE)
	_draw_dome(canvas, p + Vector2(-54, -43), 15, Color("#3d8580"))
	_draw_dome(canvas, p + Vector2(54, -43), 15, Color("#3d8580"))
	canvas.draw_rect(Rect2(p + Vector2(-8, 16), Vector2(16, 35)), Color("#563923"))
	canvas.draw_line(p + Vector2(-68, 56), p + Vector2(68, 56), GOLD, 4)
	_draw_banner(canvas, p + Vector2(0, -85), team)

static func _draw_dome(canvas: CanvasItem, center: Vector2, radius: float, color: Color) -> void:
	canvas.draw_rect(Rect2(center + Vector2(-radius, -2), Vector2(radius * 2, 15)), STONE_LIGHT)
	canvas.draw_colored_polygon(PackedVector2Array([
		center + Vector2(-radius, 0), center + Vector2(-radius * 0.88, -radius * 0.55),
		center + Vector2(0, -radius), center + Vector2(radius * 0.88, -radius * 0.55),
		center + Vector2(radius, 0)
	]), color)
	canvas.draw_arc(center + Vector2(0, 0), radius, PI, TAU, 24, Color("#b8e0cb"), 1.6)
	canvas.draw_line(center + Vector2(0, -radius), center + Vector2(0, -radius - 9), GOLD, 2)
	canvas.draw_circle(center + Vector2(0, -radius - 10), 2.5, GOLD)

static func _draw_barracks(canvas: CanvasItem, p: Vector2, team: Color) -> void:
	canvas.draw_rect(Rect2(p + Vector2(-53, -8), Vector2(106, 43)), Color("#a98255"))
	canvas.draw_colored_polygon(PackedVector2Array([p + Vector2(-61, -8), p + Vector2(-34, -42), p + Vector2(34, -42), p + Vector2(61, -8)]), Color("#75402f"))
	canvas.draw_line(p + Vector2(-34, -42), p + Vector2(34, -42), GOLD, 3)
	canvas.draw_rect(Rect2(p + Vector2(-17, 1), Vector2(34, 34)), Color("#493426"))
	canvas.draw_rect(Rect2(p + Vector2(-12, 5), Vector2(24, 30)), Color("#8a6743"))
	for x in [-39.0, 39.0]:
		canvas.draw_rect(Rect2(p + Vector2(x - 5, -1), Vector2(10, 12)), WINDOW)
	_draw_banner(canvas, p + Vector2(42, -47), team)
	canvas.draw_line(p + Vector2(-48, 30), p + Vector2(48, 30), STONE_LIGHT, 3)

static func _draw_stable(canvas: CanvasItem, p: Vector2, team: Color) -> void:
	canvas.draw_rect(Rect2(p + Vector2(-54, -6), Vector2(108, 42)), Color("#b18a5d"))
	canvas.draw_colored_polygon(PackedVector2Array([p + Vector2(-61, -7), p + Vector2(0, -43), p + Vector2(61, -7)]), Color("#70432f"))
	canvas.draw_rect(Rect2(p + Vector2(-23, 3), Vector2(46, 33)), Color("#513b2b"))
	canvas.draw_rect(Rect2(p + Vector2(-18, 8), Vector2(36, 28)), Color("#8b6744"))
	canvas.draw_line(p + Vector2(-18, 9), p + Vector2(18, 35), GOLD, 2)
	canvas.draw_line(p + Vector2(18, 9), p + Vector2(-18, 35), GOLD, 2)
	for x in [-42.0, 42.0]:
		canvas.draw_circle(p + Vector2(x, 7), 7, STONE_DARK)
	_draw_banner(canvas, p + Vector2(43, -40), team)

static func _draw_smithy(canvas: CanvasItem, p: Vector2, team: Color) -> void:
	canvas.draw_rect(Rect2(p + Vector2(-48, -4), Vector2(96, 42)), Color("#8f7050"))
	canvas.draw_colored_polygon(PackedVector2Array([p + Vector2(-54, -5), p + Vector2(-30, -40), p + Vector2(35, -40), p + Vector2(54, -5)]), Color("#564b42"))
	canvas.draw_rect(Rect2(p + Vector2(-13, 5), Vector2(26, 32)), WINDOW)
	canvas.draw_rect(Rect2(p + Vector2(21, -28), Vector2(14, 24)), Color("#554a42"))
	canvas.draw_circle(p + Vector2(28, -32), 8, Color(0.28, 0.25, 0.22, 0.55))
	canvas.draw_circle(p + Vector2(-30, 12), 6, Color("#e28c42"))
	canvas.draw_line(p + Vector2(-37, 19), p + Vector2(-22, 5), GOLD, 3)
	_draw_banner(canvas, p + Vector2(38, -40), team)

static func _draw_market(canvas: CanvasItem, p: Vector2, team: Color) -> void:
	canvas.draw_rect(Rect2(p + Vector2(-56, -5), Vector2(112, 42)), Color("#b28a5a"))
	canvas.draw_line(p + Vector2(-55, -8), p + Vector2(55, -8), STONE_DARK, 5)
	for x in [-43.0, 0.0, 43.0]:
		canvas.draw_line(p + Vector2(x, -8), p + Vector2(x, 33), STONE_DARK, 4)
		canvas.draw_colored_polygon(PackedVector2Array([p + Vector2(x - 18, -10), p + Vector2(x - 13, -34), p + Vector2(x + 13, -34), p + Vector2(x + 18, -10)]), ROOF_RED if int(x) != 0 else ROOF_BLUE)
	canvas.draw_rect(Rect2(p + Vector2(-48, 8), Vector2(96, 7)), Color("#e0c58e"))
	canvas.draw_circle(p + Vector2(-28, 25), 6, Color("#c58c42"))
	canvas.draw_circle(p + Vector2(0, 25), 6, Color("#7d9a51"))
	canvas.draw_circle(p + Vector2(28, 25), 6, Color("#c58c42"))
	_draw_banner(canvas, p + Vector2(48, -39), team)

static func _draw_watchtower(canvas: CanvasItem, p: Vector2, team: Color) -> void:
	canvas.draw_rect(Rect2(p + Vector2(-24, -4), Vector2(48, 48)), Color("#9b7955"))
	canvas.draw_rect(Rect2(p + Vector2(-18, 3), Vector2(36, 36)), Color("#c5a77a"))
	for x in [-13.0, 0.0, 13.0]:
		canvas.draw_rect(Rect2(p + Vector2(x - 3, 10), Vector2(6, 12)), WINDOW)
	canvas.draw_rect(Rect2(p + Vector2(-31, -15), Vector2(62, 14)), STONE_DARK)
	canvas.draw_colored_polygon(PackedVector2Array([p + Vector2(-34, -15), p + Vector2(0, -56), p + Vector2(34, -15)]), ROOF_RED)
	canvas.draw_line(p + Vector2(-25, -18), p + Vector2(25, -18), GOLD, 3)
	_draw_banner(canvas, p + Vector2(0, -65), team)

static func _draw_banner(canvas: CanvasItem, pole_base: Vector2, team: Color) -> void:
	canvas.draw_line(pole_base, pole_base + Vector2(0, 32), GOLD, 2)
	canvas.draw_colored_polygon(PackedVector2Array([pole_base + Vector2(1, 2), pole_base + Vector2(23, 7), pole_base + Vector2(1, 18)]), team)
	canvas.draw_circle(pole_base + Vector2(0, 0), 2.5, GOLD)

static func _draw_scaffolding(canvas: CanvasItem, p: Vector2, footprint: Vector2, progress: float) -> void:
	var top := p - Vector2(footprint.x * 0.85, footprint.y * 0.9)
	var bottom := p + Vector2(footprint.x * 0.85, footprint.y * 0.55)
	for x: float in [-1.0, 0.0, 1.0]:
		var px := p.x + x * footprint.x * 0.8
		canvas.draw_line(Vector2(px, top.y), Vector2(px, bottom.y), Color("#76583b"), 3)
	for y in range(3):
		var py := lerpf(top.y + 8, bottom.y - 3, float(y) / 2.0)
		canvas.draw_line(Vector2(top.x, py), Vector2(bottom.x, py), Color("#c79b5e"), 2)
	canvas.draw_arc(p, footprint.x * 0.95, -PI * 0.5, -PI * 0.5 + TAU * clampf(progress, 0.0, 1.0), 28, GOLD, 4)

static func _draw_health(canvas: CanvasItem, p: Vector2, footprint: Vector2, ratio: float) -> void:
	var bar := Rect2(p + Vector2(-footprint.x * 0.55, footprint.y * 0.86), Vector2(footprint.x * 1.1, 6))
	canvas.draw_rect(bar, Color("#342820"))
	canvas.draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(ratio, 0.0, 1.0), bar.size.y)), Color("#76bb61"))

static func _draw_cracks(canvas: CanvasItem, p: Vector2, footprint: Vector2) -> void:
	var crack := Color("#49382c")
	canvas.draw_line(p + Vector2(-footprint.x * 0.1, -8), p + Vector2(0, 4), crack, 2)
	canvas.draw_line(p + Vector2(0, 4), p + Vector2(-7, 13), crack, 2)
	canvas.draw_line(p + Vector2(0, 4), p + Vector2(9, 10), crack, 2)

static func _draw_ruins(canvas: CanvasItem, p: Vector2, kind: String) -> void:
	var radius := 44.0 if kind != "palace" else 72.0
	canvas.draw_colored_polygon(PackedVector2Array([
		p + Vector2(-radius, 10), p + Vector2(-radius * 0.55, -8),
		p + Vector2(-12, 4), p + Vector2(8, -17),
		p + Vector2(radius, 13), p + Vector2(radius * 0.45, 24),
		p + Vector2(-radius * 0.35, 20)
	]), Color("#75634e"))
	for i in range(5):
		canvas.draw_line(p + Vector2(-radius * 0.65 + i * radius * 0.3, 8), p + Vector2(-radius * 0.35 + i * radius * 0.3, 18), STONE_LIGHT, 3)

static func _draw_wall(canvas: CanvasItem, p: Vector2, building: Dictionary, team: Color, hp: float, max_hp: float) -> void:
	var axis := Vector2.RIGHT.rotated(float(building.get("rotation", 0.0)))
	var normal := axis.orthogonal()
	if hp <= 0.0:
		canvas.draw_colored_polygon(PackedVector2Array([
			p - axis * 50.0 - normal * 5.0, p - axis * 25.0 - normal * 18.0,
			p + axis * 3.0 - normal * 4.0, p + axis * 28.0 - normal * 15.0,
			p + axis * 52.0 + normal * 5.0, p + axis * 21.0 + normal * 14.0,
			p - axis * 17.0 + normal * 13.0
		]), Color("#75634e"))
		return
	var corners := PackedVector2Array([
		p - axis * 58.0 - normal * 18.0, p + axis * 58.0 - normal * 18.0,
		p + axis * 58.0 + normal * 18.0, p - axis * 58.0 + normal * 18.0
	])
	canvas.draw_colored_polygon(corners, Color("#8d7658"))
	for i in range(4):
		canvas.draw_line(corners[i], corners[(i + 1) % 4], STONE_LIGHT, 3)
	for i in range(5):
		var crenel := p + axis * (float(i) - 2.0) * 24.0
		canvas.draw_line(crenel - normal * 18.0, crenel - normal * 28.0, STONE_LIGHT, 5)
	canvas.draw_line(p - axis * 48.0 + normal * 2.0, p + axis * 48.0 + normal * 2.0, MORTAR, 2)
	if hp < max_hp:
		canvas.draw_line(p + normal * 30.0 - axis * 32.0, p + normal * 30.0 + axis * 32.0, Color("#342820"), 5)
		canvas.draw_line(p + normal * 30.0 - axis * 32.0, p + normal * 30.0 + axis * (32.0 * hp / max_hp), Color("#76bb61"), 5)

static func draw_terrain_texture(canvas: CanvasItem, world_size: Vector2) -> void:
	# Deterministic, lightweight painted texture marks; no external texture dependency.
	for y in range(48, int(world_size.y), 160):
		for x in range(42, int(world_size.x), 160):
			var seed := posmod(x * 17 + y * 31, 101)
			var point := Vector2(float(x) + float(seed % 37), float(y) + float(seed % 29))
			var in_river := point.x > 1750.0 and point.x < 2110.0
			var in_rock := point.x > 2420.0 and point.x < 2920.0 and point.y > 900.0 and point.y < 1620.0
			var in_city := point.x > 3150.0 and point.x < 3900.0 and point.y > 600.0 and point.y < 1320.0
			if in_river:
				canvas.draw_line(point + Vector2(-13, 0), point + Vector2(12, -3), Color(0.82, 0.91, 0.88, 0.24), 2)
				continue
			if in_rock:
				canvas.draw_colored_polygon(PackedVector2Array([
					point + Vector2(-10, 7), point + Vector2(-2, -8),
					point + Vector2(10, 5)
				]), Color(0.38, 0.35, 0.31, 0.34))
				canvas.draw_line(point + Vector2(-2, -5), point + Vector2(5, 3), Color(0.82, 0.76, 0.65, 0.3), 1.5)
				continue
			if in_city:
				if seed % 3 == 0:
					canvas.draw_line(point, point + Vector2(20, 3), Color(0.48, 0.36, 0.25, 0.2), 3)
				else:
					canvas.draw_circle(point, 2.0, Color(0.39, 0.3, 0.22, 0.22))
				continue
			if seed % 4 == 0:
				canvas.draw_line(point + Vector2(-5, 3), point + Vector2(0, -6), Color(0.26, 0.39, 0.2, 0.38), 2)
				canvas.draw_line(point + Vector2(0, -6), point + Vector2(6, 3), Color(0.3, 0.43, 0.22, 0.38), 2)
			elif seed % 4 == 1:
				canvas.draw_circle(point, 2.0, Color(0.54, 0.39, 0.24, 0.24))
			else:
				canvas.draw_line(point + Vector2(-8, 0), point + Vector2(7, -2), Color(0.88, 0.79, 0.59, 0.25), 1.5)


static func _ellipse_points(center: Vector2, dimensions: Vector2) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in range(32):
		var angle := TAU * float(i) / 32.0
		points.append(center + Vector2(cos(angle) * dimensions.x * 0.5, sin(angle) * dimensions.y * 0.5))
	return points
