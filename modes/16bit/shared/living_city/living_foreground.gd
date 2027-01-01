extends Node2D

## Trees, lamps, clerks, walkers with dogs and traffic in the street of a living city.

const SPEEDS := [16, -24, 13, -17, -11, 18, -14, 23, 12, -20]
var city: Node2D


func _draw() -> void:
	var phase: int = city.phase
	var clock: float = city.clock
	var night := AmbientPhase.is_night(phase)
	var dim := Color("bdc9eb") if night else Color.WHITE
	for i in 10:
		var p := Vector2(128*i,390+(i%3)*3)
		city.stamp(self,p-Vector2(32,64),city.tree_tile,Vector2(64,64),i%2==1,dim)
		var lamp := p + Vector2(92,5)
		var on := night or phase == 0 or (phase == 2 and fposmod(clock,18)>i*.9)
		city.stamp(self,lamp-Vector2(16,64),Vector2(224 if on else 192,0),Vector2(32,64))
		if on:
			draw_texture_rect(city.HALO,Rect2(lamp-Vector2(44,91),Vector2(96,96)),false)
			draw_texture_rect(city.HALO,Rect2(lamp-Vector2(35,12),Vector2(72,20)),false)
			city.draw_lamp_life(self,i,lamp)
		# Clerks restock produce and newsstands behind the strolling crowd.
		if i%2==0:
			city.stamp(self,p+Vector2(16,-40),Vector2(0,64+32*(i%3)),Vector2(32,32),true)
			city.stamp(self,p+Vector2(16,-34),Vector2(352,64),Vector2(32,32))
	for i in SPEEDS.size():
		var speed: int = SPEEDS[i]
		var x := fposmod(90+i*135+clock*speed,1320)-20
		var y := 366+(i*7)%14
		var frame := int(clock*6+i)%4
		var pos := Vector2(x,y)
		city.stamp(self,pos,Vector2(frame*32,64+(i%4)*32),Vector2(32,32),speed<0,dim)
		if i%3 == 0:
			var side := signi(speed)
			var dog := pos + Vector2(side*27+8,17)
			draw_line((pos+Vector2(16,20)).round(),(dog+Vector2(8,10)).round(),Color("d4b8a1"),1)
			city.stamp(self,dog,Vector2(144+16*frame,80),Vector2(16,16),side<0)
		if i%3 == 1:
			city.stamp(self,Vector2(fposmod(70+i*147-clock*9,1280),397),Vector2(144+16*frame,64),Vector2(16,16),true)
	city.draw_traffic(self)
	if city.reaction > 0:
		city.draw_reaction(self)
