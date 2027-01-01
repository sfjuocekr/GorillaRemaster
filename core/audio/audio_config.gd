class_name GameAudioConfig
extends Resource

## Looping themes and named sounds for a mode with its own scenery.
@export var district_themes: Array[AudioStream] = []
## Evens out how loud each theme and cue is; see tools/measure_loudness.py.
@export var theme_volumes_db: Array[float] = []
@export var cue_volumes_db: Dictionary[String, float] = {}
@export var district_loop: bool = true
@export var district_cues: Dictionary[String, AudioStream] = {}
