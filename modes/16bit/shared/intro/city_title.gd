extends Control

## Scrolling skyline behind a 16-bit intro. Each city's intro scene supplies the art,
## either as four whole pictures or as a tile atlas with its layout.

const SIZE := Vector2(854, 480)
const TILE := 32
const ATLAS_COLUMNS := 48

@export_range(0.0, 30.0, 0.1) var scroll_speed := 3.0
## Four layers, from the sky to the foreground.
@export var panorama: Array[Texture2D] = []
@export var atlas: Texture2D
## Script with a LAYERS table: time of day, layer, row, column.
@export var city_layout: Script
## Time of day to show: sunrise, day, sunset or night.
@export_range(0, 3) var light: int = 0
@export var rain := false

var elapsed := 0.0
var _grids: Array = []


func _ready() -> void:
	texture_filter = TEXTURE_FILTER_NEAREST
	if city_layout:
		_grids = city_layout.get_script_constant_map().LAYERS[light]


func restart() -> void:
	elapsed = 0.0
	queue_redraw()


func _process(delta: float) -> void:
	if is_visible_in_tree():
		elapsed += delta
		queue_redraw()


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0, size / SIZE)
	for depth in panorama.size():
		_draw_picture(panorama[depth], depth)
	for depth in mini(4, _grids.size()):
		_draw_tiles(_grids[depth], depth)
	draw_rect(Rect2(Vector2.ZERO, SIZE), Color(.035, .025, .12, .43))
	if rain:
		for i in 135:
			var p := Vector2(fposmod(i * 313 - elapsed * 45, SIZE.x), fposmod(i * 127 + elapsed * 250, SIZE.y))
			draw_line(p, p + Vector2(-2, 10), Color(.58, .9, 1, .43))


func _draw_picture(picture: Texture2D, depth: int) -> void:
	var width: float = picture.get_width()
	var x := -fposmod(elapsed * depth * scroll_speed, width)
	while x < SIZE.x:
		draw_texture(picture, Vector2(roundf(x), 0))
		x += width


func _draw_tiles(grid: Array, depth: int) -> void:
	if grid.is_empty() or grid[0].is_empty():
		return
	var width := float(grid[0].size() * TILE)
	var left := -fposmod(elapsed * depth * scroll_speed, width)
	while left < SIZE.x:
		for y in grid.size():
			for x in grid[y].size():
				var tile: int = grid[y][x]
				var source := Vector2(tile % ATLAS_COLUMNS, floori(float(tile) / ATLAS_COLUMNS)) * TILE
				draw_texture_rect_region(atlas, Rect2(roundi(left) + x * TILE, y * TILE, TILE, TILE), Rect2(source, Vector2(TILE, TILE)))
		left += width
