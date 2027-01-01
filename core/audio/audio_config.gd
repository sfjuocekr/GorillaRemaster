class_name GameAudioConfig
extends Resource

## Looping themes and named sounds for a mode with its own scenery.
@export var district_themes: Array[AudioStream] = []
## Evens out how loud each theme and cue is; see tools/measure_loudness.py.
@export var theme_volumes_db: Array[float] = []
## Volume per cue key; keys are AudioKeys.DISTRICT_* values.
@export var cue_volumes_db: Dictionary[StringName, float] = {}
@export var district_loop: bool = true
## District sound per key; keys are AudioKeys.DISTRICT_* values.
@export var district_cues: Dictionary[StringName, AudioStream] = {}
