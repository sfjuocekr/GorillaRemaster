extends Control

const Neon := preload("res://modes/16bit/neon_rain/neon_rain.gd")
const City := preload("res://modes/16bit/shared/living_city/living_city.gd")
@export_range(0.0, 30.0, 0.1) var scroll_speed := 3.0

var kind := -1
var elapsed := 0.0
var atlas: Texture2D
var layers: Array


func show_city(index: int) -> void:
	kind = index
	visible = kind >= 0
	elapsed = 0.0
	texture_filter = TEXTURE_FILTER_NEAREST
	if kind == 0:
		layers = [preload("res://modes/16bit/rooftop_rivals/art/sky0.png"),preload("res://modes/16bit/rooftop_rivals/art/cloud0.png"),
			preload("res://modes/16bit/rooftop_rivals/art/town0.png"),preload("res://modes/16bit/rooftop_rivals/art/bridge0.png")]
	elif kind == 1:
		atlas = Neon.SKYLINES[3]
		layers = Neon.Maps.LAYERS[3]
	elif kind >= 2:
		var light := 3 if kind == 4 else 2
		atlas = load("res://modes/16bit/%s/art/%s%d.png" % [["glassgarden", "ember_steps", "polar_harbor"][kind-2],City.SLUGS[kind-2],light])
		layers = City.DATA[kind-2].LAYERS[light]
	queue_redraw()


func _process(delta: float) -> void:
	if is_visible_in_tree():
		elapsed += delta
		queue_redraw()


func _draw() -> void:
	if kind < 0:
		return
	draw_set_transform(Vector2.ZERO,0,size/Vector2(854,480))
	for i in 4:
		if kind == 0:
			var _width: float = layers[i].get_width()
			var x := -fposmod(elapsed * i * scroll_speed, _width)
			while x < 854.0:
				draw_texture(layers[i], Vector2(roundf(x), 0))
				x += _width
			continue
		var grid: Array = layers[i]
		if grid.is_empty() or grid[0].is_empty():
			continue
		var width := float(grid[0].size() * 32)
		var offset := -fposmod(elapsed * i * scroll_speed, width)
		var repeat_x := offset
		while repeat_x < 854.0:
			for y in grid.size():
				for x in grid[y].size():
					var tile: int = grid[y][x]
					draw_texture_rect_region(atlas, Rect2(roundi(repeat_x) + x * 32, y * 32, 32, 32), Rect2(tile % 48 * 32, floori(float(tile) / 48) * 32, 32, 32))
			repeat_x += width
	draw_rect(Rect2(0,0,854,480),Color(.035,.025,.12,.43))
	if kind == 1:
		for i in 135:
			var p := Vector2(fposmod(i*313-elapsed*45,854),fposmod(i*127+elapsed*250,480))
			draw_line(p,p+Vector2(-2,10),Color(.58,.9,1,.43))
