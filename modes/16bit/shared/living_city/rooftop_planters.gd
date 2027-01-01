extends Node2D

enum City { GLASS, EMBER, POLAR }
const LIFE := preload("res://modes/16bit/shared/living_city/life32.png")
const HALO := preload("res://modes/16bit/shared/living_city/glow32.png")
const SPEEDS := [16, -24, 13, -17, -11, 18, -14, 23, 12, -20]
var city: Node2D

func _stamp(canvas: Node2D, pos: Vector2, uv: Vector2, size: Vector2, flip := false, tint := Color.WHITE) -> void:
	var cell := size.min(Vector2(32,32))
	var extent := Vector2(-cell.x if flip else cell.x,cell.y)
	for y in range(0,int(size.y),32):
		for x in range(0,int(size.x),32):
			var dest := pos.round()+Vector2(size.x-cell.x-x if flip else float(x),float(y))
			canvas.draw_texture_rect_region(LIFE,Rect2(dest,extent),Rect2(uv+Vector2(x,y),cell),tint)


func _draw() -> void:
	var rooftops: Array[Vector2i] = city.rooftops
	var generator: BuildingSkylineGenerator = city.generator
	var kind: int = city.kind
	var phase: int = city.phase
	var clock: float = city.clock
	var wind_sign: int = city.wind_sign
	var rooftop_art := self
	for i in rooftops.size():
		var p := Vector2(rooftops[i])
		if not generator.contains_solid_at(p+Vector2(14,1)):
			continue
		if kind == City.GLASS:
			_stamp(rooftop_art,p-Vector2(0,24),Vector2(272,64),Vector2(32,32))
		elif kind == City.EMBER and i%3==0:
			_stamp(rooftop_art,p-Vector2(0,28),Vector2(384,64),Vector2(32,32))
		elif kind == City.POLAR:
			_stamp(rooftop_art,p-Vector2(0,26),Vector2(320,64),Vector2(32,32))
		else:
			_stamp(rooftop_art,p-Vector2(-3,15),Vector2(144+16*(int(clock*2)%4),64),Vector2(16,16))
		if phase == 3 and kind == City.EMBER and i%3==0:
			var aim := p+Vector2(18,-21)
			var ray := Vector2(13,0).rotated(-.8+.4*sin(clock*.5))
			rooftop_art.draw_line(aim,aim+ray,Color("f8ba67"),3)
		var pole := p+Vector2(5,-30)
		rooftop_art.draw_line(pole,p+Vector2(5,0),Color("212038"),2)
		for j in 10:
			var flutter := roundf(sin(clock*5+j*.51)*1.6) if wind_sign else 0.0
			var offset := Vector2(j*wind_sign,flutter) if wind_sign else Vector2(1,j)
			rooftop_art.draw_rect(Rect2(pole+offset,Vector2(2,5)),Color("fa6960") if i%2 else Color("42efbf"))
