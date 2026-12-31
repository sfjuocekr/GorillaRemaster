extends Node2D

const EGA := preload("res://scripts/game/config/ega.gd")
const CGA := preload("res://scripts/game/config/cga.gd")
var radius := 40.0
var is_cga := false
var is_8bit := false
var classic_night := false
var frame := 0:
	set(value):
		frame = value
		queue_redraw()


func _draw() -> void:
	# Rasterize concentric shells on the native pixel grid of each mode.
	var t := frame / 10.0
	var _radius := 3.0 + 17.0 * (1.0 - pow(1.0 - t, 3.0))
	var unit := _radius / 20.0
	var hollow := maxf(0.0, (t - 0.3) * 32.0)
	var rim := CGA.ink(classic_night) if is_cga else EGA.impact(classic_night)
	var flame := CGA.gorilla(classic_night) if is_cga else Color("ffff55")
	if is_8bit:
		rim = Color("f83800")
		flame = Color("f8b800")
	var pixel := Vector2.ONE * unit
	for y: int in range(-20, 20):
		for x: int in range(-20, 20):
			var distance := Vector2(x + 0.5, y + 0.5).length()
			if distance > _radius or distance < hollow:
				continue
			var ink := CGA.ink(classic_night) if is_cga else Color.WHITE
			if distance > _radius - 2.0:
				ink = rim
			elif distance > _radius - 5.0 or distance < hollow + 2.0:
				ink = flame
			elif t > 0.3:
				ink = rim
			draw_rect(Rect2(Vector2(x, y) * unit, pixel), ink)
	for ray: int in range(16):
		var direction := Vector2.from_angle(TAU * ray / 16.0)
		var reach := _radius + t * (8 + 5 * (ray % 2))
		var tip := direction * reach + Vector2.DOWN * (6.0 * t * t)
		for step: int in range(1 + int(5 * (1.0 - t))):
			var point := (tip - direction * step).round() * unit
			draw_rect(Rect2(point, pixel * 2), flame if step == 0 else rim)
