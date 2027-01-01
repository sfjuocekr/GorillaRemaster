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
	var planes: Array[TileMapLayer] = city.planes
	var kind: int = city.kind
	var phase: int = city.phase
	var clock: float = city.clock
	var drops: bool = city.drops
	var horizon := self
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
