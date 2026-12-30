extends Node2D

const WALLS := preload("res://assets/16bit/walls.png")
const INK := Color("211e3c")
const LIGHT := Color("ffce88")
const SNOW := Color("e2f6ff")
const TRIM := [Color("ff9775"), Color("7addc7"), Color("f49eaa"), Color("babadc")]
var city: BuildingSkylineGenerator
var season := 0


func rebuild(generator: BuildingSkylineGenerator, district: int) -> void:
	city = generator
	season = district
	for layer in [city.building_fills, city.outlines, city.windows]:
		layer.hide()
	var cutout := ShaderMaterial.new()
	cutout.shader = city.DESTRUCTION_SHADER
	cutout.set_shader_parameter("destruction_mask", city.destruction_texture)
	cutout.set_shader_parameter("mask_size", Vector2(city.destruction_image.get_size()))
	cutout.set_shader_parameter("source_axis_x", Vector2.RIGHT)
	cutout.set_shader_parameter("source_axis_y", Vector2.DOWN)
	material = cutout
	queue_redraw()


func _draw() -> void:
	for i in city.generated_buildings.size():
		var rect := city.generated_buildings[i]
		var family := (i * 3 + season + city.source_color_attributes[i]) % 4
		var trim: Color = TRIM[family]
		var w := rect.size.x
		var h := rect.size.y
		draw_set_transform(rect.position)
		for y in range(0, h, 128):
			for x in range(0, w, 96):
				var size := Vector2(mini(96, w - x), mini(128, h - y))
				draw_texture_rect_region(WALLS, Rect2(Vector2(x,y),size), Rect2(Vector2(family*96,0),size))
		draw_rect(Rect2(0,0,w,10), INK)
		draw_rect(Rect2(0,0,w,3), SNOW if season == 3 else trim)
		draw_rect(Rect2(1,5,w-2,2), trim.darkened(0.35))
		draw_rect(Rect2(w-5,0,5,h), Color("171730b0"))
		draw_rect(Rect2(0,h-14,w,14), INK)
		draw_rect(Rect2(0,h-14,w,2), trim.darkened(0.3))
		for y in range(32,h,64):
			draw_rect(Rect2(0,y,w,2), INK)
		if i % 3 == 0 and w >= 48:
			# Fire escape.
			for y in range(36,h-32,32):
				draw_rect(Rect2(6,y+20,36,4), INK)
				draw_line(Vector2(6,y+10),Vector2(42,y+10),INK,2)
				for x in range(6,43,5):
					draw_rect(Rect2(x,y+10,1,10),INK)
				for x in range(8):
					draw_rect(Rect2(7+x*3,y+22+x*4,7,2),INK)
		elif w >= 46:
			for y in range(28,h-18,64):
				draw_rect(Rect2(6,y,36,4),INK)
				for x in range(8,41,4):
					draw_rect(Rect2(x,y-3,4,4), Color("1f5358"))
					draw_rect(Rect2(x,y-5-(x%3),3,3), [Color("ff9aca"),Color("8bd472"),Color("ff934e"),SNOW][season])
	draw_set_transform(Vector2.ZERO)
