class_name WindIndicator
extends Node2D

const CGA := preload("res://scripts/game/config/cga.gd")

@onready var shaft: Polygon2D = $Shaft
@onready var arrow: Node2D = $Arrow
var _screen_size: Vector2


func configure(is_cga: bool, classic_night: bool, screen_size: Vector2) -> void:
	_screen_size = screen_size
	var ink: Color = CGA.building(classic_night) if is_cga else Color("#ffff55")
	shaft.color = ink
	for pixel: Polygon2D in arrow.get_children():
		pixel.color = ink
	hide()


func update_wind(wind: int, view_center_x: float = -1.0, building_bottom: float = -1.0, visible_bottom: float = -1.0) -> void:
	if wind == 0:
		hide()
		return
	var scale_factor: float = _screen_size.x / 320.0
	var head_bottom_extent: float = 4.0 * scale_factor
	var center_x: float = _screen_size.x * 0.5 if view_center_x < 0.0 else view_center_x
	var start_y := _screen_size.y - head_bottom_extent
	if visible_bottom >= 0.0:
		start_y = visible_bottom - head_bottom_extent
	elif building_bottom >= 0.0:
		start_y = building_bottom + 3.0 * scale_factor
	var start := Vector2(center_x, start_y)
	var direction: float = signf(float(wind))
	var tip: Vector2 = start + Vector2(float(wind * 3) * scale_factor, 0.0)
	var line_origin := Vector2(minf(start.x, tip.x), start.y)
	shaft.polygon = _pixel_rect(line_origin, Vector2(absf(tip.x - start.x) + scale_factor, scale_factor))
	for index: int in range(4):
		var distance: float = float(floori(float(index) / 2.0) + 1)
		var side: float = -1.0 if index % 2 == 0 else 1.0
		var origin: Vector2 = tip + Vector2(-direction * distance, side * distance) * scale_factor
		var pixel: Polygon2D = arrow.get_child(index)
		pixel.polygon = _pixel_rect(origin, Vector2.ONE * scale_factor)
	show()


func _pixel_rect(origin: Vector2, size: Vector2) -> PackedVector2Array:
	return PackedVector2Array([origin, origin + Vector2(size.x, 0.0), origin + size, origin + Vector2(0.0, size.y)])
