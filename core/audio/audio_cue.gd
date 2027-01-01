class_name AudioCue
extends Resource

## Name the controller looks the cue up by; see AudioKeys.
@export var key: StringName
@export var stream: AudioStream
## Evens out how loud the recording is; see tools/measure_loudness.py.
@export_range(-24.0, 24.0, 0.5, "suffix:dB") var volume_db: float = 0.0
@export_range(1, 32, 1) var max_polyphony: int = 1
@export var restart_on_play: bool = true
