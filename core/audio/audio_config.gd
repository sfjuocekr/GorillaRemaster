class_name GameAudioConfig
extends Resource

## Looping themes and named sounds for a mode with its own scenery.
@export var district_themes: Array[AudioStream] = []
@export var district_loop: bool = true
@export var district_cues: Dictionary[String, AudioStream] = {}
