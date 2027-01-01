extends "res://modes/16bit/shared/living_city/living_city.gd"

## Cable cars, waterfalls, roof planters, moths around the lamps and flower boats.


func draw_horizon(canvas: Node2D) -> void:
	var x := planes[3].position.x
	canvas.draw_line(Vector2(x,100),Vector2(x+1152,48),Color("143951"),1)
	for i in 3:
		var u := fposmod(clock*24 + i*384,1152)
		stamp(canvas,Vector2(x+u-16,100.0 - roundf(u*.045)),Vector2(256,0),Vector2(32,32))
	if drops:
		for a in range(0,1152,216):
			for i in 11:
				var p := Vector2(x+a+3+(i*7)%12,168+fposmod(clock*62+i*17,122))
				stamp(canvas,p,Vector2(168,120),Vector2(8,8))


func draw_planter(canvas: Node2D, _index: int, at: Vector2) -> void:
	stamp(canvas,at-Vector2(0,24),Vector2(272,64),Vector2(32,32))


func draw_lamp_life(canvas: Node2D, index: int, lamp: Vector2) -> void:
	if not drops:
		return
	for j in 3:
		var spin := clock*(1.7+j*.3)+index+j*2
		var moth := lamp+Vector2(4+cos(spin)*14,-44+sin(spin*2)*6)
		canvas.draw_rect(Rect2(moth.round(),Vector2(1+int(clock*8+j)%3,2)),Color("fff5be"))


func draw_traffic(canvas: Node2D) -> void:
	for i in 3:
		_draw_boat(canvas,i,Vector2(320,0))


func draw_reaction(canvas: Node2D) -> void:
	if drops:
		_draw_bell_shower(canvas,Vector2(168,120))


func draw_bell(canvas: Node2D, bell: Vector2) -> void:
	super(canvas,bell)
	canvas.draw_rect(Rect2(bell+Vector2(-7,7),Vector2(14,8)),bell_color)
	canvas.draw_line(bell+Vector2(6,14),bell+Vector2(16,6),bell_color,3)
