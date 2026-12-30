extends Node2D

enum TimeOfDay { SUNRISE, DAY, SUNSET, NIGHT }

var state: Node


func apply_phase(city: BuildingSkylineGenerator, sun: Sprite2D) -> void:
	city.building_fills.modulate = state.wall_tint()
	city.outlines.modulate = state.wall_tint()
	sun.self_modulate = state.sun_tint()
	sun.region_rect = Rect2(0, 176 if state.phase == TimeOfDay.NIGHT else 48, 48, 48)
	queue_redraw()


func _draw() -> void:
	var palette: Array = state.sky_palette()
	var top := 0
	for band: int in range(4):
		var bottom: int = [80, 152, 224, 466][band]
		var ink := Color(palette[band])
		draw_rect(Rect2(0, top, 1280, bottom - top), ink)
		if band > 0:
			var transition := Color(palette[band - 1]).lerp(ink, 0.5)
			draw_rect(Rect2(0, top - 12, 1280, 24), transition)
		top = bottom
	# Keep the yellow wind indicator legible beneath the street.
	draw_rect(Rect2(0, 466, 1280, 14), Color("080e30"))
	var sky_rng := RandomNumberGenerator.new()
	sky_rng.seed = 814
	if state.phase == TimeOfDay.NIGHT:
		for i: int in range(145):
			var point := Vector2(sky_rng.randi_range(1, 1278), sky_rng.randi_range(4, 260))
			draw_rect(Rect2(point, Vector2.ONE * 2), Color(palette[4 + i % 2]))
			if i % 13 == 0:
				draw_rect(Rect2(point - Vector2(2, 0), Vector2(6, 2)), Color.WHITE)
				draw_rect(Rect2(point - Vector2(0, 2), Vector2(2, 6)), Color.WHITE)
		return
	for i: int in range(10):
		var pos := Vector2(i * 132 + sky_rng.randi_range(-24, 24), sky_rng.randi_range(12, 45) * 4)
		var extra := (i * 3 % 5) * 8
		var shade := Color(palette[4])
		var light := Color(palette[5])
		draw_rect(Rect2(pos, Vector2(64 + extra, 4)), shade)
		draw_rect(Rect2(pos + Vector2(12, -4), Vector2(40 + extra, 4)), light)
		draw_rect(Rect2(pos + Vector2(20, -8), Vector2(24 + extra, 4)), light)
		draw_rect(Rect2(pos + Vector2(24 + extra / 2, -12), Vector2(16, 4)), light)
		draw_rect(Rect2(pos + Vector2(68 + extra, 0), Vector2(8, 4)), shade)
