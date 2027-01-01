class_name GraphicsDefaults
extends Resource

const CGA = preload("res://modes/classic/cga/cga.gd")
const EGA = preload("res://modes/classic/ega/ega.gd")
const EightBit = preload("res://modes/8bit/eight_bit.gd")

@export var screen_size: Vector2 = EGA.SCREEN_SIZE
@export var world_size: Vector2 = EGA.WORLD_SIZE
@export var sun_color: Color = EGA.SUN_COLOR
@export var moon_color: Color = EGA.MOON_COLOR
@export var explosion_radius: float = EGA.EXPLOSION_RADIUS

static func for_mode(mode: int) -> GraphicsDefaults:
	var result := GraphicsDefaults.new()
	var config: GDScript = EightBit if mode == 2 else (CGA if mode == 0 else EGA)
	result.screen_size = config.SCREEN_SIZE
	result.world_size = config.WORLD_SIZE
	result.sun_color = config.SUN_COLOR
	result.moon_color = config.MOON_COLOR if mode != 2 else config.SUN_COLOR
	result.explosion_radius = config.EXPLOSION_RADIUS
	return result
