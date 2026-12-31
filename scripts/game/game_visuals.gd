class_name GameVisuals
extends Node2D

const Bandana := preload("res://scripts/game/bandana.gd")
var bandanas: Array[Bandana] = []

const CGA := preload("res://scripts/game/config/cga.gd")
const GORILLA_CGA_TEXTURE: Texture2D = preload("res://assets/gorilla-bas-extract/textures/gorilla-cga-sheet.png")
const BANANA_CGA_TEXTURE: Texture2D = preload("res://assets/gorilla-bas-extract/textures/banana-cga-sheet.png")
const SUN_CGA_TEXTURE: Texture2D = preload("res://assets/gorilla-bas-extract/textures/sun-cga-sheet.png")
const GORILLA_EGA_TEXTURE: Texture2D = preload("res://assets/gorilla-bas-extract/textures/gorilla-ega-sheet.png")
const BANANA_EGA_TEXTURE: Texture2D = preload("res://assets/gorilla-bas-extract/textures/banana-ega-sheet.png")
const SUN_EGA_TEXTURE: Texture2D = preload("res://assets/gorilla-bas-extract/textures/sun-ega-sheet.png")
const ATLAS_8BIT: Texture2D = preload("res://assets/8bit/textures/nes-atlas.svg")
const IMPACT_SHADER: Shader = preload("res://shaders/impact_explosion.gdshader")
var impact_step_duration: float = 0.05
const BANANA_ROTATION_FRAMES: Array[int] = [0, 1, 3, 2]
var banana_frame_duration: float = 0.1
var idle_frame_duration: float = 0.5
const ATLAS_GORILLA_FRAMES: Array[int] = [0, 2, 3, 4]

var _gorilla_texture: Texture2D = GORILLA_EGA_TEXTURE
var _banana_texture: Texture2D = BANANA_EGA_TEXTURE
var _sun_texture: Texture2D = SUN_EGA_TEXTURE
var _gorilla_sprites: Array[TileMapLayer] = []
var _gorilla_rest_bounds: Array[Rect2] = []
var _banana: Sprite2D
var _hit_burst: Node2D
var _burst_frame: int = 0
var _impact_effect: ColorRect
var _impact_sprite: Sprite2D
var _impact_material: ShaderMaterial
var _impact_elapsed: float = 0.0
var _impact_steps: int = 0
var classic_night := false
var _rays: TileMapLayer
var _sun: TileMapLayer
var _sun_image: Image
var _sun_image_texture: Texture2D
var _wind_line: Polygon2D
var _wind_head: Node2D
var world_root: Node2D
var sixteen_bit := false
var _is_cga: bool
var _is_8bit: bool
var _screen_size: Vector2
var _sun_center_x: float
var _sun_color: Color
var _idle_elapsed: float = 0.0
var _sun_source: int = 0


func configure(parent: Node2D, is_cga: bool, screen_size: Vector2, sun_center_x: float, sun_color: Color, is_8bit: bool = false) -> void:
	world_root = parent
	_is_cga = is_cga
	_is_8bit = is_8bit
	_screen_size = screen_size
	_sun_center_x = sun_center_x
	_sun_color = sun_color
	_gorilla_texture = GORILLA_CGA_TEXTURE if _is_cga else GORILLA_EGA_TEXTURE
	_banana_texture = BANANA_CGA_TEXTURE if _is_cga else BANANA_EGA_TEXTURE
	_sun_texture = SUN_CGA_TEXTURE if _is_cga else SUN_EGA_TEXTURE
	if _is_8bit:
		_gorilla_texture = ATLAS_8BIT
		_banana_texture = ATLAS_8BIT
		_sun_texture = ATLAS_8BIT
	if sixteen_bit:
		_gorilla_texture = preload("res://assets/16bit/rivals.png")
		_banana_texture = _gorilla_texture
		_sun_texture = _gorilla_texture
	_create_visuals()


func gorilla_frame_size() -> Vector2:
	return Vector2(_gorilla_sprites[0].tile_set.tile_size)


func gorilla_collision_bounds(index: int) -> Rect2:
	var bounds: Rect2 = _gorilla_rest_bounds[index]
	return Rect2(_gorilla_sprites[index].position + bounds.position, bounds.size)


func _resting_gorilla_bounds(layer: TileMapLayer) -> Rect2:
	var source: TileSetAtlasSource = layer.tile_set.get_source(0) as TileSetAtlasSource
	var region: Rect2i = source.get_tile_texture_region(layer.get_cell_atlas_coords(Vector2i.ZERO))
	var image: Image = source.texture.get_image()
	var min_pixel: Vector2i = region.size
	var max_pixel: Vector2i = Vector2i(-1, -1)
	for y: int in range(region.size.y):
		for x: int in range(region.size.x):
			if image.get_pixel(region.position.x + x, region.position.y + y).a > 0.5:
				min_pixel = Vector2i(mini(min_pixel.x, x), mini(min_pixel.y, y))
				max_pixel = Vector2i(maxi(max_pixel.x, x), maxi(max_pixel.y, y))
	if max_pixel.x < 0:
		push_error("Gorilla resting tile has no visible pixels.")
		return Rect2()
	var tile_offset: Vector2 = (Vector2(layer.tile_set.tile_size) - Vector2(region.size)) * 0.5
	return Rect2(tile_offset + Vector2(min_pixel), Vector2(max_pixel - min_pixel + Vector2i.ONE))


func place_gorillas(positions: Array[Vector2]) -> void:
	_idle_elapsed = 0.0
	for index: int in range(_gorilla_sprites.size()):
		var frame_size: Vector2 = Vector2(_gorilla_sprites[index].tile_set.tile_size)
		_gorilla_sprites[index].position = (positions[index] - frame_size * 0.5).round()
		_set_gorilla_frame(index, 0)
		_gorilla_sprites[index].show()


func start_projectile(player_index: int) -> void:
	if _is_8bit:
		_set_gorilla_frame(1 - player_index, 0)
	_set_gorilla_frame(player_index, 1)
	# Hand centers relative to the pixel-aligned throw frame, mirrored for Player 2.
	var hand := Vector2(-5.5, 0.5) if _is_cga else Vector2(-9.5, -13.5)
	if _is_8bit:
		hand = Vector2(-13, -9)
	if player_index == 1:
		hand.x = -hand.x
	var thrower := _gorilla_sprites[player_index]
	_banana.position = thrower.position + Vector2(thrower.tile_set.tile_size) * 0.5 + hand
	if not _is_8bit:
		_banana.frame = BANANA_ROTATION_FRAMES[0] + (4 if _is_cga and classic_night else 0)
	else:
		_banana.rotation = 0.0
	_banana.show()


func animate_projectile(elapsed: float) -> void:
	if _is_8bit:
		_banana.rotation = float(int(elapsed / banana_frame_duration) % 4) * PI / 2.0
		return
	var step: int = int(elapsed / banana_frame_duration)
	_banana.frame = BANANA_ROTATION_FRAMES[step % BANANA_ROTATION_FRAMES.size()] + (4 if _is_cga and classic_night else 0)


func set_projectile_visible(show_projectile: bool) -> void:
	_banana.visible = show_projectile


func set_sun_reacting(reacting: bool) -> void:
	_sun.set_cell(Vector2i.ZERO, _sun_source, Vector2i(int(reacting), int(classic_night)))


func set_sun_night(night: bool) -> void:
	_sun_source = 1 if _is_8bit and night else 0
	set_sun_reacting(false)


func hide_gorilla(index: int) -> void:
	_gorilla_sprites[index].hide()


func advance_idle(delta: float) -> void:
	if not _is_8bit:
		return
	_idle_elapsed = fposmod(_idle_elapsed + delta, idle_frame_duration * 2.0)
	var frame: int = floori(_idle_elapsed / idle_frame_duration)
	for index: int in range(_gorilla_sprites.size()):
		if _gorilla_sprites[index].visible:
			_set_pose_column(index, frame)


func hit_burst_radius() -> float:
	return 20.0 if _is_cga else 40.0


func start_hit_burst(center: Vector2) -> void:
	_reset_impact()
	_hit_burst.position = center
	_burst_frame = 0
	_hit_burst.show()
	_hit_burst.queue_redraw()


func update_hit_burst(progress: float) -> void:
	var next_frame := floori(progress * 10.0)
	if next_frame >= 10:
		_hit_burst.hide()
	elif next_frame != _burst_frame:
		_burst_frame = next_frame
		_hit_burst.queue_redraw()


func _draw_hit_burst() -> void:
	# Rasterize concentric shells on the native pixel grid of each mode.
	var unit := hit_burst_radius() / 20.0
	var t := _burst_frame / 10.0
	var radius := 3.0 + 17.0 * (1.0 - pow(1.0 - t, 3.0))
	var hollow := maxf(0.0, (t - 0.3) * 32.0)
	var rim := CGA.ink(classic_night) if _is_cga else Color("ff0055")
	var flame := CGA.gorilla(classic_night) if _is_cga else Color("ffff55")
	if _is_8bit:
		rim = Color("f83800")
		flame = Color("f8b800")
	var pixel := Vector2.ONE * unit
	for y: int in range(-20, 20):
		for x: int in range(-20, 20):
			var distance := Vector2(x + 0.5, y + 0.5).length()
			if distance > radius or distance < hollow:
				continue
			var ink := CGA.ink(classic_night) if _is_cga else Color.WHITE
			if distance > radius - 2.0:
				ink = rim
			elif distance > radius - 5.0 or distance < hollow + 2.0:
				ink = flame
			elif t > 0.3:
				ink = rim
			_hit_burst.draw_rect(Rect2(Vector2(x, y) * unit, pixel), ink)
	for ray: int in range(16):
		var direction := Vector2.from_angle(TAU * ray / 16.0)
		var reach := radius + t * (8 + 5 * (ray % 2))
		var tip := direction * reach + Vector2.DOWN * (6.0 * t * t)
		for step: int in range(1 + int(5 * (1.0 - t))):
			var point := (tip - direction * step).round() * unit
			_hit_burst.draw_rect(Rect2(point, pixel * 2), flame if step == 0 else rim)


func _start_impact(center: Vector2) -> void:
	if _is_8bit:
		_impact_elapsed = 0.0
		_impact_sprite.position = center.round()
		_impact_sprite.region_rect = Rect2(96, 48, 32, 32)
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
	_impact_material.set_shader_parameter("explosion_color", CGA.ink(classic_night) if _is_cga else Color8(255, 0, 85))
	_impact_material.set_shader_parameter("background_color", Color.BLACK if _is_cga else Color8(0, 0, 170))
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
				_impact_sprite.region_rect = Rect2(96 + (frame % 2) * 32, 48 + floori(float(frame) / 2.0) * 32, 32, 32)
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
	if not is_instance_valid(_sun):
		return false
	var local_point: Vector2 = _sun.to_local(world_root.to_global(point))
	var frame_size: Vector2 = Vector2(_sun.tile_set.tile_size)
	var pixel_position: Vector2 = local_point
	if pixel_position.x < 0.0 or pixel_position.x >= frame_size.x:
		return false
	if pixel_position.y < 0.0 or pixel_position.y >= frame_size.y:
		return false
	var atlas: TileSetAtlasSource = _sun.tile_set.get_source(_sun.get_cell_source_id(Vector2i.ZERO)) as TileSetAtlasSource
	if atlas == null or atlas.texture == null:
		return false
	if atlas.texture != _sun_image_texture:
		_sun_image_texture = atlas.texture
		_sun_image = atlas.texture.get_image()
	if _sun_image == null or _sun_image.is_empty():
		return false
	var image_position: Vector2 = pixel_position + Vector2(atlas.get_tile_texture_region(_sun.get_cell_atlas_coords(Vector2i.ZERO)).position)
	var pixel: Color = _sun_image.get_pixel(int(image_position.x), int(image_position.y))
	if _is_8bit:
		return pixel.a > 0.5
	if pixel.a <= 0.5 and is_instance_valid(_rays) and _rays.visible:
		var ray_origin := atlas.get_tile_texture_region(Vector2i(2, 0)).position
		pixel = _sun_image.get_pixelv(ray_origin + Vector2i(pixel_position))
	return pixel.a > 0.5 and pixel.is_equal_approx(_sun_color)


func _set_gorilla_frame(index: int, frame: int) -> void:
	var column: int = ATLAS_GORILLA_FRAMES[frame] if _is_8bit else frame
	_set_pose_column(index, column)


func _set_pose_column(index: int, column: int) -> void:
	_gorilla_sprites[index].set_cell(Vector2i.ZERO, 0, Vector2i(column, index + (2 if _is_cga and classic_night else 0)))
	if _is_8bit:
		bandanas[index].set_pose(column)


func _create_visuals() -> void:
	name = "RuntimeGameVisuals"
	world_root.add_child(self)
	_hit_burst = Node2D.new()
	_hit_burst.name = "GorillaHitBurst"
	_hit_burst.z_index = 8
	_hit_burst.draw.connect(_draw_hit_burst)
	_hit_burst.hide()
	add_child(_hit_burst)
	_impact_effect = ColorRect.new()
	_impact_effect.name = "BuildingImpact"
	_impact_effect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_impact_effect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_impact_effect.z_index = 7
	_impact_material = ShaderMaterial.new()
	_impact_material.shader = IMPACT_SHADER
	_impact_effect.material = _impact_material
	_impact_effect.hide()
	add_child(_impact_effect)
	_impact_sprite = Sprite2D.new()
	_impact_sprite.name = "AtlasImpact"
	_impact_sprite.texture = _gorilla_texture if sixteen_bit else ATLAS_8BIT
	_impact_sprite.region_enabled = true
	_impact_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_impact_sprite.z_index = 7
	_impact_sprite.hide()
	add_child(_impact_sprite)
	var mode: String = "8bit" if _is_8bit else ("cga" if _is_cga else "ega")
	var root: String = "res://assets/8bit/tilemaps/" if _is_8bit else "res://assets/gorilla-bas-extract/tilemaps/"
	_sun = TileMapLayer.new()
	_sun.name = "Sun"
	_sun.tile_set = preload("res://assets/16bit/sun.tres") if sixteen_bit else load(root + "sun-" + mode + ".tres") as TileSet
	_sun.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sun_image_texture = null
	_sun_image = null
	_sun.position.x = (roundf(_sun_center_x) if _is_8bit else _sun_center_x) - float(_sun.tile_set.tile_size.x) * 0.5
	# Backdrops end at -6. Building outlines start at 0.
	_sun.z_index = -1
	add_child(_sun)
	if classic_night and not _is_cga:
		# Distinguish the moon from HUD white and facade gray in the final palette pass.
		_sun.self_modulate = Color(1, 1, 0)
	elif not classic_night and not _is_8bit:
		_rays = TileMapLayer.new()
		_rays.name = "SunRays"
		_rays.tile_set = _sun.tile_set
		_rays.set_cell(Vector2i.ZERO, 0, Vector2i(2, 0))
		_sun.add_child(_rays)
	set_sun_reacting(false)
	bandanas.clear()
	_gorilla_sprites.clear()
	_gorilla_rest_bounds.clear()
	for index: int in range(2):
		var gorilla := TileMapLayer.new()
		gorilla.name = "Player%dGorilla" % (index + 1)
		gorilla.tile_set = preload("res://assets/16bit/gorilla.tres") if sixteen_bit else load(root + "gorilla-" + mode + ".tres") as TileSet
		gorilla.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		gorilla.z_index = 4
		add_child(gorilla)
		_gorilla_sprites.append(gorilla)
		if _is_8bit:
			var bandana := Bandana.new()
			bandana.setup(index)
			gorilla.add_child(bandana)
			bandanas.append(bandana)
		_set_gorilla_frame(index, 0)
		_gorilla_rest_bounds.append(_resting_gorilla_bounds(gorilla))
	_banana = Sprite2D.new()
	_banana.name = "BananaProjectile"
	_banana.texture = _banana_texture
	_banana.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if _is_8bit:
		_banana.region_enabled = true
		_banana.region_rect = Rect2(120, 0, 8, 8)
	else:
		_banana.hframes = 4
		_banana.vframes = 2 if _is_cga else 1
	_banana.frame = BANANA_ROTATION_FRAMES[0] + (4 if _is_cga and classic_night else 0)
	_banana.z_index = 6
	_banana.hide()
	add_child(_banana)
	_wind_line = Polygon2D.new()
	_wind_line.name = "WindLine"
	_wind_line.color = CGA.building(classic_night) if _is_cga else Color("#ffff55")
	_wind_line.hide()
	add_child(_wind_line)
	_wind_head = Node2D.new()
	_wind_head.name = "WindArrowHead"
	for index: int in range(4):
		var pixel: Polygon2D = Polygon2D.new()
		pixel.color = _wind_line.color
		_wind_head.add_child(pixel)
	_wind_head.hide()
	add_child(_wind_head)


func _wind_pixel_rect(origin: Vector2, size: Vector2) -> PackedVector2Array:
	return PackedVector2Array([origin, origin + Vector2(size.x, 0.0), origin + size, origin + Vector2(0.0, size.y)])


func _update_wind_visual(wind: int, view_center_x: float = -1.0, building_bottom: float = -1.0, visible_bottom: float = -1.0) -> void:
	if not is_instance_valid(_wind_line):
		return
	if wind == 0:
		_wind_line.hide()
		_wind_head.hide()
		return
	var scale_factor: float = _screen_size.x / 320.0
	# The lowest head cell starts two cells below the shaft and is one cell tall.
	var head_bottom_extent: float = 4.0 * scale_factor
	var center_x: float = _screen_size.x * 0.5 if view_center_x < 0.0 else view_center_x
	var start_y := _screen_size.y - head_bottom_extent
	if visible_bottom >= 0.0:
		start_y = visible_bottom - head_bottom_extent
	elif building_bottom >= 0.0:
		# Keep the full arrowhead one native arrow pixel below the facade baseline.
		start_y = building_bottom + 3.0 * scale_factor
	var start: Vector2 = Vector2(center_x, start_y)
	var direction: float = signf(float(wind))
	var tip: Vector2 = start + Vector2(float(wind * 3) * scale_factor, 0.0)
	# Coordinates identify pixel cells; include both the anchor and tip cells.
	var line_origin: Vector2 = Vector2(minf(start.x, tip.x), start.y)
	_wind_line.polygon = _wind_pixel_rect(line_origin, Vector2(absf(tip.x - start.x) + scale_factor, scale_factor))
	for index: int in range(4):
		var distance: float = float(floori(float(index) / 2.0) + 1)
		var side: float = -1.0 if index % 2 == 0 else 1.0
		var origin: Vector2 = tip + Vector2(-direction * distance, side * distance) * scale_factor
		var pixel: Polygon2D = _wind_head.get_child(index)
		pixel.polygon = _wind_pixel_rect(origin, Vector2.ONE * scale_factor)
	_wind_line.show()
	_wind_head.show()
