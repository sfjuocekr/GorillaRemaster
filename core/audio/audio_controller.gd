class_name AudioController
extends Node

## Plays the music and sounds of the menu and the matches.
## How loud music, effects and the menu are is set once for the whole game, on the
## Music, SFX and UI buses in the Audio panel (default_bus_layout.tres). The volumes
## stored with cues and tracks only even out differences between the recordings.
## Cues are addressed by AudioKeys constants (for example AudioKeys.GAMEPLAY_LAUNCH).

signal cue_started(key: StringName)

const SILENT := -80.0

@export var cue_set: AudioCueSet
@export var cue_bus: StringName = &"SFX"

class CueEntry:
	var cue: AudioCue
	var player: AudioStreamPlayer

	func _init(p_cue: AudioCue, p_player: AudioStreamPlayer) -> void:
		cue = p_cue
		player = p_player


var _entries: Dictionary[StringName, CueEntry] = {}
var district_players: Dictionary[StringName, AudioStreamPlayer] = {}
var music_enabled := true
var sound_enabled := true
# Evens out the track that is playing.
var _track_volume := 0.0
var _district_config: GameAudioConfig


## Builds one player per district sound in config. bell_pitch scales AudioKeys.DISTRICT_BELL.
func configure_district(config: GameAudioConfig, bell_pitch: float = 1.0) -> void:
	clear_district()
	_district_config = config
	for key: StringName in config.district_cues:
		var player := AudioStreamPlayer.new()
		player.name = "DistrictCue_" + String(key).replace(".", "_")
		player.stream = config.district_cues[key]
		player.bus = &"SFX"
		player.max_polyphony = 32
		player.volume_db = config.cue_volumes_db.get(key, 0.0)
		player.pitch_scale = bell_pitch if key == AudioKeys.DISTRICT_BELL else 1.0
		add_child(player)
		district_players[key] = player


func play_district_theme(season: int) -> void:
	var stream := _district_config.district_themes[season].duplicate() as AudioStreamOggVorbis
	stream.loop = _district_config.district_loop
	play_music(stream, _district_config.theme_volumes_db[season])


## Starts a track. It stays silent while the music is switched off.
func play_music(stream: AudioStream, volume_db: float = 0.0) -> void:
	_track_volume = volume_db
	$Music.stream = stream
	set_music_enabled(music_enabled)
	$Music.play()


func set_music_enabled(enabled: bool) -> void:
	music_enabled = enabled
	$Music.volume_db = _track_volume if enabled else SILENT


func set_sound_enabled(enabled: bool) -> void:
	sound_enabled = enabled
	if not enabled:
		stop_all()


## Plays a district sound by its AudioKeys.DISTRICT_* key. Unknown keys do nothing.
func play_district_cue(key: StringName) -> void:
	if sound_enabled and district_players.has(key):
		district_players[key].play()


func clear_district() -> void:
	for player: AudioStreamPlayer in district_players.values():
		player.free()
	district_players.clear()
	_district_config = null
	set_music_enabled(true)
	sound_enabled = true


func _ready() -> void:
	_load_cues()


func select_cues(selected: AudioCueSet) -> void:
	if selected == cue_set:
		return
	stop_all()
	for entry: CueEntry in _entries.values():
		entry.player.free()
	_entries.clear()
	cue_set = selected
	_load_cues()


## True when the current cue set holds a playable cue under key.
func has_cue(key: StringName) -> bool:
	return _entries.has(key)


## Returns the stream of the cue under key, or null when the cue is unknown.
func get_cue_stream(key: StringName) -> AudioStream:
	if not _entries.has(key):
		return null
	return _entries[key].player.stream


## Returns the player of the cue under key, or null when the cue is unknown.
func get_cue_player(key: StringName) -> AudioStreamPlayer:
	if not _entries.has(key):
		return null
	return _entries[key].player


## Returns the AudioCue resource (volume, polyphony, restart flag) under key, or null.
func get_cue(key: StringName) -> AudioCue:
	if not _entries.has(key):
		return null
	return _entries[key].cue


## Returns the keys of every loaded cue.
func cue_keys() -> Array[StringName]:
	return _entries.keys()


func _load_cues() -> void:
	if cue_set == null:
		push_error("AudioController has no cue set assigned")
		return
	for cue: AudioCue in cue_set.cues:
		if cue == null or cue.stream == null:
			push_error("AudioController cue set contains a missing cue or stream")
			continue
		if _entries.has(cue.key):
			push_error("AudioController cue set has duplicate cue %s" % cue.key)
			continue
		var player: AudioStreamPlayer = AudioStreamPlayer.new()
		player.name = "Cue_" + String(cue.key).replace(".", "_")
		player.stream = cue.stream
		player.bus = cue_bus
		player.volume_db = cue.volume_db
		player.max_polyphony = cue.max_polyphony
		add_child(player)
		_entries[cue.key] = CueEntry.new(cue, player)


## Plays the cue under key (an AudioKeys.GAMEPLAY_* or MENU_* constant).
func play_cue(key: StringName) -> void:
	if not sound_enabled:
		return
	if not _entries.has(key):
		push_error("Unknown audio cue: %s" % key)
		return
	var entry: CueEntry = _entries[key]
	if entry.cue.restart_on_play:
		entry.player.stop()
	entry.player.play()
	cue_started.emit(key)


func stop_all() -> void:
	for entry: CueEntry in _entries.values():
		entry.player.stop()
	for player: AudioStreamPlayer in district_players.values():
		player.stop()
