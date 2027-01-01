extends Node2D

const CityScenery := preload("res://modes/16bit/shared/city/city_scenery.gd")
@onready var margins: Node2D = $Margins
@onready var info: Label = $Information
var last := ["", ""]
var camera_center := Vector2.ZERO
var half_view := Vector2.ZERO
var world_height := 0.0


func _ready() -> void:
	margins.draw.connect(_draw_margins)


func attach_window(window: Control) -> void:
	info.reparent(window, false)


func _exit_tree() -> void:
	if is_instance_valid(info):
		info.queue_free()


func clear_shots() -> void:
	last = ["", ""]


func record_shot(player: int, angle: float, power: float) -> void:
	last[player] = "LAST    %d°    /    %d POWER" % [angle, power]


func refresh(location: String, tint: Color, aiming: bool, unobscured: bool,
		match_over: bool, player: int) -> void:
	info.visible = unobscured and not match_over
	info.text = location + "    [H] KEYS"
	if aiming and last[player] != "":
		info.text += "\n" + last[player]
	info.add_theme_color_override("font_color", tint)


func update_margins(center: Vector2, half: Vector2, height: float) -> void:
	camera_center = center
	half_view = half
	world_height = height
	margins.queue_redraw()


func _draw_margins() -> void:
	var left := camera_center.x - half_view.x
	var top := camera_center.y - half_view.y
	var bottom := camera_center.y + half_view.y
	if top < 0:
		margins.draw_rect(Rect2(left, top, half_view.x * 2.0, -top), CityScenery.INK)
	if bottom > world_height:
		margins.draw_rect(Rect2(left, world_height, half_view.x * 2.0, bottom - world_height), CityScenery.INK)
