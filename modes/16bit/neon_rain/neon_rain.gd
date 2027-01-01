extends "res://modes/16bit/shared/city/city_scenery.gd"

## Neon signs above the storefronts and rain falling over the street.

const RAIN := preload("res://modes/16bit/shared/art/rain8.png")
const RAIN_SLANT_PER_WIND := 0.24
var signs: TileMapLayer
var authored_signs: PackedByteArray


func _ready() -> void:
	super()
	signs = get_node("Decoration")
	authored_signs = signs.tile_map_data


func rebuild(time_index: int, city: BuildingSkylineGenerator, mask: ShaderMaterial) -> void:
	super(time_index, city, mask)
	signs.material = mask
	signs.tile_map_data = authored_signs
	_add_signs(city)


func _add_signs(city: BuildingSkylineGenerator) -> void:
	for i in 10:
		# Vertical signs hang above the storefront, fully inside the roofline.
		var sign_x := i*8
		var roof := 0
		for rect in city.generated_buildings:
			if rect.position.x < sign_x*16+32 and rect.end.x > sign_x*16:
				roof = maxi(roof,rect.position.y)
		if roof <= 224:
			for x in 2:
				for y in 6:
					signs.set_cell(Vector2i(sign_x+x,14+y),0,Vector2i(i*4+x,2+y))


func weather_particle_x(index: int, depth: int) -> float:
	return fposmod(index*389+sin(index*7.0)*160+weather_drift*(1.0+depth*.25)-left*.3,view_width + 24.0)


func rain_slant() -> float:
	return weather_wind * RAIN_SLANT_PER_WIND


func _draw_weather() -> void:
	for i in 620:
		var depth := i % 3
		var x := weather_particle_x(i,depth)
		var y := fposmod(i*153.29+clock*(148+depth*62),476)
		var top := Vector2(left+floorf(x)-12,floorf(y)-8)
		weather.draw_line(top,top+Vector2(rain_slant(),7),Color(1,1,1,.19+depth*.09),1.0)
	for i in 96:
		var frame := int(clock*9+i*7)%12
		if frame > 3:
			continue
		var at := Vector2((i*179)%1279,388+(i*29)%70)
		weather.draw_texture_rect_region(RAIN,Rect2(at,Vector2(8,8)),Rect2(24+8*frame,0,8,8),Color(1,1,1,.72))
