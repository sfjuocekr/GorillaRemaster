extends Node2D

## What a 16-bit city shows around a match. Each city's own scene fills in the names
## and labels; its script draws the rest. Scenery never affects play.

const INK := Color("241e43")

## Shown in the HUD before the time of day. Leave empty to show only the phase name.
@export var title := ""
## Names of the four seasons or times of day.
@export var phase_names: Array[String] = []
## What the [S] and [F] keys change here, for the key overview.
@export var season_label := "SEASON"
@export var particles_label := "PARTICLES"
@export_range(0.1, 4.0, 0.01) var bell_pitch := 1.0


## Called once, before the first round. The view holds the match clock and HUD.
func setup(_match_view: Node2D) -> void: pass
func rebuild(_time_index: int, _city: BuildingSkylineGenerator, _mask: ShaderMaterial) -> void: pass
func advance(_delta: float, _camera_left: float, _motion: bool, _particles: bool, _width: float = 856.0, _wind: float = 0.0) -> void: pass
func react_to_impact() -> void: pass
func react_to_bell() -> void: pass


func location(time_index: int) -> String:
	var phase_name := phase_names[time_index]
	return phase_name if title.is_empty() else title.to_upper() + "   /   " + phase_name


## The bell a banana can ring, drawn until it is hit. Called from the canvas's _draw().
func draw_bell(canvas: Node2D, bell: Vector2) -> void:
	canvas.draw_rect(Rect2(bell-Vector2(2,10),Vector2(4,4)),INK)
	canvas.draw_circle(bell,7,INK)
	canvas.draw_circle(bell,5,Color("ffc337"))
	canvas.draw_rect(Rect2(bell+Vector2(-8,3),Vector2(16,3)),INK)
	canvas.draw_rect(Rect2(bell+Vector2(-6,3),Vector2(12,2)),Color("ffeb76"))
	canvas.draw_rect(Rect2(bell+Vector2(-2,6),Vector2(4,2)),INK)
