class_name ThemeController
extends Node

signal theme_changed(phase: int)

enum TimeOfDay { SUNRISE, DAY, SUNSET, NIGHT }

# Shared theme data. Keep phase values stable for future state replication.
const SKY_PALETTES = TimeOfDayDefaults.SKY_PALETTES
@export var defaults: TimeOfDayDefaults = TimeOfDayDefaults.new()
const WINDOW_BAND := 0

var phase: int = TimeOfDay.DAY


func set_phase(value: int) -> void:
	assert(value >= 0 and value < SKY_PALETTES.size())
	phase = value
	theme_changed.emit(phase)


func sky_palette() -> Array:
	return SKY_PALETTES[phase]


func window_color() -> Color:
	return defaults.window_colors[phase]


func wall_tint() -> Color:
	return defaults.wall_tints[phase]


func sun_tint() -> Color:
	return defaults.sun_tints[phase]
