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
	assert(audio._players.size() == 1 and audio._players.has(42))
	assert(audio.get_child_count() == 1)
	assert(audio._players[42].stream == cue.stream)
	assert(audio._players[42].max_polyphony == 3)
	audio.cue_started.connect(_record_cue)
	cues.clear()
	audio.play_cue(42)
	assert(cues == [42])
	audio.free()


func _run() -> void:
	_check_selected_set()
	var classic: AudioCueSet = load("res://resources/audio/classic_gameplay_cues.tres")
	for mode: String in ["CGA", "EGA"]:
		var prototype: Node = load("res://scenes/prototype/prototype_%s.tscn" % mode).instantiate()
		root.add_child(prototype)
		var game: GameController = prototype.get_node("GameController")
		var audio: AudioController = game.get_node("AudioController")
		assert(audio.get_parent() == game)
		assert(audio.cue_set == classic)
		assert(audio._players.size() == 5 and audio.get_child_count() == 5)
		assert(game.find_children("*", "AudioStreamPlayer", false, false).is_empty())
		for line: int in [931, 267, 475, 1138, 1141]:
			var player: AudioStreamPlayer = audio.get_node("Cue%d" % line)
			assert(player.get_parent() == audio)
			assert(player.stream == load("res://assets/gorilla-bas-extract/audio/play-%d.wav" % line))
			assert(not player.playing)
			assert(player.max_polyphony == (8 if line in [1138, 1141] else 1))
			assert(audio._cues[line].restart_on_play == (line not in [1138, 1141]))
		audio.cue_started.connect(_record_cue)
		cues.clear()
		game._fire_shot()
		assert(cues == [931])
		game._resolve_miss()
		assert(cues == [931])
		game.start_match()
		cues.clear()
		game._fire_shot()
		var building: Rect2i = game.building_generator.generated_buildings[0]
		game._banana.position = Vector2(building.position) + Vector2(building.size) * 0.5
		game._projectile_velocity = Vector2.ZERO
		game._advance_projectile(0.001)
		assert(cues == [931, 267])
		game.start_match()
		cues.clear()
		game._fire_shot()
		assert(game._collides_with_gorilla(game.gorilla_positions[1]))
		assert(cues == [931, 475, 1138])
		for step: int in range(7):
			game._process(0.2)
		assert(cues == [931, 475, 1138, 1141, 1138, 1141, 1138, 1141, 1138, 1141])
		game._process(0.2)
		assert(cues.size() == 10)
		game.start_match()
		for player: AudioStreamPlayer in audio._players.values():
			assert(not player.playing)
		prototype.free()
	print("Audio controller checks passed")
	quit()
