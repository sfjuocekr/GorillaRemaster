extends Node2D

# Draw in the 32-pixel pose's local coordinates, independently of collision.
const NAMES := ["OFF", "CHERRY", "OCEAN", "MINT", "GOLD", "VIOLET"]
const COLORS := [
	Color.TRANSPARENT, Color("ff384c"), Color("299cff"),
	Color("22e6ac"), Color("ffbe27"), Color("ba70ff")
]
@export var palette: Resource = preload("res://resources/appearance/bandana_palette.tres")

const GENESIS := [Color.TRANSPARENT, Color("ff3457"), Color("3490ff"), Color("34ceac"), Color("ffce34"), Color("ac74ff")]
const SHADOW := [Color.TRANSPARENT, Color("903434"), Color("005790"), Color("009057"), Color("907400"), Color("743490")]
const HIGHLIGHT := [Color.TRANSPARENT, Color("ffacac"), Color("acceff"), Color("acffce"), Color("ffceac"), Color("ceceff")]
var sixteen_bit := false:
	set(value):
		sixteen_bit = value
		queue_redraw()


func cloth_color() -> Color:
	return GENESIS[style] if sixteen_bit else palette.colors[style]


static var settings_path := "user://bandanas.cfg"

var player: int
var style: int
var short_knot := false
var wind_direction := 0
var _pose := -1


func setup(index: int) -> void:
	player = index
	name = "Bandana"
	var settings := ConfigFile.new()
	settings.load(settings_path)
	var saved: Variant = settings.get_value("players", str(player), player + 1)
	style = saved if saved is int and saved >= 0 and saved < NAMES.size() else player + 1
	scale.x = -1 if player else 1
	set_pose(0)
	queue_redraw()


func load_knot() -> void:
	var settings := ConfigFile.new()
	settings.load(settings_path)
	short_knot = settings.get_value("knots", str(player), false) == true
	queue_redraw()


func toggle_knot() -> void:
	short_knot = not short_knot
	var settings := ConfigFile.new()
	settings.load(settings_path)
	settings.set_value("knots", str(player), short_knot)
	if settings.save(settings_path) != OK:
		push_warning("Knot choice could not be saved.")
	queue_redraw()


func cycle() -> void:
	set_style((style + 1) % NAMES.size())


func set_style(value: int) -> void:
	if value < 0 or value >= NAMES.size():
		return
	style = value
	var settings := ConfigFile.new()
	settings.load(settings_path)
	settings.set_value("players", str(player), style)
	if settings.save(settings_path) != OK:
		push_warning("Bandana choice could not be saved.")
	queue_redraw()


func set_pose(column: int) -> void:
	position = Vector2(32 if player else 0, -2 if column == 1 else 0)
	# Keep the knot's tails above the raised rear fist.
	if column != _pose:
		_pose = column
		queue_redraw()


func _draw() -> void:
	if style == 0:
		return
	var cloth := cloth_color()
	var shade: Color = SHADOW[style] if sixteen_bit else cloth.darkened(0.42)
	var gleam: Color = HIGHLIGHT[style] if sixteen_bit else cloth.lightened(0.58)
	var ink := Color("000034") if sixteen_bit else Color("180f26")
	# Two stepped ribbons, a shaded knot and a stitched forehead wrap.
	var tip := 2 if short_knot or _pose == 2 else (3 if _pose == 1 else 4)
	# If the wind blows towards the face, lift the ribbons above the head.
	var forward := wind_direction == (-1 if player else 1)
	if forward:
		draw_set_transform(Vector2(15,-1),0,Vector2(-1,1))
		tip = 2
	draw_rect(Rect2(0, tip, 5, 2), ink)
	draw_rect(Rect2(1, tip, 3, 1), cloth)
	draw_rect(Rect2(3, tip + 1, 4, 5 - tip), shade)
	draw_rect(Rect2(4, tip + 1, 2, 1), cloth)
	if forward and not short_knot:
		draw_rect(Rect2(-4,2,7,2),cloth)
	elif _pose != 2 and not short_knot:
		draw_rect(Rect2(2, 7, 5, 2), shade)
		draw_rect(Rect2(1, 8, 3, 2), cloth)
	draw_set_transform(Vector2.ZERO)
	draw_rect(Rect2(6, 4, 5, 5), ink)
	draw_rect(Rect2(7, 5, 3, 3), shade)
	draw_rect(Rect2(7, 5, 2, 2), cloth)
	draw_rect(Rect2(9, 3, 14, 4), ink)
	draw_rect(Rect2(10, 4, 13, 3), shade)
	draw_rect(Rect2(10, 4, 13, 2), cloth)
	draw_rect(Rect2(15, 4, 5, 1), gleam)
	draw_rect(Rect2(21, 5, 2, 1), gleam)
