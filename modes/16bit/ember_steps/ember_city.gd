extends "res://modes/16bit/shared/living_city/living_city.gd"

## Roof telescopes, scooters, low embers and stars that light up when the bell rings.


func draw_planter(canvas: Node2D, index: int, at: Vector2) -> void:
	if index%3 != 0:
		super(canvas,index,at)
		return
	stamp(canvas,at-Vector2(0,28),Vector2(384,64),Vector2(32,32))
	if AmbientPhase.is_night(phase):
		var aim := at+Vector2(18,-21)
		var ray := Vector2(13,0).rotated(-.8+.4*sin(clock*.5))
		canvas.draw_line(aim,aim+ray,Color("f8ba67"),3)


func draw_traffic(canvas: Node2D) -> void:
	for i in 3:
		var x := fposmod(clock*67+i*454,1360)-70
		stamp(canvas,Vector2(x,418),Vector2(288,0),Vector2(32,32))


func draw_reaction(canvas: Node2D) -> void:
	for j in 9:
		var star := Vector2(394+j*16,338+roundf(sin(j*.4)*6))
		if generator.contains_solid_at(star):
			var gold := Color(1,.93,.55,reaction)
			canvas.draw_rect(Rect2(star-Vector2(1,4),Vector2(2,9)),gold)
			canvas.draw_rect(Rect2(star-Vector2(4,1),Vector2(9,2)),gold)
	if drops:
		_draw_bell_shower(canvas,Vector2(160,120))


func _particle_y(index: int) -> float:
	return 416+sin(index+clock)*26
