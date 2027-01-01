extends Node2D

const WALKERS := preload("res://modes/16bit/neon_rain/art/walkers32.png")
const SPEEDS := [16, -24, 13, -17, -11, 18, -14, 23, 12, -20]
var city: Node2D

func _draw() -> void:
	var clock: float = city.clock
	var walkers := self
	for i in SPEEDS.size():
		var speed: int = SPEEDS[i]
		var x := floorf(fposmod(42+i*131+clock*speed,1320)) - 20
		var y := 357 + (i*7)%12
		var frame := int(clock*6+i)%4
		var tile := Rect2(frame*32,(i%4)*32,32,32)
		var width := 32 if speed > 0 else -32
		walkers.draw_texture_rect_region(WALKERS,Rect2(x,y+31,width,-32),tile,Color(.6,.64,.98,.28))
		walkers.draw_texture_rect_region(WALKERS,Rect2(x,y,width,32),tile)

