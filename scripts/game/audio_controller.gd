class_name AudioController
extends Node

signal cue_started(source_line: int)

@export var cue_set: AudioCueSet

class CueEntry:
	var cue: AudioCue
	var player: AudioStreamPlayer

	func _init(p_cue: AudioCue, p_player: AudioStreamPlayer) -> void:
		cue = p_cue
		player = p_player


var _entries: Dictionary[int, CueEntry] = {}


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
		player.max_polyphony = cue.max_polyphony
		add_child(player)
		_entries[cue.source_line] = CueEntry.new(cue, player)


func play_cue(line: int) -> void:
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
