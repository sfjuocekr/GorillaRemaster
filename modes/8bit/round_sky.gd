extends ModeEnvironment

## Sky, colors, music and window lights that follow the time of day.

enum TimeOfDay { SUNRISE, DAY, SUNSET, NIGHT }

const SKIES: Array[Texture2D] = [
	preload("res://modes/8bit/art/skies/sunrise.png"),
	preload("res://modes/8bit/art/skies/day.png"),
	preload("res://modes/8bit/art/skies/sunset.png"),
	preload("res://modes/8bit/art/skies/night.png"),
]

## One playlist for each time of day.
@export var playlists: Array[MusicPlaylist] = []

var starting_phase: int
var last_tracks: Dictionary = {}
var theme_rng := RandomNumberGenerator.new()
@onready var theme: ThemeController = $ThemeController


func setup(controller: GameController) -> void:
	super(controller)
	theme_rng.randomize()


func begin_match() -> void:
	starting_phase = theme_rng.randi_range(0, playlists.size() - 1)


func begin_round() -> void:
	theme.set_phase((starting_phase + game.round_number - 1) % playlists.size())
	_apply_phase(game.building_generator, game._visuals)
	game.get_node("../ViewportController").set_background_color(theme.window_color())
	_play_music()


func tick(delta: float) -> void:
	(game.building_generator as ApartmentSkyline).advance_window_lighting(delta)


func handle(event: InputEvent) -> bool:
	if game.phase != game.Phase.AIMING or not toggle_audio(event):
		return false
	game._update_hud()
	return true


func help_lines() -> PackedStringArray:
	return PackedStringArray(["[B] BANDANA    " + audio_help()])


func time_of_day() -> int:
	return theme.phase


func _apply_phase(city: BuildingSkylineGenerator, visuals: GameVisuals) -> void:
	city.building_fills.modulate = theme.wall_tint()
	city.outlines.modulate = theme.wall_tint()
	visuals._sun.self_modulate = theme.sun_tint()
	visuals.set_sun_night(theme.phase == TimeOfDay.NIGHT)
	$Sky.texture = SKIES[theme.phase]


# Avoid repeating the track that last played at this time of day.
func _play_music() -> void:
	var playlist := playlists[theme.phase]
	var choices: Array[AudioStream] = playlist.tracks.duplicate()
	if choices.size() > 1:
		choices.erase(last_tracks.get(theme.phase))
	if choices.is_empty():
		push_error("Music playlist is empty for phase %d" % theme.phase)
		return
	var track: AudioStream = choices[theme_rng.randi_range(0, choices.size() - 1)]
	last_tracks[theme.phase] = track
	var playback_stream: AudioStream = track
	if track is AudioStreamWAV and track.loop_mode != playlist.wav_loop_mode:
		playback_stream = track.duplicate()
		playback_stream.loop_mode = playlist.wav_loop_mode
	elif track is AudioStreamOggVorbis and track.loop != playlist.ogg_loop:
		playback_stream = track.duplicate()
		playback_stream.loop = playlist.ogg_loop
	var music: AudioStreamPlayer = game._audio.get_node("Music")
	music.stream = playback_stream
	music.play()
