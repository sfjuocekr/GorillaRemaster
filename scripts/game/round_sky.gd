extends Node2D

enum TimeOfDay { SUNRISE, DAY, SUNSET, NIGHT }

const SKIES: Array[Texture2D] = [
	preload("res://assets/8bit/skies/sunrise.png"),
	preload("res://assets/8bit/skies/day.png"),
	preload("res://assets/8bit/skies/sunset.png"),
	preload("res://assets/8bit/skies/night.png"),
]

var state: Node


func apply_phase(city: BuildingSkylineGenerator, visuals: GameVisuals) -> void:
	city.building_fills.modulate = state.wall_tint()
	city.outlines.modulate = state.wall_tint()
	visuals._sun.self_modulate = state.sun_tint()
	visuals.set_sun_night(state.phase == TimeOfDay.NIGHT)
	$Sky.texture = SKIES[state.phase]
