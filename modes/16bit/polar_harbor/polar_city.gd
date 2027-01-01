extends "res://modes/16bit/shared/living_city/living_city.gd"

## Light beams from sunset on, cable cars, steaming ferries and heavy snow.


func draw_horizon(canvas: Node2D) -> void:
	if phase >= 2:
		for a in [154,505,886]:
			var p := Vector2(planes[2].position.x + a,98)
			var slope := sin(clock*.69)*.13
			canvas.draw_colored_polygon(PackedVector2Array([p,p+Vector2(144,144*slope-5),p+Vector2(144,144*slope+8)]),Color(1,.92,.6,.13))
	var x := planes[3].position.x
	for i in 3:
		var u := fposmod(clock*24 + i*384,1152)
		var v := 52.0 + roundf(28*sin(PI*fposmod(u,384)/384))
		stamp(canvas,Vector2(x+u-16,v),Vector2(256,0),Vector2(32,32))


func draw_planter(canvas: Node2D, _index: int, at: Vector2) -> void:
	stamp(canvas,at-Vector2(0,26),Vector2(320,64),Vector2(32,32))


func draw_traffic(canvas: Node2D) -> void:
	for i in 3:
		var at := _draw_boat(canvas,i,Vector2(384,0))
		if drops:
			for puff in 5:
				var age := fposmod(clock*.72+puff*.2,1.0)
				var steam := Vector2(at.x+29+age*(wind_sign*14-17),at.y+6-age*22)
				canvas.draw_rect(Rect2(steam.round(),Vector2.ONE*(2+floorf(age*6))),Color(.86,.95,1,.75*(1-age)))
		# The bell lights up every ferry.
		if reaction > 0:
			canvas.draw_texture_rect(HALO,Rect2(at.x,at.y-8,64,48),false,Color(1,1,1,reaction))


func draw_bell(canvas: Node2D, bell: Vector2) -> void:
	super(canvas,bell)
	canvas.draw_line(bell+Vector2(-11,0),bell+Vector2(-11,18),bell_color,2)
