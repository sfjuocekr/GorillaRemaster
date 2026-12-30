class_name ThemeController
extends Node

signal theme_changed(phase: int)

enum TimeOfDay { SUNRISE, DAY, SUNSET, NIGHT }

# Shared theme data. Keep phase values stable for future state replication.
const SKY_PALETTES := [
	["6844fc", "9878f8", "f8a4c0", "fce0a8", "d8b8f8", "f8d8f8"],
	["0058f8", "0078f8", "3cbcfc", "a4e4fc", "a4e4fc", "fcfcfc"],
	["4428bc", "940084", "e40058", "c84039", "f87858", "f8a4c0"],
	["080e30", "101850", "202870", "4428bc", "6888fc", "b8b8f8"],
]
const WALL_TINTS := [Color("ffccda"), Color.WHITE, Color("ff9878"), Color("787cc0")]
const SUN_TINTS := [Color("ffddcb"), Color.WHITE, Color("ffad77"), Color.WHITE]
const WINDOW_BAND := 0

var phase: int = TimeOfDay.DAY


func set_phase(value: int) -> void:
	assert(value >= 0 and value < SKY_PALETTES.size())
	phase = value
	theme_changed.emit(phase)


func sky_palette() -> Array:
	return SKY_PALETTES[phase]


func window_color() -> Color:
	return Color(SKY_PALETTES[phase][WINDOW_BAND])


func wall_tint() -> Color:
	return WALL_TINTS[phase]


func sun_tint() -> Color:
	return SUN_TINTS[phase]
