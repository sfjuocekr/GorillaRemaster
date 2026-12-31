class_name TimeOfDayDefaults
extends Resource

const SKY_PALETTES := [
	["6844fc", "9878f8", "f8a4c0", "fce0a8", "d8b8f8", "f8d8f8"],
	["0058f8", "0078f8", "3cbcfc", "a4e4fc", "a4e4fc", "fcfcfc"],
	["4428bc", "940084", "e40058", "c84039", "f87858", "f8a4c0"],
	["080e30", "101850", "202870", "4428bc", "6888fc", "b8b8f8"],
]
@export var wall_tints: Array[Color] = [Color("ffccda"), Color.WHITE, Color("ff9878"), Color("787cc0")]
@export var sun_tints: Array[Color] = [Color("ffddcb"), Color.WHITE, Color("ffad77"), Color.WHITE]
@export var window_colors: Array[Color] = [Color("6844fc"), Color("0058f8"), Color("4428bc"), Color("080e30")]
