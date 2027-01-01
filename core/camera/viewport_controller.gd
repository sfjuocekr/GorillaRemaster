extends Node

signal playfield_scaled(top: float, factor: int)
signal background_changed(color: Color)

@export var background: ColorRect
@export var background_color: Color = Color.BLACK
@export var viewport_container: SubViewportContainer
@export var game_viewport: SubViewport


func _ready() -> void:
	if background == null or viewport_container == null or game_viewport == null:
		push_error("ViewportController requires a background, SubViewportContainer, and SubViewport.")
		return
	set_background_color(background_color)
	get_viewport().size_changed.connect(_update_scale)
	_update_scale()


func set_background_color(value: Color) -> void:
	background_color = value
	background.color = value
	background_changed.emit(value)


func _update_scale() -> void:
	var visible_rect: Rect2 = get_viewport().get_visible_rect()
	var available: Vector2 = visible_rect.size
	background.position = visible_rect.position
	background.size = available
	var native_size: Vector2 = Vector2(game_viewport.size)
	var factor: int = maxi(1, int(floor(available.y / native_size.y)))
	viewport_container.size = native_size
	viewport_container.scale = Vector2.ONE * factor
	viewport_container.position = ((available - native_size * factor) * 0.5).floor()
	playfield_scaled.emit(viewport_container.position.y, factor)
