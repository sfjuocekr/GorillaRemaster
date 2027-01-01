class_name MusicPlaylist
extends Resource

@export var tracks: Array[AudioStream] = []
@export_enum("Disabled", "Forward", "Ping-pong", "Backward") var wav_loop_mode: int = 2
@export var ogg_loop: bool = true
