extends "res://scripts/rivals/neon_rain.gd"

enum City { GLASS, EMBER, POLAR }
const TITLES := ["Glassgarden", "Ember Steps", "Polar Harbor"]
const SLUGS := ["glassgarden","ember","polar"]
const DATA := [
	preload("res://assets/biomes/glassgarden.gd"),
	preload("res://assets/biomes/ember.gd"),
	preload("res://assets/biomes/polar.gd")
]
const RATES := [[0.0,.12,.34,.62],[0.0,.08,.27,.56],[0.0,.05,.19,.51]]
const LIFE := preload("res://assets/biomes/life32.png")
const HALO := preload("res://assets/biomes/glow32.png")
const INTRO := [
	preload("res://assets/biomes/glassgarden.ogg"),
	preload("res://assets/biomes/ember.ogg"),
	preload("res://assets/biomes/polar.ogg")
]
var kind := 0
var wind_sign := 0
var reaction := 0.0
var rooftops: Array[Vector2i] = []
var horizon := Node2D.new()
var rooftop_art := Node2D.new()
var generator: BuildingSkylineGenerator


func _ready() -> void:
	super()
	horizon.z_index = -6
	add_child(horizon)
	horizon.draw.connect(_sky_traffic)
	rooftop_art.z_index = 2
	add_child(rooftop_art)
	rooftop_art.draw.connect(_draw_planters)


func rebuild(time_index: int, city: BuildingSkylineGenerator, mask: ShaderMaterial) -> void:
	generator = city
	rates = RATES[kind]
	phase = time_index
	wind_sign = signi(city.wind)
	reaction = 0.0
	var art := load("res://assets/biomes/%s%d.png" % [SLUGS[kind],phase]) as Texture2D
	_build_layers(city,mask,art,DATA[kind].LAYERS[phase])
	rooftops.clear()
	for rect in city.generated_buildings:
		if rect.size.x >= 110:
			rooftops.append(rect.position + Vector2i(3,0))
	rooftop_art.queue_redraw()


func advance(delta: float, camera_left: float, motion: bool, particles: bool, width: float = 856.0, wind: float = 0.0) -> void:
	super(delta,camera_left,motion,particles,width,wind)
	wind_sign = signi(int(wind))
	reaction = maxf(0,reaction-delta)
	horizon.queue_redraw()
	rooftop_art.queue_redraw()


func _stamp(canvas: Node2D, pos: Vector2, uv: Vector2, size: Vector2, flip := false, tint := Color.WHITE) -> void:
	var cell := size.min(Vector2(32,32))
	var extent := Vector2(-cell.x if flip else cell.x,cell.y)
	for y in range(0,int(size.y),32):
		for x in range(0,int(size.x),32):
			var dest := pos.round()+Vector2(size.x-cell.x-x if flip else x,y)
			canvas.draw_texture_rect_region(LIFE,Rect2(dest,extent),Rect2(uv+Vector2(x,y),cell),tint)


func _sky_traffic() -> void:
	var x := planes[3].position.x
	if kind == City.POLAR:
		for a in [154,505,886]:
			if phase >= 2:
				var p := Vector2(planes[2].position.x + a,98)
				var slope := sin(clock*.69)*.13
				horizon.draw_colored_polygon(PackedVector2Array([p,p+Vector2(144,144*slope-5),p+Vector2(144,144*slope+8)]),Color(1,.92,.6,.13))
	if kind != City.EMBER:
		for i in 3:
			var u := fposmod(clock*24 + i*384,1152)
			var v := 52.0 + roundf(28*sin(PI*fposmod(u,384)/384))
			if kind == City.GLASS:
				v = 100.0 - roundf(u*.045)
				if i == 0:
					horizon.draw_line(Vector2(x,100),Vector2(x+1152,48),Color("143951"),1)
			_stamp(horizon,Vector2(x+u-16,v),Vector2(256,0),Vector2(32,32))
	if kind == City.GLASS and drops:
		for a in range(0,1152,216):
			for i in 11:
				var p := Vector2(x+a+3+(i*7)%12,168+fposmod(clock*62+i*17,122))
				_stamp(horizon,p,Vector2(168,120),Vector2(8,8))
	for i in 7:
		var bx := fposmod(clock*28+1002-i*17,1120)
		var by: float = 107 + 9*sin(clock+float(i)/3) + abs(i-3)*6
		_stamp(horizon,Vector2(x+bx,by),Vector2(144+16*(int(clock*5+i)%4),96),Vector2(16,16))


func _draw_planters() -> void:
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


func _draw_walkers() -> void:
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


func biome_particle_x(index: int) -> float:
	return left+fposmod(index*129.7+weather_drift+sin(index+clock)*4,view_width)


func _draw_rain() -> void:
	for i in (84 if kind == City.POLAR else 46):
		var x := biome_particle_x(i)
		var y := fposmod(i*137.6+clock*(11+i%15),458)
		if kind == City.EMBER:
			y = 416+sin(i+clock)*26
		var cell := [152,160,144][kind] as int
		_stamp(weather,Vector2(x,y),Vector2(cell,120),Vector2(8,8),false,Color(1,1,1,.65))
