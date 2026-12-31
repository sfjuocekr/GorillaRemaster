extends Sprite2D

const Bandana = preload("res://scripts/game/bandana.gd")
const ATLAS_POSES := [0, 2, 3, 4]

var tile_set: TileSet
var atlas_coords := Vector2i.ZERO
var rest_bounds: Rect2
var bandana: Bandana
var _authored_origins: Array[Vector2] = []
var _source: TileSetAtlasSource
var clip_column: int:
	set(value):
		_set_column(value)

var _idle_elapsed := 0.0
var _animated := false


func configure(tiles: TileSet, player: int, cga: bool, night: bool, animated: bool) -> void:
	tile_set = tiles
	_source = tiles.get_source(0) as TileSetAtlasSource
	texture = _source.texture
	atlas_coords.y = player + (2 if cga and night else 0)
	_animated = animated
	var hand := Vector2(-5.5, 0.5) if cga else Vector2(-9.5, -13.5)
	bandana = $Bandana
	bandana.visible = animated
	if animated:
		hand = Vector2(-13, -9)
		bandana.setup(player)
	if player == 1:
		hand.x = -hand.x
	if _authored_origins.is_empty():
		for marker: Marker2D in $ThrowOrigins.get_children():
			_authored_origins.append(marker.position)
	for index in _authored_origins.size():
		var marker: Marker2D = $ThrowOrigins.get_child(index)
		marker.position = _authored_origins[index] if animated else frame_size() * 0.5 + hand
		if animated and player == 1:
			marker.position.x = frame_size().x - marker.position.x
	set_pose(0)
	rest_bounds = _resting_bounds()


func frame_size() -> Vector2:
	return Vector2(tile_set.tile_size)


func place(center: Vector2) -> void:
	_idle_elapsed = 0.0
	position = (center - frame_size() * 0.5).round()
	set_pose(0)
	show()


func throw_origin() -> Vector2:
	if _animated:
		_sample_clip("throw", 0.0)
	else:
		set_pose(1)
	var marker: Marker2D = $ThrowOrigins.get_child(atlas_coords.x if _animated else 2)
	return position + marker.position


func show_victory(step: int) -> void:
	if _animated:
		_sample_clip("victory", float(step % 3) * 0.2 + 0.001)
	else:
		set_pose(1 + step % 2)


func set_pose(pose: int) -> void:
	_set_column(ATLAS_POSES[pose] if _animated else pose)


func _set_column(column: int) -> void:
	atlas_coords.x = column
	region_rect = Rect2(_source.get_tile_texture_region(atlas_coords))
	offset = (frame_size() - region_rect.size) * 0.5
	if _animated:
		bandana.set_pose(column)


func advance_idle(delta: float, duration: float) -> void:
	if not _animated:
		return
	_idle_elapsed = fposmod(_idle_elapsed + delta, duration * 2.0)
	if visible:
		_sample_clip("idle", float(floori(_idle_elapsed / duration)) * 0.5 + 0.001)


func collision_bounds() -> Rect2:
	return Rect2(position + rest_bounds.position, rest_bounds.size)


func _resting_bounds() -> Rect2:
	var region := Rect2i(region_rect)
	var image := texture.get_image()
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
	var tile_offset: Vector2 = (Vector2(tile_set.tile_size) - Vector2(region.size)) * 0.5
	return Rect2(tile_offset + Vector2(min_pixel), Vector2(max_pixel - min_pixel + Vector2i.ONE))


func _sample_clip(clip: StringName, time: float) -> void:
	var animation: Animation = $AnimationPlayer.get_animation(clip)
	var key := animation.track_find_key(0, time, Animation.FIND_MODE_NEAREST)
	clip_column = animation.track_get_key_value(0, key)
