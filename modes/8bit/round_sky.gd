extends Node2D

enum TimeOfDay { SUNRISE, DAY, SUNSET, NIGHT }

const SKIES: Array[Texture2D] = [
	preload("res://modes/8bit/art/skies/sunrise.png"),
	preload("res://modes/8bit/art/skies/day.png"),
	preload("res://modes/8bit/art/skies/sunset.png"),
	preload("res://modes/8bit/art/skies/night.png"),
]

var state: Node


func apply_phase(city: BuildingSkylineGenerator, visuals: GameVisuals) -> void:
	city.building_fills.modulate = state.wall_tint()
	city.outlines.modulate = state.wall_tint()
	visuals._sun.self_modulate = state.sun_tint()
	visuals.set_sun_night(state.phase == TimeOfDay.NIGHT)
	$Sky.texture = SKIES[state.phase]
