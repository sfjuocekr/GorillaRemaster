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
	var kind: int = city.kind
	var phase: int = city.phase
	var clock: float = city.clock
	var drops: bool = city.drops
	var wind_sign: int = city.wind_sign
	var reaction: float = city.reaction
	var generator: BuildingSkylineGenerator = city.generator
	var walkers := self
	var night := phase == 3
	var dim := Color("bdc9eb") if night else Color.WHITE
	for i in 10:
		var p := Vector2(128*i,390+(i%3)*3)
		_stamp(walkers,p-Vector2(32,64),Vector2(kind*64,0),Vector2(64,64),i%2==1,dim)
		var lamp := p + Vector2(92,5)
		var on := night or phase == 0 or (phase == 2 and fposmod(clock,18)>i*.9)
		_stamp(walkers,lamp-Vector2(16,64),Vector2(224 if on else 192,0),Vector2(32,64))
		if on:
			walkers.draw_texture_rect(HALO,Rect2(lamp-Vector2(44,91),Vector2(96,96)),false)
			walkers.draw_texture_rect(HALO,Rect2(lamp-Vector2(35,12),Vector2(72,20)),false)
			if kind == City.GLASS and drops:
				for j in 3:
					var spin := clock*(1.7+j*.3)+i+j*2
					var moth := lamp+Vector2(4+cos(spin)*14,-44+sin(spin*2)*6)
					walkers.draw_rect(Rect2(moth.round(),Vector2(1+int(clock*8+j)%3,2)),Color("fff5be"))
		# Clerks restock produce and newsstands behind the strolling crowd.
		if i%2==0:
			_stamp(walkers,p+Vector2(16,-40),Vector2(0,64+32*(i%3)),Vector2(32,32),true)
			_stamp(walkers,p+Vector2(16,-34),Vector2(352,64),Vector2(32,32))
	for i in SPEEDS.size():
		var speed: int = SPEEDS[i]
		var x := fposmod(90+i*135+clock*speed,1320)-20
		var y := 366+(i*7)%14
		var frame := int(clock*6+i)%4
		var pos := Vector2(x,y)
		_stamp(walkers,pos,Vector2(frame*32,64+(i%4)*32),Vector2(32,32),speed<0,dim)
		if i%3 == 0:
			var side := signi(speed)
			var dog := pos + Vector2(side*27+8,17)
			walkers.draw_line((pos+Vector2(16,20)).round(),(dog+Vector2(8,10)).round(),Color("d4b8a1"),1)
			_stamp(walkers,dog,Vector2(144+16*frame,80),Vector2(16,16),side<0)
		if i%3 == 1:
			_stamp(walkers,Vector2(fposmod(70+i*147-clock*9,1280),397),Vector2(144+16*frame,64),Vector2(16,16),true)
	for i in 3:
		var x := fposmod(clock*(67 if kind==City.EMBER else 26)+i*454,1360)-70
		var y := 420+roundf(sin(clock*2+i))
		if kind == City.EMBER:
			_stamp(walkers,Vector2(x,418),Vector2(288,0),Vector2(32,32))
		else:
			var tile := Vector2(320 if kind==City.GLASS else 384,0)
			_stamp(walkers,Vector2(x,y),tile,Vector2(64,32))
			for j in 6:
				_stamp(walkers,Vector2(x-12+j*8,y+30+(j%3)*3),Vector2(168,120),Vector2(8,8))
			if kind == City.POLAR and drops:
				for puff in 5:
					var age := fposmod(clock*.72+puff*.2,1.0)
					var steam := Vector2(x+29+age*(wind_sign*14-17),y+6-age*22)
					walkers.draw_rect(Rect2(steam.round(),Vector2.ONE*(2+floorf(age*6))),Color(.86,.95,1,.75*(1-age)))
			if reaction>0 and kind==City.POLAR:
				walkers.draw_texture_rect(HALO,Rect2(x,y-8,64,48),false,Color(1,1,1,reaction))
	if kind == City.EMBER and reaction > 0:
		for j in 9:
			var star := Vector2(394+j*16,338+roundf(sin(j*.4)*6))
			if generator.contains_solid_at(star):
				var gold := Color(1,.93,.55,reaction)
				walkers.draw_rect(Rect2(star-Vector2(1,4),Vector2(2,9)),gold)
				walkers.draw_rect(Rect2(star-Vector2(4,1),Vector2(9,2)),gold)
	if drops and reaction>0 and kind!=City.POLAR:
		for j in 22:
			var p := Vector2(397+(j*39)%106,343+int((1-reaction)*47)+j%5)
			_stamp(walkers,p,Vector2(168 if kind==City.GLASS else 160,120),Vector2(8,8))
