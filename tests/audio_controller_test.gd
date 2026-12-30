extends SceneTree

var cues: Array[int] = []


func _initialize() -> void:
	call_deferred("_run")


func _record_cue(line: int) -> void:
	cues.append(line)


func _check_selected_set() -> void:
	var cue: AudioCue = AudioCue.new()
	cue.source_line = 42
	cue.stream = load("res://assets/gorilla-bas-extract/audio/play-931.wav")
	cue.max_polyphony = 3
	cue.restart_on_play = false
	var selected: AudioCueSet = AudioCueSet.new()
	selected.cues = [cue]
	var audio: AudioController = AudioController.new()
	audio.cue_set = selected
	root.add_child(audio)
	assert(audio._entries.size() == 1 and audio._entries.has(42), "selected set, cue 42: entry count or lookup")
	assert(audio.get_child_count() == 1, "selected set, cue 42: player count")
	assert(audio._entries[42].player.stream == cue.stream, "selected set, cue 42: stream")
	assert(audio._entries[42].player.max_polyphony == 3, "selected set, cue 42: polyphony")
	audio.cue_started.connect(_record_cue)
	cues.clear()
	audio.play_cue(42)
	assert(cues == [42], "selected set, cue 42: started signal")
	audio.free()


func _run() -> void:
	_check_selected_set()
	var classic: AudioCueSet = load("res://resources/audio/classic_gameplay_cues.tres")
	for mode: String in ["CGA", "EGA", "8bit"]:
		var prototype: Node = load("res://scenes/prototype/prototype_%s.tscn" % mode).instantiate()
		root.add_child(prototype)
		var game: GameController = prototype.get_node("GameController")
		var audio: AudioController = game.get_node("AudioController")
		assert(audio.get_parent() == game, "%s: audio controller parent" % mode)
		assert(audio.cue_set == (load("res://resources/audio/8bit_gameplay_cues.tres") if mode == "8bit" else classic), "%s: cue set" % mode)
		assert(audio._entries.size() == 5 and audio.get_child_count() == (6 if mode == "8bit" else 5), "%s: cue entries or player count (931, 267, 475, 1138, 1141)" % mode)
		assert(game.find_children("*", "AudioStreamPlayer", false, false).is_empty(), "%s: unexpected game audio players (cues 931, 267, 475, 1138, 1141)" % mode)
		for line: int in [931, 267, 475, 1138, 1141]:
			var player: AudioStreamPlayer = audio.get_node("Cue%d" % line)
			assert(player.get_parent() == audio, "%s cue %d: player parent" % [mode, line])
			assert(player.stream == load("res://assets/%s/audio/play-%d.wav" % ["8bit" if mode == "8bit" else "gorilla-bas-extract", line]), "%s cue %d: stream" % [mode, line])
			assert(not player.playing, "%s cue %d: initial playback" % [mode, line])
			assert(player.max_polyphony == (8 if line in [1138, 1141] else 1), "%s cue %d: polyphony" % [mode, line])
			assert(audio._entries[line].cue.restart_on_play == (line not in [1138, 1141]), "%s cue %d: restart behavior" % [mode, line])
		audio.cue_started.connect(_record_cue)
		cues.clear()
		game._fire_shot()
		assert(cues == [931] and audio._entries[931].player.playing, "%s cue 931: shot sequence" % mode)
		game._resolve_miss()
		assert(cues == [931], "%s cue 931: miss sequence" % mode)
		game.start_match()
		cues.clear()
		game._fire_shot()
		var building: Rect2i = game.building_generator.generated_buildings[0]
		game._visuals._banana.position = Vector2(building.position) + Vector2(building.size) * 0.5
		game._projectile_velocity = Vector2.ZERO
		game._advance_projectile(0.001)
		assert(audio._entries[267].player.playing)
		assert(cues == [931, 267], "%s cues 931, 267: building hit sequence" % mode)
		game.start_match()
		cues.clear()
		game._fire_shot()
		var hit_index: int = game._gorilla_at_sample(game._visuals.gorilla_collision_bounds(1).get_center())
		assert(hit_index == 1, "%s cue 475: gorilla hit target" % mode)
		game._resolve_gorilla_hit(hit_index)
		assert(audio._entries[475].player.playing and cues == [931, 475])
		game._process(0.5)
		assert(audio._entries[1138].player.playing)
		assert(cues == [931, 475, 1138], "%s cues 931, 475, 1138: gorilla hit sequence" % mode)
		for step: int in range(7):
			game._process(0.2)
		assert(audio._entries[1141].player.playing)
		assert(cues == [931, 475, 1138, 1141, 1138, 1141, 1138, 1141, 1138, 1141], "%s cues 1138, 1141: celebration sequence" % mode)
		game._process(0.2)
		assert(cues.size() == 10, "%s cues 1138, 1141: celebration count" % mode)
		game.start_match()
		if mode == "8bit":
			assert(audio.get_node("Music").playing, "music continues after match reset")
		for entry: AudioController.CueEntry in audio._entries.values():
			assert(not entry.player.playing, "%s cue %d: playback after match reset" % [mode, entry.cue.source_line])
		prototype.free()
	print("Audio controller checks passed")
	quit()
