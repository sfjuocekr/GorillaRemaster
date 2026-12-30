extends Control

const Neon := preload("res://scripts/rivals/neon_rain.gd")
const City := preload("res://scripts/rivals/living_city.gd")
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
		layers = [preload("res://assets/16bit/sky0.png"),preload("res://assets/16bit/cloud0.png"),
			preload("res://assets/16bit/town0.png"),preload("res://assets/16bit/bridge0.png")]
	elif kind == 1:
		atlas = Neon.SKYLINES[3]
		layers = Neon.Maps.LAYERS[3]
	elif kind >= 2:
		var light := 3 if kind == 4 else 2
		atlas = load("res://assets/biomes/%s%d.png" % [City.SLUGS[kind-2],light])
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
		var offset := -roundf(elapsed*i*3)
		if kind == 0:
			draw_texture(layers[i],Vector2(offset,0))
			continue
		var grid: Array = layers[i]
		for y in grid.size():
			for x in grid[y].size():
				var tile: int = grid[y][x]
				draw_texture_rect_region(atlas,Rect2(x*32+offset,y*32,32,32),Rect2(tile%48*32,tile/48*32,32,32))
	draw_rect(Rect2(0,0,854,480),Color(.035,.025,.12,.43))
	if kind == 1:
		for i in 135:
			var p := Vector2(fposmod(i*313-elapsed*45,854),fposmod(i*127+elapsed*250,480))
			draw_line(p,p+Vector2(-2,10),Color(.58,.9,1,.43))
