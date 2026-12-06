class_name SteppeUIIconAtlas
extends RefCounted
## Small semantic wrapper around the shared 64x64 SVG icon atlas.

const ATLAS_PATH := "res://assets/ui/steppe_icons.svg"
const CELL_SIZE := Vector2i(64, 64)
const ICON_CELLS := {
	"food": Vector2i(0, 0),
	"wood": Vector2i(1, 0),
	"stone": Vector2i(2, 0),
	"gold": Vector2i(3, 0),
	"population": Vector2i(4, 0),
	"authority": Vector2i(5, 0),
	"settlement": Vector2i(0, 1),
	"barracks": Vector2i(1, 1),
	"cavalry": Vector2i(2, 1),
	"attack": Vector2i(3, 1),
	"diplomacy": Vector2i(4, 1),
	"seasons": Vector2i(5, 1),
}

static var _atlas_texture: Texture2D

static func texture_for(icon_name: String) -> AtlasTexture:
	if not ICON_CELLS.has(icon_name):
		push_warning("Unknown Steppe Empires UI icon: %s" % icon_name)
		return null
	if _atlas_texture == null:
		_atlas_texture = load(ATLAS_PATH) as Texture2D
	if _atlas_texture == null:
		push_error("Could not load UI icon atlas: %s" % ATLAS_PATH)
		return null
	var cell: Vector2i = ICON_CELLS[icon_name]
	var region := Rect2i(cell * CELL_SIZE, CELL_SIZE)
	var texture := AtlasTexture.new()
	texture.atlas = _atlas_texture
	texture.region = region
	return texture

static func icon_names() -> PackedStringArray:
	var names := PackedStringArray()
	for icon_name in ICON_CELLS:
		names.append(icon_name)
	names.sort()
	return names
