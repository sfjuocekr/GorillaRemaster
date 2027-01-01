extends Node2D

## Plants, cats and flags on the wide roofs of a living city.

var city: Node2D


func _draw() -> void:
	var rooftops: Array[Vector2i] = city.rooftops
	var generator: BuildingSkylineGenerator = city.generator
	var clock: float = city.clock
	var wind_sign: int = city.wind_sign
	for i in rooftops.size():
		var p := Vector2(rooftops[i])
		if not generator.contains_solid_at(p+Vector2(14,1)):
			continue
		city.draw_planter(self,i,p)
		var pole := p+Vector2(5,-30)
		draw_line(pole,p+Vector2(5,0),Color("212038"),2)
		for j in 10:
			var flutter := roundf(sin(clock*5+j*.51)*1.6) if wind_sign else 0.0
			var offset := Vector2(j*wind_sign,flutter) if wind_sign else Vector2(1,j)
			draw_rect(Rect2(pole+offset,Vector2(2,5)),Color("fa6960") if i%2 else Color("42efbf"))
