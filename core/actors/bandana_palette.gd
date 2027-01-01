class_name BandanaPalette
extends Resource

@export var colors: Array[Color] = [
	Color.TRANSPARENT, Color("ff384c"), Color("299cff"),
	Color("22e6ac"), Color("ffbe27"), Color("ba70ff")
]
## Hand-picked shades per color. Left empty, they are derived from the colors.
@export var shadows: Array[Color] = []
@export var highlights: Array[Color] = []
@export var ink := Color("180f26")


func shadow(style: int) -> Color:
	return colors[style].darkened(0.42) if shadows.is_empty() else shadows[style]


func highlight(style: int) -> Color:
	return colors[style].lightened(0.58) if highlights.is_empty() else highlights[style]
