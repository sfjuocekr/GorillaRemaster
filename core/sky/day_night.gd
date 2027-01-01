class_name DayNight
extends Sprite2D

@export var appearance: CelestialAppearance
@onready var rays: Sprite2D = $SunRays
var _night := false
var _reacting := false
var _image: Image
var _image_texture: Texture2D


func configure(center_x: float) -> void:
	_image = null
	_image_texture = null
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	position.x = center_x
	z_index = -1
	self_modulate = Color.WHITE
	texture = appearance.texture
	rays.texture = appearance.texture
	rays.region_rect = Rect2(appearance.rays)
	rays.visible = appearance.rays.has_area()
	set_reacting(false)


func set_reacting(reacting: bool) -> void:
	_reacting = reacting
	region_rect = Rect2(appearance.night_reacting if reacting else appearance.night_normal) if _night else Rect2(appearance.day_reacting if reacting else appearance.day_normal)


## Switches between day and night art. Prefer set_phase() when you hold an AmbientPhase value.
func set_night(night: bool) -> void:
	_night = night
	set_reacting(false)


## Shows night art for AmbientPhase.Phase.NIGHT and day art for every other phase.
func set_phase(phase: int) -> void:
	set_night(AmbientPhase.is_night(phase))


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
	if appearance.solid_color.a == 0.0:
		return pixel.a > 0.5
	if pixel.a <= 0.5 and rays.visible:
		pixel = _image.get_pixelv(Vector2i(rays.region_rect.position) + Vector2i(pixel_position))
	return pixel.a > 0.5 and pixel.is_equal_approx(appearance.solid_color)
