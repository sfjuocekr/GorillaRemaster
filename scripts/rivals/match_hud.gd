extends Node2D

const INK := Color("241e43")
@onready var margins: Node2D = $Margins
@onready var info: Label = $Information
@onready var help: Label = $Help
var last := ["", ""]
var camera_center := Vector2.ZERO
var half_view := Vector2.ZERO
var world_height := 0.0


func _ready() -> void:
	margins.draw.connect(_draw_margins)


func attach_window(window: Control) -> void:
	info.reparent(window, false)
	help.reparent(window, false)


func _exit_tree() -> void:
	if is_instance_valid(info):
		info.queue_free()
	if is_instance_valid(help):
		help.queue_free()


func clear_shots() -> void:
	last = ["", ""]


func record_shot(player: int, angle: float, power: float) -> void:
	last[player] = "LAST    %d°    /    %d POWER" % [angle, power]


func toggle_help() -> void:
	help.visible = not help.visible


func refresh(location: String, tint: Color, aiming: bool, unobscured: bool,
		match_over: bool, replay_available: bool, player: int, motion: bool,
		particles: bool, music: bool, sound: bool, neon: bool, living: bool) -> void:
	info.visible = unobscured
	info.text = location + "    [H] KEYS"
	if aiming and last[player] != "":
		info.text += "\n" + last[player]
	if match_over:
		info.text = "[T] SAME ROOFS  /  [R] RESTART" if replay_available else "[R] RESTART"
	info.add_theme_color_override("font_color", tint)
	if not aiming or not unobscured:
		help.hide()
	help.text = "[S] SEASON    [B] BANDANA    [K] KNOT    [P] MOTION %s\n[F] PARTICLES %s    [M] MUSIC %s    [N] FX %s\nARROWS  AIM / POWER     SPACE  THROW     [E] EXIT" % [
		_on(motion), _on(particles), _on(music), _on(sound)]
	if neon:
		help.text = help.text.replace("SEASON", "TIME").replace("PARTICLES", "WEATHER" if living else "RAIN")


func _on(value: bool) -> String:
	return "ON" if value else "OFF"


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
		margins.draw_rect(Rect2(left, top, half_view.x * 2.0, -top), INK)
	if bottom > world_height:
		margins.draw_rect(Rect2(left, world_height, half_view.x * 2.0, bottom - world_height), INK)
