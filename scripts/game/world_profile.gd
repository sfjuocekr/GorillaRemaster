class_name WorldProfile
extends Resource

@export_enum("CGA", "EGA", "8-bit") var source: int = 2
@export var classic_night: bool = false
@export var sixteen_bit: bool = false
@export var neon_street: bool = false
@export_range(0, 3) var biome: int = 0
@export var viewport_size: Vector2i = Vector2i(1280, 720)
@export var background_color: Color = Color8(8, 14, 48)
@export var skyline_tiles: TileSet
@export var celestial_tiles: TileSet
@export var gameplay_cues: AudioCueSet
const CityDefinition = preload("res://scripts/rivals/city_definition.gd")
@export var city_definition: CityDefinition
@export_range(0, 3) var initial_season: int = 0
@export var ega_night_filter: bool = false
@export var classic_seed: int = -1
@export var camera_zoom_override: float = 0.0
