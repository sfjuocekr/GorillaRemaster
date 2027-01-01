extends Node2D

## The horizon of a living city: its own far traffic, then a flock of birds.

var city: Node2D


func _draw() -> void:
	city.draw_horizon(self)
	var clock: float = city.clock
	var x: float = city.planes[3].position.x
	for i in 7:
		var bx := fposmod(clock*28+1002-i*17,1120)
		var by: float = 107 + 9*sin(clock+float(i)/3) + abs(i-3)*6
		city.stamp(self,Vector2(x+bx,by),Vector2(144+16*(int(clock*5+i)%4),96),Vector2(16,16))
