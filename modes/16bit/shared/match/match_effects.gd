extends Node2D

const CityScenery := preload("res://modes/16bit/shared/city/city_scenery.gd")
@onready var match_component = get_parent()

func _draw() -> void:
	var bell: Vector2 = match_component.bell
	var bell_hit: bool = match_component.bell_hit
	var chime_time: float = match_component.chime_time
	var trail: Array[Vector2] = match_component.trail
	var particles: bool = match_component.particles
	var motion: bool = match_component.motion
	var burst_time: float = match_component.burst_time
	var burst_pos: Vector2 = match_component.burst_pos
	if not bell_hit:
		match_component.scenery.draw_bell(self, bell)
	elif chime_time < .6:
		draw_arc(bell,8+chime_time*25,0,TAU,20,Color(1,.95,.5,1.0-chime_time/.6),2)
	if not particles:
		return
	for i in trail.size():
		draw_rect(Rect2(trail[i].round(),Vector2(2,2)), Color(1,.86,.27,(i+1)*.065))
	if burst_time < .6 and motion:
		for i in 16:
			var v := Vector2.from_angle(i*2.4)*(40+i%5*21)
			var pos := burst_pos + v*burst_time + Vector2.DOWN*(180*burst_time*burst_time)
			draw_rect(Rect2(pos.round(),Vector2(5,3)),Color("ffbe70") if i%2 else CityScenery.INK)
		if burst_time < .26:
			draw_arc(burst_pos,5+burst_time*145,0,TAU,24,Color(1,.84,.59,1-burst_time/.26),2)
