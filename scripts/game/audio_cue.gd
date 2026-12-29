class_name AudioCue
extends Resource

@export var source_line: int
@export var stream: AudioStream
@export_range(1, 32, 1) var max_polyphony: int = 1
@export var restart_on_play: bool = true
