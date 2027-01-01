extends Sprite2D

## A gorilla drawn from one sheet row: resting, then one frame for each raised arm.

const Bandana = preload("res://core/actors/bandana/bandana.gd")

@export var tile_set: TileSet
## Sheet row of player one. Player two uses the row below it.
@export var first_row: int = 0

var atlas_coords := Vector2i.ZERO
var rest_bounds: Rect2
## Only dressed gorillas have one.
var bandana: Bandana
## Gameplay values of the match, for animated gorillas.
var timing := GameplayDefaults.new()
var _authored_origins: Array[Vector2] = []
var _source: TileSetAtlasSource


## Throw markers are authored for player one and mirrored for player two.
func configure(player: int) -> void:
	_source = tile_set.get_source(0) as TileSetAtlasSource
	texture = _source.texture
	atlas_coords.y = first_row + player
	if _authored_origins.is_empty():
		for marker: Marker2D in $ThrowOrigins.get_children():
			_authored_origins.append(marker.position)
	for index in _authored_origins.size():
		var origin := _authored_origins[index]
		if player == 1:
			origin.x = frame_size().x - origin.x
		$ThrowOrigins.get_child(index).position = origin
	set_pose(0)
	rest_bounds = _resting_bounds()


func frame_size() -> Vector2:
	return Vector2(tile_set.tile_size)


func place(center: Vector2) -> void:
	position = (center - frame_size() * 0.5).round()
	set_pose(0)
	show()


func throw_origin() -> Vector2:
	set_pose(1)
	return position + $ThrowOrigins/Throw.position


func show_victory(step: int) -> void:
	set_pose(1 + step % 2)


func set_pose(pose: int) -> void:
	_set_column(pose)


func advance_idle(_delta: float, _duration: float) -> void:
	pass


func collision_bounds() -> Rect2:
	return Rect2(position + rest_bounds.position, rest_bounds.size)


func _set_column(column: int) -> void:
	atlas_coords.x = column
	region_rect = Rect2(_source.get_tile_texture_region(atlas_coords))
	offset = (frame_size() - region_rect.size) * 0.5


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
