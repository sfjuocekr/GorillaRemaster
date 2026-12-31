class_name DayNight
extends TileMapLayer

var _is_8bit := false
var _classic_night := false
var _color: Color
var _source := 0
var _image: Image
var _image_texture: Texture2D


func configure(center_x: float, color: Color, is_cga: bool, is_8bit: bool, classic_night: bool) -> void:
	_is_8bit = is_8bit
	_classic_night = classic_night
	_color = color
	_image = null
	_image_texture = null
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	position.x = (roundf(center_x) if is_8bit else center_x) - float(tile_set.tile_size.x) * 0.5
	z_index = -1
	self_modulate = Color(1, 1, 0) if classic_night and not is_cga else Color.WHITE
	var rays := get_node("SunRays") as TileMapLayer
	rays.tile_set = tile_set
	rays.clear()
	rays.visible = not classic_night and not is_8bit
	if rays.visible:
		rays.set_cell(Vector2i.ZERO, 0, Vector2i(2, 0))
	set_reacting(false)


func set_reacting(reacting: bool) -> void:
	set_cell(Vector2i.ZERO, _source, Vector2i(int(reacting), int(_classic_night)))


func set_night(night: bool) -> void:
	_source = 1 if _is_8bit and night else 0
	set_reacting(false)


func contains_color(global_point: Vector2) -> bool:
	var pixel_position := to_local(global_point)
	var frame_size := Vector2(tile_set.tile_size)
	if pixel_position.x < 0.0 or pixel_position.x >= frame_size.x or pixel_position.y < 0.0 or pixel_position.y >= frame_size.y:
		return false
	var atlas := tile_set.get_source(get_cell_source_id(Vector2i.ZERO)) as TileSetAtlasSource
	if atlas == null or atlas.texture == null:
		return false
	if atlas.texture != _image_texture:
		_image_texture = atlas.texture
		_image = atlas.texture.get_image()
	if _image == null or _image.is_empty():
		return false
	var image_position := Vector2i(pixel_position) + atlas.get_tile_texture_region(get_cell_atlas_coords(Vector2i.ZERO)).position
	var pixel := _image.get_pixelv(image_position)
	if _is_8bit:
		return pixel.a > 0.5
	var rays := get_node("SunRays") as TileMapLayer
	if pixel.a <= 0.5 and rays.visible:
		var ray_origin := atlas.get_tile_texture_region(Vector2i(2, 0)).position
		pixel = _image.get_pixelv(ray_origin + Vector2i(pixel_position))
	return pixel.a > 0.5 and pixel.is_equal_approx(_color)
