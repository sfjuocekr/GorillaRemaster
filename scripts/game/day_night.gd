class_name DayNight
extends Sprite2D

@export var appearance: CelestialAppearance
@onready var rays: Sprite2D = $SunRays
var _is_8bit := false
var _classic_night := false
var _color: Color
var _source := 0
var _reacting := false
var _image: Image
var _image_texture: Texture2D


func configure(center_x: float, color: Color, is_8bit: bool, classic_night: bool) -> void:
	_is_8bit = is_8bit
	_classic_night = classic_night
	_color = color
	_image = null
	_image_texture = null
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	position.x = roundf(center_x) if is_8bit else center_x
	z_index = -1
	self_modulate = Color.WHITE
	texture = appearance.texture
	rays.texture = appearance.texture
	rays.region_rect = Rect2(appearance.rays)
	rays.visible = not classic_night and not is_8bit and appearance.rays.has_area()
	set_reacting(false)


func set_reacting(reacting: bool) -> void:
	_reacting = reacting
	var night := _classic_night or (_is_8bit and _source == 1)
	region_rect = Rect2(appearance.night_reacting if reacting else appearance.night_normal) if night else Rect2(appearance.day_reacting if reacting else appearance.day_normal)


func set_night(night: bool) -> void:
	_source = 1 if _is_8bit and night else 0
	set_reacting(false)


func contains_color(global_point: Vector2) -> bool:
	var pixel_position := to_local(global_point) + region_rect.size * 0.5
	if pixel_position.x < 0.0 or pixel_position.x >= region_rect.size.x or pixel_position.y < 0.0 or pixel_position.y >= region_rect.size.y:
		return false
	if texture == null:
		return false
	if texture != _image_texture:
		_image_texture = texture
		_image = texture.get_image()
	if _image == null or _image.is_empty():
		return false
	var pixel := _image.get_pixelv(Vector2i(pixel_position) + Vector2i(region_rect.position))
	if _is_8bit:
		return pixel.a > 0.5
	if pixel.a <= 0.5 and rays.visible:
		pixel = _image.get_pixelv(Vector2i(rays.region_rect.position) + Vector2i(pixel_position))
	return pixel.a > 0.5 and pixel.is_equal_approx(_color)
