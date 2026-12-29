class_name GameVisuals
extends Node2D

const GORILLA_CGA_TEXTURE: Texture2D = preload("res://assets/gorilla-bas-extract/textures/gorilla-cga-sheet.png")
const BANANA_CGA_TEXTURE: Texture2D = preload("res://assets/gorilla-bas-extract/textures/banana-cga-sheet.png")
const SUN_CGA_TEXTURE: Texture2D = preload("res://assets/gorilla-bas-extract/textures/sun-cga-sheet.png")
const GORILLA_EGA_TEXTURE: Texture2D = preload("res://assets/gorilla-bas-extract/textures/gorilla-ega-sheet.png")
const BANANA_EGA_TEXTURE: Texture2D = preload("res://assets/gorilla-bas-extract/textures/banana-ega-sheet.png")
const SUN_EGA_TEXTURE: Texture2D = preload("res://assets/gorilla-bas-extract/textures/sun-ega-sheet.png")
const IMPACT_SHADER: Shader = preload("res://shaders/impact_explosion.gdshader")
const IMPACT_STEP_DURATION: float = 0.05
const SUN_FRAME_SIZE: Vector2 = Vector2(45.0, 37.0)
const BANANA_ROTATION_FRAMES: Array[int] = [0, 1, 3, 2]
const BANANA_FRAME_DURATION: float = 0.1

var _gorilla_texture: Texture2D = GORILLA_EGA_TEXTURE
var _banana_texture: Texture2D = BANANA_EGA_TEXTURE
var _sun_texture: Texture2D = SUN_EGA_TEXTURE
var _gorilla_sprites: Array[Sprite2D] = []
var _banana: Sprite2D
var _impact_effect: ColorRect
var _impact_material: ShaderMaterial
var _impact_elapsed: float = 0.0
var _impact_steps: int = 0
var _sun: Sprite2D
var _sun_image: Image
var _wind_line: Polygon2D
var _wind_head: Node2D
var world_root: Node2D
var _is_cga: bool
var _screen_size: Vector2
var _sun_position: Vector2
var _sun_color: Color


func configure(parent: Node2D, is_cga: bool, screen_size: Vector2, sun_position: Vector2, sun_color: Color) -> void:
	world_root = parent
	_is_cga = is_cga
	_screen_size = screen_size
	_sun_position = sun_position
	_sun_color = sun_color
	_gorilla_texture = GORILLA_CGA_TEXTURE if _is_cga else GORILLA_EGA_TEXTURE
	_banana_texture = BANANA_CGA_TEXTURE if _is_cga else BANANA_EGA_TEXTURE
	_sun_texture = SUN_CGA_TEXTURE if _is_cga else SUN_EGA_TEXTURE
	_create_visuals()


func place_gorillas(positions: Array[Vector2], frame_size: Vector2) -> void:
	for index: int in range(_gorilla_sprites.size()):
		_gorilla_sprites[index].position = positions[index]
		var frame_origin: Vector2 = positions[index] - frame_size * 0.5
		_gorilla_sprites[index].offset = frame_origin.round() - frame_origin
		_set_gorilla_frame(index, 0)
		_gorilla_sprites[index].show()


func start_projectile(position: Vector2, owner: int) -> void:
	_banana.position = position
	_banana.frame = BANANA_ROTATION_FRAMES[0]
	_banana.show()
	_set_gorilla_frame(owner, 2 if owner == 0 else 1)
	if owner == 1:
		_gorilla_sprites[1].flip_h = true


func animate_projectile(elapsed: float) -> void:
	var step: int = int(elapsed / BANANA_FRAME_DURATION)
	_banana.frame = BANANA_ROTATION_FRAMES[step % BANANA_ROTATION_FRAMES.size()]


func set_projectile_visible(visible: bool) -> void:
	_banana.visible = visible


func set_sun_reacting(reacting: bool) -> void:
	_sun.frame = 1 if reacting else 0


func hide_gorilla(index: int) -> void:
	_gorilla_sprites[index].hide()


func _start_impact(center: Vector2) -> void:
	var radius: float = _screen_size.y / 50.0
	var increment: float = 0.41 if _is_cga else 0.5
	_impact_steps = floori(radius / increment) + 1
	_impact_elapsed = 0.0
	_impact_effect.size = Vector2.ONE * (radius * 2.0 + 1.0)
	_impact_effect.position = center.floor() - Vector2.ONE * radius
	_impact_material.set_shader_parameter("radius", radius)
	_impact_material.set_shader_parameter("increment", increment)
	_impact_material.set_shader_parameter("aspect", 5.0 / 6.0 if _is_cga else 35.0 / 48.0)
	_impact_material.set_shader_parameter("explosion_color", Color8(170, 85, 0) if _is_cga else Color8(255, 0, 85))
	_impact_material.set_shader_parameter("background_color", Color.BLACK if _is_cga else Color8(0, 0, 170))
	_impact_material.set_shader_parameter("erased_steps", 0)
	_impact_effect.show()


func _advance_impact(delta: float) -> void:
	if not is_instance_valid(_impact_effect) or not _impact_effect.visible:
		return
	_impact_elapsed += delta
	var steps: int = floori(_impact_elapsed / IMPACT_STEP_DURATION)
	if steps > _impact_steps:
		_reset_impact()
	else:
		_impact_material.set_shader_parameter("erased_steps", steps)


func _reset_impact() -> void:
	if is_instance_valid(_impact_effect):
		_impact_effect.hide()
		_impact_material.set_shader_parameter("erased_steps", 0)
	_impact_elapsed = 0.0
	_impact_steps = 0


func _point_is_sun_color(point: Vector2) -> bool:
	if not is_instance_valid(_sun) or _sun_image == null or _sun_image.is_empty():
		return false
	var local_point: Vector2 = _sun.to_local(world_root.to_global(point))
	var pixel_position: Vector2 = local_point - _sun.offset + SUN_FRAME_SIZE * 0.5
	if pixel_position.x < 0.0 or pixel_position.x >= SUN_FRAME_SIZE.x:
		return false
	if pixel_position.y < 0.0 or pixel_position.y >= SUN_FRAME_SIZE.y:
		return false
	var pixel: Color = _sun_image.get_pixel(int(pixel_position.x), int(pixel_position.y))
	return pixel.a > 0.5 and pixel.is_equal_approx(_sun_color)


func _set_gorilla_frame(index: int, frame: int) -> void:
	_gorilla_sprites[index].frame = frame
	_gorilla_sprites[index].flip_h = index == 0 and (not _is_cga or frame != 0)


func _create_visuals() -> void:
	name = "RuntimeGameVisuals"
	world_root.add_child(self)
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
	_sun = Sprite2D.new()
	_sun.name = "Sun"
	_sun.texture = _sun_texture
	_sun.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sun.offset = Vector2(0.5, 0.5)
	_sun.hframes = 2
	_sun.frame = 0
	_sun_image = _sun_texture.get_image()
	_sun.position = _sun_position
	_sun.z_index = 3
	add_child(_sun)
	_gorilla_sprites.clear()
	for index: int in range(2):
		var gorilla: Sprite2D = Sprite2D.new()
		gorilla.name = "Player%dGorilla" % (index + 1)
		gorilla.texture = _gorilla_texture
		gorilla.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		gorilla.hframes = 3
		gorilla.z_index = 4
		add_child(gorilla)
		_gorilla_sprites.append(gorilla)
		_set_gorilla_frame(index, 0)
	_banana = Sprite2D.new()
	_banana.name = "BananaProjectile"
	_banana.texture = _banana_texture
	_banana.hframes = 4
	_banana.frame = BANANA_ROTATION_FRAMES[0]
	_banana.z_index = 6
	_banana.hide()
	add_child(_banana)
	_wind_line = Polygon2D.new()
	_wind_line.name = "WindLine"
	_wind_line.color = Color("#aa0000") if _is_cga else Color("#ffff55")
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


func _update_wind_visual(wind: int) -> void:
	if not is_instance_valid(_wind_line):
		return
	if wind == 0:
		_wind_line.hide()
		_wind_head.hide()
		return
	var scale_factor: float = _screen_size.x / 320.0
	# The lowest head cell starts two cells below the shaft and is one cell tall.
	var head_bottom_extent: float = 3.0 * scale_factor
	var start: Vector2 = Vector2(_screen_size.x * 0.5, _screen_size.y - head_bottom_extent)
	var direction: float = signf(float(wind))
	var tip: Vector2 = start + Vector2(float(wind * 3) * scale_factor, 0.0)
	# Coordinates identify pixel cells; include both the anchor and tip cells.
	var line_origin: Vector2 = Vector2(minf(start.x, tip.x), start.y)
	_wind_line.polygon = _wind_pixel_rect(line_origin, Vector2(absf(tip.x - start.x) + scale_factor, scale_factor))
	for index: int in range(4):
		var distance: float = float(index / 2 + 1)
		var side: float = -1.0 if index % 2 == 0 else 1.0
		var origin: Vector2 = tip + Vector2(-direction * distance, side * distance) * scale_factor
		var pixel: Polygon2D = _wind_head.get_child(index)
		pixel.polygon = _wind_pixel_rect(origin, Vector2.ONE * scale_factor)
	_wind_line.show()
	_wind_head.show()
