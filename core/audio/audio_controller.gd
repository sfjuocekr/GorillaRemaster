class_name AudioController
extends Node

signal cue_started(source_line: int)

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
# Volume to return to when the music is switched back on.
var _music_volume := 0.0
var _district_config: GameAudioConfig


func configure_district(config: GameAudioConfig, bell_pitch: float = 1.0) -> void:
	clear_district()
	_district_config = config
	music_enabled = true
	sound_enabled = true
	$Music.volume_db = -15.0
	for id: String in config.district_cues:
		var player := AudioStreamPlayer.new()
		player.name = "DistrictCue_" + id
		player.stream = config.district_cues[id]
		player.bus = &"SFX"
		player.max_polyphony = 32
		player.volume_db = -5.0
		player.pitch_scale = bell_pitch if id == "bell" else 1.0
		add_child(player)
		district_players[id] = player


func play_district_theme(season: int) -> void:
	var stream := _district_config.district_themes[season].duplicate() as AudioStreamOggVorbis
	stream.loop = _district_config.district_loop
	$Music.stream = stream
	$Music.play()


func set_music_enabled(enabled: bool) -> void:
	if enabled == music_enabled:
		return
	music_enabled = enabled
	if not enabled:
		_music_volume = $Music.volume_db
	$Music.volume_db = _music_volume if enabled else -80.0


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
	music_enabled = true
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
