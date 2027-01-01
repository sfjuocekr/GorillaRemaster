class_name MusicPlaylist
extends Resource

@export var tracks: Array[AudioStream] = []
## Evens out how loud each track is, in the order of the tracks; see tools/measure_loudness.py.
@export var volumes_db: Array[float] = []
@export_enum("Disabled", "Forward", "Ping-pong", "Backward") var wav_loop_mode: int = 2
@export var ogg_loop: bool = true
