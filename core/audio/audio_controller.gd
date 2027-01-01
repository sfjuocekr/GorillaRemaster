class_name AudioController
extends Node

## Plays the music and sounds of the menu and the matches.
## How loud music, effects and the menu are is set once for the whole game, on the
## Music, SFX and UI buses in the Audio panel (default_bus_layout.tres). The volumes
## stored with cues and tracks only even out differences between the recordings.

signal cue_started(source_line: int)

const SILENT := -80.0

@export var cue_set: AudioCueSet
@export var cue_bus: StringName = &"SFX"

class CueEntry:
	var cue: AudioCue
	var player: AudioStreamPlayer

	func _init(p_cue: AudioCue, p_player: AudioStreamPlayer) -> void:
		cue = p_cue
		player = p_player


var _entries: Dictionary[int, CueEntry] = {}
var district_players: Dictionary[String, AudioStreamPlayer] = {}
var music_enabled := true
var sound_enabled := true
# Evens out the track that is playing.
var _track_volume := 0.0
var _district_config: GameAudioConfig


func configure_district(config: GameAudioConfig, bell_pitch: float = 1.0) -> void:
	clear_district()
	_district_config = config
	for id: String in config.district_cues:
		var player := AudioStreamPlayer.new()
		player.name = "DistrictCue_" + id
		player.stream = config.district_cues[id]
		player.bus = &"SFX"
		player.max_polyphony = 32
		player.volume_db = config.cue_volumes_db.get(id, 0.0)
		player.pitch_scale = bell_pitch if id == "bell" else 1.0
		add_child(player)
		district_players[id] = player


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


func play_district_cue(id: String) -> void:
	if sound_enabled and district_players.has(id):
		district_players[id].play()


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


func _load_cues() -> void:
	if cue_set == null:
		push_error("AudioController has no cue set assigned")
		return
	for cue: AudioCue in cue_set.cues:
		if cue == null or cue.stream == null:
			push_error("AudioController cue set contains a missing cue or stream")
			continue
		if _entries.has(cue.source_line):
			push_error("AudioController cue set has duplicate cue %d" % cue.source_line)
			continue
		var player: AudioStreamPlayer = AudioStreamPlayer.new()
		player.name = "Cue%d" % cue.source_line
		player.stream = cue.stream
		player.bus = cue_bus
		player.volume_db = cue.volume_db
		player.max_polyphony = cue.max_polyphony
		add_child(player)
		_entries[cue.source_line] = CueEntry.new(cue, player)


func play_cue(line: int) -> void:
	if not sound_enabled:
		return
	if not _entries.has(line):
		push_error("Unknown gameplay audio cue: %d" % line)
		return
	var entry: CueEntry = _entries[line]
	if entry.cue.restart_on_play:
		entry.player.stop()
	entry.player.play()
	cue_started.emit(line)


func stop_all() -> void:
	for entry: CueEntry in _entries.values():
		entry.player.stop()
	for player: AudioStreamPlayer in district_players.values():
		player.stop()
