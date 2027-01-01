class_name CelestialAppearance
extends Resource

@export var texture: Texture2D
@export var day_normal: Rect2i
@export var day_reacting: Rect2i
@export var night_normal: Rect2i
@export var night_reacting: Rect2i
@export var rays: Rect2i
## Only pixels of this color react to a banana. Transparent lets every opaque pixel react.
@export var solid_color := Color.TRANSPARENT
