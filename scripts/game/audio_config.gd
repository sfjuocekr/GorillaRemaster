class_name GameAudioConfig
extends Resource

@export var phase_playlists: Array[MusicPlaylist] = []
@export var district_themes: Array[AudioStream] = []
@export var district_loop: bool = true
@export var district_cues: Dictionary[String, AudioStream] = {}
@export var menu_themes: Array[AudioStream] = []
@export var classic_menu_cues: AudioCueSet
@export var eight_bit_menu_cues: AudioCueSet
@export var sixteen_bit_menu_cues: AudioCueSet
