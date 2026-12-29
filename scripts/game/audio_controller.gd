class_name AudioController
extends Node

signal cue_started(source_line: int)

@export var cue_set: AudioCueSet

var _players: Dictionary = {}
var _cues: Dictionary = {}


func _ready() -> void:
	if cue_set == null:
		push_error("AudioController has no cue set assigned")
		return
	for cue: AudioCue in cue_set.cues:
		if cue == null or cue.stream == null:
			push_error("AudioController cue set contains a missing cue or stream")
			continue
		if _players.has(cue.source_line):
			push_error("AudioController cue set has duplicate cue %d" % cue.source_line)
			continue
		var player: AudioStreamPlayer = AudioStreamPlayer.new()
		player.name = "Cue%d" % cue.source_line
		player.stream = cue.stream
		player.max_polyphony = cue.max_polyphony
		add_child(player)
		_players[cue.source_line] = player
		_cues[cue.source_line] = cue


func play_cue(line: int) -> void:
	if not _players.has(line):
		push_error("Unknown gameplay audio cue: %d" % line)
		return
	var player: AudioStreamPlayer = _players[line]
	var cue: AudioCue = _cues[line]
	if cue.restart_on_play:
		player.stop()
	player.play()
	cue_started.emit(line)


func stop_all() -> void:
	for player: AudioStreamPlayer in _players.values():
		player.stop()
