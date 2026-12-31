class_name GameVisuals
extends Node2D

const Bandana := preload("res://scripts/game/bandana.gd")
var bandanas: Array[Bandana] = []

const EGA := preload("res://scripts/game/config/ega.gd")
const CGA := preload("res://scripts/game/config/cga.gd")
const GORILLA_CGA_TEXTURE: Texture2D = preload("res://assets/gorilla-bas-extract/textures/gorilla-cga-sheet.png")
const BANANA_CGA_TEXTURE: Texture2D = preload("res://assets/gorilla-bas-extract/textures/banana-cga-sheet.png")
const GORILLA_EGA_TEXTURE: Texture2D = preload("res://assets/gorilla-bas-extract/textures/gorilla-ega-sheet.png")
const BANANA_EGA_TEXTURE: Texture2D = preload("res://assets/gorilla-bas-extract/textures/banana-ega-sheet.png")
const ATLAS_8BIT: Texture2D = preload("res://assets/8bit/textures/nes-atlas.svg")
var impact_step_duration: float = 0.05
const GorillaActor = preload("res://scripts/game/gorilla_actor.gd")
const BananaProjectile = preload("res://scripts/game/banana_projectile.gd")
var banana_frame_duration: float = 0.1
var idle_frame_duration: float = 0.5

var _gorilla_texture: Texture2D = GORILLA_EGA_TEXTURE
var _banana_texture: Texture2D = BANANA_EGA_TEXTURE
var _gorilla_sprites: Array[GorillaActor] = []
@onready var _banana: BananaProjectile = $BananaProjectile
@onready var _player_one: GorillaActor = $Player1Gorilla
@onready var _player_two: GorillaActor = $Player2Gorilla
@onready var _hit_burst: Node2D = $GorillaHitBurst
var _burst_frame: int = 0
@onready var _impact_effect: ColorRect = get_node_or_null("BuildingImpact")
@onready var _impact_sprite: Sprite2D = get_node_or_null("AtlasImpact")
var _impact_material: ShaderMaterial
var _impact_elapsed: float = 0.0
var _impact_steps: int = 0
var classic_night := false
var _sun: DayNight
@onready var wind_indicator = $WindIndicator
var world_root: Node2D
var sixteen_bit := false
var _is_cga: bool
var _is_8bit: bool
var _screen_size: Vector2
var _sun_center_x: float
var _sun_color: Color


func configure(parent: Node2D, is_cga: bool, screen_size: Vector2, sun_center_x: float, sun_color: Color, is_8bit: bool = false) -> void:
	world_root = parent
	_is_cga = is_cga
	_is_8bit = is_8bit
	_screen_size = screen_size
	_sun_center_x = sun_center_x
	_sun_color = sun_color
	_gorilla_texture = GORILLA_CGA_TEXTURE if _is_cga else GORILLA_EGA_TEXTURE
	_banana_texture = BANANA_CGA_TEXTURE if _is_cga else BANANA_EGA_TEXTURE
	if _is_8bit:
		_gorilla_texture = ATLAS_8BIT
		_banana_texture = ATLAS_8BIT
	if sixteen_bit:
		_gorilla_texture = preload("res://assets/16bit/rivals.png")
		_banana_texture = _gorilla_texture
	if _impact_sprite:
		_impact_sprite.texture = _gorilla_texture
	_create_visuals()


func gorilla_frame_size() -> Vector2:
	return _gorilla_sprites[0].frame_size()


func gorilla_collision_bounds(index: int) -> Rect2:
	return _gorilla_sprites[index].collision_bounds()


func place_gorillas(positions: Array[Vector2]) -> void:
	for index in _gorilla_sprites.size():
		_gorilla_sprites[index].place(positions[index])


func start_projectile(player_index: int, angle: float = 0.0, speed: float = 0.0) -> void:
	if _is_8bit:
		_gorilla_sprites[1 - player_index].set_pose(0)
	var origin := _gorilla_sprites[player_index].throw_origin()
	_banana.launch(origin, angle, speed, 1.0 if player_index == 0 else -1.0)


func set_projectile_visible(show_projectile: bool) -> void:
	_banana.visible = show_projectile


func set_sun_reacting(reacting: bool) -> void:
	_sun.set_reacting(reacting)


func set_sun_night(night: bool) -> void:
	_sun.set_night(night)


func hide_gorilla(index: int) -> void:
	_gorilla_sprites[index].hide()


func advance_idle(delta: float) -> void:
	for gorilla in _gorilla_sprites:
		gorilla.advance_idle(delta, idle_frame_duration)


func hit_burst_radius() -> float:
	return 20.0 if _is_cga else 40.0


func start_hit_burst(center: Vector2) -> void:
	_reset_impact()
	_hit_burst.position = center
	_burst_frame = 0
	_hit_burst.show()
	_hit_burst.get_node("AnimationPlayer").seek(float(_burst_frame) / 10.0, true)


func update_hit_burst(progress: float) -> void:
	var next_frame := floori(progress * 10.0)
	if next_frame >= 10:
		_hit_burst.hide()
	elif next_frame != _burst_frame:
		_burst_frame = next_frame
		_hit_burst.get_node("AnimationPlayer").seek(float(_burst_frame) / 10.0, true)




func _start_impact(center: Vector2) -> void:
	if _is_8bit:
		_impact_elapsed = 0.0
		_impact_sprite.position = center.round()
		_impact_sprite.get_node("AnimationPlayer").play("burst")
		_impact_sprite.get_node("AnimationPlayer").pause()
		_impact_sprite.get_node("AnimationPlayer").seek(0.0, true)
		_impact_sprite.show()
		return
	var radius: float = _screen_size.y / 50.0
	var increment: float = 0.41 if _is_cga else 0.5
	_impact_steps = floori(radius / increment) + 1
	_impact_elapsed = 0.0
	_impact_effect.size = Vector2.ONE * (radius * 2.0 + 1.0)
	_impact_effect.position = center.floor() - Vector2.ONE * radius
	_impact_material.set_shader_parameter("radius", radius)
	_impact_material.set_shader_parameter("increment", increment)
	_impact_material.set_shader_parameter("aspect", 5.0 / 6.0 if _is_cga else 35.0 / 48.0)
	_impact_material.set_shader_parameter("explosion_color", CGA.ink(classic_night) if _is_cga else EGA.impact(classic_night))
	_impact_material.set_shader_parameter("background_color", Color.BLACK if _is_cga or classic_night else Color8(0, 0, 170))
	_impact_material.set_shader_parameter("erased_steps", 0)
	_impact_effect.show()


func _advance_impact(delta: float) -> void:
	if _is_8bit:
		if _impact_sprite.visible:
			_impact_elapsed += delta
			var frame: int = floori(_impact_elapsed / impact_step_duration)
			if frame >= 4:
				_impact_sprite.hide()
			else:
				_impact_sprite.get_node("AnimationPlayer").seek(float(frame) / 4.0, true)
		return
	if not is_instance_valid(_impact_effect) or not _impact_effect.visible:
		return
	_impact_elapsed += delta
	var steps: int = floori(_impact_elapsed / impact_step_duration)
	if steps > _impact_steps:
		_reset_impact()
	else:
		_impact_material.set_shader_parameter("erased_steps", steps)


func _reset_impact() -> void:
	_hit_burst.hide()
	if is_instance_valid(_impact_sprite):
		_impact_sprite.hide()
	if is_instance_valid(_impact_effect):
		_impact_effect.hide()
		_impact_material.set_shader_parameter("erased_steps", 0)
	_impact_elapsed = 0.0
	_impact_steps = 0


func _point_is_sun_color(point: Vector2) -> bool:
	return is_instance_valid(_sun) and _sun.contains_color(world_root.to_global(point))


func _set_gorilla_frame(index: int, frame: int) -> void:
	_gorilla_sprites[index].set_pose(frame)


func _create_visuals() -> void:
	_hit_burst.set("radius", hit_burst_radius())
	_hit_burst.set("is_cga", _is_cga)
	_hit_burst.set("is_8bit", _is_8bit)
	_hit_burst.set("classic_night", classic_night)
	_hit_burst.get_node("AnimationPlayer").play("burst")
	_hit_burst.get_node("AnimationPlayer").pause()
	if _impact_effect:
		_impact_material = _impact_effect.material as ShaderMaterial
	var mode: String = "8bit" if _is_8bit else ("cga" if _is_cga else "ega")
	var root: String = "res://assets/8bit/tilemaps/" if _is_8bit else "res://assets/gorilla-bas-extract/tilemaps/"
	_sun = world_root.get_node_or_null("DayNight") as DayNight
	if _sun == null:
		# Standalone previews use the same component as the authored world.
		_sun = preload("res://scenes/prototype/components/day_night.tscn").instantiate() as DayNight
		_sun.appearance = load("res://resources/celestial/" + ("16bit" if sixteen_bit else mode) + ".tres") as CelestialAppearance
		add_child(_sun)
	_sun.configure(_sun_center_x, _sun_color, _is_8bit, classic_night)

	bandanas.clear()
	_gorilla_sprites = [_player_one, _player_two]
	var tiles := preload("res://assets/16bit/gorilla.tres") if sixteen_bit else load(root + "gorilla-" + mode + ".tres") as TileSet
	for index in 2:
		var gorilla := _gorilla_sprites[index]
		gorilla.configure(tiles, index, _is_cga, classic_night, _is_8bit)
		if _is_8bit:
			gorilla.bandana.sixteen_bit = sixteen_bit
			bandanas.append(gorilla.bandana)
	_banana.configure(_banana_texture, _is_cga, classic_night, _is_8bit)
	wind_indicator.configure(_is_cga, classic_night, _screen_size)
