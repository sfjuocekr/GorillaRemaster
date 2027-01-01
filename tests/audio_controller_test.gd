extends SceneTree

var cues: Array[StringName] = []


func _initialize() -> void:
	call_deferred("_run")


func _record_cue(key: StringName) -> void:
	cues.append(key)


func _check_selected_set() -> void:
	var cue: AudioCue = AudioCue.new()
	cue.key = &"test.cue"
	cue.stream = load("res://modes/classic/soundbank/play-931.wav")
	cue.max_polyphony = 3
	cue.restart_on_play = false
	var selected: AudioCueSet = AudioCueSet.new()
	selected.cues = [cue]
	var audio: AudioController = AudioController.new()
	audio.cue_set = selected
	root.add_child(audio)
	assert(audio.cue_keys().size() == 1 and audio.has_cue(&"test.cue"), "selected set, cue test.cue: entry count or lookup")
	assert(audio.get_child_count() == 1, "selected set, cue test.cue: player count")
	assert(audio.get_cue_player(&"test.cue").stream == cue.stream, "selected set, cue test.cue: stream")
	assert(audio.get_cue_player(&"test.cue").max_polyphony == 3, "selected set, cue test.cue: polyphony")
	audio.cue_started.connect(_record_cue)
	cues.clear()
	audio.play_cue(&"test.cue")
	assert(cues == [&"test.cue"], "selected set, cue test.cue: started signal")
	audio.free()


func _check_district_audio() -> void:
	for bus_name: String in ["Music", "SFX", "UI", "Ambience"]:
		var bus_index := AudioServer.get_bus_index(bus_name)
		assert(bus_index >= 0, "missing bus " + bus_name)
		var old_mute := AudioServer.is_bus_mute(bus_index)
		AudioServer.set_bus_mute(bus_index, true)
		assert(AudioServer.is_bus_mute(bus_index), "mute " + bus_name)
		AudioServer.set_bus_mute(bus_index, old_mute)
	var scene: Node = load("res://modes/16bit/rooftop_rivals/prototype_16bit.tscn").instantiate()
	root.add_child(scene)
	var game: GameController = scene.get_node("GameController")
	var district = game.environment
	assert(game._audio.district_players.size() == 5)
	assert(game._audio.get_node("Music").bus == &"Music")
	var player: AudioStreamPlayer = game._audio.district_players[AudioKeys.DISTRICT_BELL]
	assert(player.bus == &"SFX" and player.max_polyphony == 32)
	var player_id := player.get_instance_id()
	for i in 40:
		district.cue(AudioKeys.DISTRICT_BELL)
	assert(game._audio.district_players[AudioKeys.DISTRICT_BELL].get_instance_id() == player_id and player.playing)
	var event := InputEventAction.new()
	event.action = &"sound"
	event.pressed = true
	district.handle(event)
	assert(not game._audio.sound_enabled and not player.playing)
	district.cue(AudioKeys.DISTRICT_BELL)
	assert(not player.playing)
	district.handle(event)
	district.cue(AudioKeys.DISTRICT_BELL)
	assert(player.playing and game._audio.district_players[AudioKeys.DISTRICT_BELL].get_instance_id() == player_id)
	scene.free()
	assert(not is_instance_id_valid(player_id), "district player survived scene teardown")


func _check_shared_lifecycle() -> void:
	var main: Node = load("res://shell/prototype_gorilla_game.tscn").instantiate()
	root.add_child(main)
	var menu = main.get_node("MainMenu")
	var audio: AudioController = main.get_node("AudioController")
	var mode: PackedScene = load("res://modes/16bit/rooftop_rivals/prototype_16bit.tscn")
	var game_scene: Node = mode.instantiate()
	menu._switch_scene(game_scene)
	var game: GameController = game_scene.get_node("GameController")
	assert(game._audio == audio and audio.district_players.size() == 5)
	var bell: AudioStreamPlayer = audio.district_players[AudioKeys.DISTRICT_BELL]
	var bell_id := bell.get_instance_id()
	var count := audio.get_child_count()
	for season in 4:
		game.environment.season = season
		game.environment.load_environment()
		assert(audio.get_node("Music").playing)
		assert((audio.get_node("Music").stream as AudioStreamOggVorbis).loop == game.environment.audio_config.district_loop)
		assert(is_equal_approx(audio.get_node("Music").stream.get_length(), game.environment.audio_config.district_themes[season].get_length()))
		assert(audio.get_child_count() == count and audio.district_players[AudioKeys.DISTRICT_BELL].get_instance_id() == bell_id)
	audio.set_music_enabled(false)
	game.environment.cue(AudioKeys.DISTRICT_BELL)
	assert(bell.playing and not audio.music_enabled)
	audio.set_sound_enabled(false)
	assert(not bell.playing and not audio.sound_enabled)
	for key: StringName in [AudioKeys.DISTRICT_APEX, AudioKeys.DISTRICT_BELL, AudioKeys.DISTRICT_BRICK, AudioKeys.DISTRICT_SNAP, AudioKeys.DISTRICT_VICTORY]:
		audio.play_district_cue(key)
		assert(not audio.district_players[key].playing)
	audio.play_cue(AudioKeys.GAMEPLAY_GORILLA_HIT)
	assert(not audio.get_cue_player(AudioKeys.GAMEPLAY_GORILLA_HIT).playing)
	audio.set_music_enabled(true)
	assert(audio.music_enabled and not audio.sound_enabled)
	game.start_match()
	assert(audio.get_child_count() == count and not audio.sound_enabled and audio.music_enabled)
	menu._restore_menu(game_scene)
	assert(audio.district_players.is_empty() and not is_instance_id_valid(bell_id))
	assert(audio.music_enabled and audio.sound_enabled and audio.get_node("Music").volume_db > -12.0)
	game_scene.free()
	var next_scene: Node = mode.instantiate()
	menu._switch_scene(next_scene)
	assert(audio.district_players.size() == 5 and audio.get_child_count() == count)
	assert(audio.music_enabled and audio.sound_enabled)
	menu._restore_menu(next_scene)
	next_scene.free()
	main.free()


func _press(game: GameController, code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	game._unhandled_input(event)


func _track_volume(sky: ModeEnvironment) -> float:
	var playlist: MusicPlaylist = sky.playlists[sky.theme.phase]
	return playlist.volumes_db[playlist.tracks.find(sky.last_tracks[sky.theme.phase])]


## Levels live on the buses; every recording carries only its own correction.
func _check_levels() -> void:
	for bus: String in ["Music", "SFX", "UI"]:
		var level := AudioServer.get_bus_volume_db(AudioServer.get_bus_index(bus))
		assert(level > -40.0 and level <= 6.0, bus)
	var config: GameAudioConfig = load("res://modes/16bit/shared/audio/district_audio.tres")
	assert(config.theme_volumes_db.size() == config.district_themes.size())
	for key: StringName in config.district_cues:
		assert(config.cue_volumes_db.has(key), String(key))
	var main: Node = load("res://shell/prototype_gorilla_game.tscn").instantiate()
	root.add_child(main)
	var menu: Control = main.get_node("MainMenu")
	var audio: AudioController = main.get_node("AudioController")
	for index in menu._levels.size():
		menu.level.select(index)
		menu.level.item_selected.emit(index)
		var mode: GameMode = menu._levels[index]
		menu._on_view_intro_pressed()
		if mode.intro_theme:
			assert(is_equal_approx(audio.get_node("Music").volume_db, mode.intro_volume_db), mode.label)
		menu._finish_intro()
		var scene: Node = mode.instantiate_match()
		menu._switch_scene(scene)
		for key: StringName in audio.cue_keys():
			assert(is_equal_approx(audio.get_cue_player(key).volume_db, audio.get_cue(key).volume_db), mode.label)
		var sky: ModeEnvironment = scene.get_node("GameController").environment
		if "playlists" in sky:
			for playlist: MusicPlaylist in sky.playlists:
				assert(playlist.volumes_db.size() == playlist.tracks.size(), mode.label)
			assert(is_equal_approx(audio.get_node("Music").volume_db, _track_volume(sky)), mode.label)
		for key: StringName in audio.district_players:
			assert(is_equal_approx(audio.district_players[key].volume_db, config.cue_volumes_db[key]), String(key))
			assert(is_equal_approx(audio.get_node("Music").volume_db, config.theme_volumes_db[sky.season]), mode.label)
		menu._restore_menu(scene)
		scene.free()
	main.free()


func _check_music_configuration() -> void:
	var scene: Node = load("res://modes/8bit/prototype_8bit.tscn").instantiate()
	root.add_child(scene)
	var game: GameController = scene.get_node("GameController")
	var music: AudioStreamPlayer = game._audio.get_node("Music")
	var sky = game.environment
	sky.theme_rng.seed = 1234
	sky.starting_phase = 0
	game.round_number = 1
	sky.last_tracks.clear()
	sky.begin_round()
	var first: AudioStream = sky.last_tracks[0]
	assert(first in sky.playlists[0].tracks)
	assert((music.stream as AudioStreamWAV).loop_mode == AudioStreamWAV.LOOP_FORWARD)
	sky.begin_round()
	assert(sky.last_tracks[0] != first)
	assert(is_equal_approx(music.volume_db, _track_volume(sky)))
	sky.theme_rng.seed = 1234
	sky.last_tracks.clear()
	sky.begin_round()
	assert(sky.last_tracks[0] == first, "seeded playlist choice changed")
	# M and N mute music and effects separately; music returns at its own volume.
	game._audio.cue_started.connect(_record_cue)
	for code: Key in [KEY_M, KEY_N]:
		_press(game, code)
	assert(music.playing and music.volume_db < -50.0 and not game._audio.sound_enabled)
	cues.clear()
	game._fire_shot()
	assert(cues.is_empty(), "muted effects still play")
	_press(game, KEY_M)
	assert(music.volume_db < -50.0, "keys work only while aiming")
	game.start_match()
	assert(music.volume_db < -50.0, "a new round must keep the music off")
	for code: Key in [KEY_M, KEY_N]:
		_press(game, code)
	assert(is_equal_approx(music.volume_db, _track_volume(sky)) and game._audio.sound_enabled)
	cues.clear()
	scene.free()


func _run() -> void:
	_check_levels()
	_check_music_configuration()
	_check_selected_set()
	_check_district_audio()
	_check_shared_lifecycle()
	var classic: AudioCueSet = load("res://modes/classic/shared/audio/classic_gameplay_cues.tres")
	# Each gameplay cue with its sound file number (play-<number>.wav).
	var gameplay_files := [
		[AudioKeys.GAMEPLAY_LAUNCH, 931],
		[AudioKeys.GAMEPLAY_BUILDING_HIT, 267],
		[AudioKeys.GAMEPLAY_GORILLA_HIT, 475],
		[AudioKeys.GAMEPLAY_VICTORY_A, 1138],
		[AudioKeys.GAMEPLAY_VICTORY_B, 1141],
	]
	for mode: String in ["CGA", "EGA", "8bit"]:
		var prototype: Node = load(preload("res://tests/mode_paths.gd").scene(mode)).instantiate()
		root.add_child(prototype)
		var game: GameController = prototype.get_node("GameController")
		var audio: AudioController = game.get_node("AudioController")
		assert(audio.cue_bus == &"SFX" and audio.get_node("Music").bus == &"Music")
		assert(audio.get_parent() == game, "%s: audio controller parent" % mode)
		assert(audio.cue_set == (load("res://modes/8bit/audio/8bit_gameplay_cues.tres") if mode == "8bit" else classic), "%s: cue set" % mode)
		assert(audio.cue_keys().size() == 5 and audio.get_child_count() == 6, "%s: cue entries or player count (launch, building hit, gorilla hit, victory a, victory b)" % mode)
		assert(game.find_children("*", "AudioStreamPlayer", false, false).is_empty(), "%s: unexpected game audio players (launch, building hit, gorilla hit, victory a, victory b)" % mode)
		for pair: Array in gameplay_files:
			var key: StringName = pair[0]
			var number: int = pair[1]
			var player: AudioStreamPlayer = audio.get_cue_player(key)
			assert(player.get_parent() == audio, "%s cue %s: player parent" % [mode, key])
			assert(player.stream == load("res://modes/%s/soundbank/play-%d.wav" % ["8bit" if mode == "8bit" else "classic", number]), "%s cue %s: stream" % [mode, key])
			assert(not player.playing, "%s cue %s: initial playback" % [mode, key])
			assert(player.max_polyphony == (8 if key in [AudioKeys.GAMEPLAY_VICTORY_A, AudioKeys.GAMEPLAY_VICTORY_B] else 1), "%s cue %s: polyphony" % [mode, key])
			assert(audio.get_cue(key).restart_on_play == (key not in [AudioKeys.GAMEPLAY_VICTORY_A, AudioKeys.GAMEPLAY_VICTORY_B]), "%s cue %s: restart behavior" % [mode, key])
		audio.cue_started.connect(_record_cue)
		cues.clear()
		game._fire_shot()
		assert(cues == [AudioKeys.GAMEPLAY_LAUNCH] and audio.get_cue_player(AudioKeys.GAMEPLAY_LAUNCH).playing, "%s cue launch: shot sequence" % mode)
		game._round.resolve_miss()
		assert(cues == [AudioKeys.GAMEPLAY_LAUNCH], "%s cue launch: miss sequence" % mode)
		game.start_match()
		cues.clear()
		game._fire_shot()
		var building: Rect2i = game.building_generator.generated_buildings[0]
		game._visuals._banana.position = Vector2(building.position) + Vector2(building.size) * 0.5
		game._projectile_velocity = Vector2.ZERO
		game._advance_projectile(0.001)
		assert(audio.get_cue_player(AudioKeys.GAMEPLAY_BUILDING_HIT).playing)
		assert(cues == [AudioKeys.GAMEPLAY_LAUNCH, AudioKeys.GAMEPLAY_BUILDING_HIT], "%s cues launch, building hit: building hit sequence" % mode)
		game.start_match()
		cues.clear()
		game._fire_shot()
		var hit_index: int = game._gorilla_at_sample(game._visuals.gorilla_collision_bounds(1).get_center())
		assert(hit_index == 1, "%s cue gorilla hit: gorilla hit target" % mode)
		game._resolve_gorilla_hit(hit_index)
		assert(audio.get_cue_player(AudioKeys.GAMEPLAY_GORILLA_HIT).playing and cues == [AudioKeys.GAMEPLAY_LAUNCH, AudioKeys.GAMEPLAY_GORILLA_HIT])
		game._process(0.5)
		assert(audio.get_cue_player(AudioKeys.GAMEPLAY_VICTORY_A).playing)
		assert(cues == [AudioKeys.GAMEPLAY_LAUNCH, AudioKeys.GAMEPLAY_GORILLA_HIT, AudioKeys.GAMEPLAY_VICTORY_A], "%s cues launch, gorilla hit, victory a: gorilla hit sequence" % mode)
		for step: int in range(7):
			game._process(0.2)
		assert(audio.get_cue_player(AudioKeys.GAMEPLAY_VICTORY_B).playing)
		assert(cues == [AudioKeys.GAMEPLAY_LAUNCH, AudioKeys.GAMEPLAY_GORILLA_HIT, AudioKeys.GAMEPLAY_VICTORY_A, AudioKeys.GAMEPLAY_VICTORY_B, AudioKeys.GAMEPLAY_VICTORY_A, AudioKeys.GAMEPLAY_VICTORY_B, AudioKeys.GAMEPLAY_VICTORY_A, AudioKeys.GAMEPLAY_VICTORY_B, AudioKeys.GAMEPLAY_VICTORY_A, AudioKeys.GAMEPLAY_VICTORY_B], "%s cues victory a, victory b: celebration sequence" % mode)
		game._process(0.2)
		assert(cues.size() == 10, "%s cues victory a, victory b: celebration count" % mode)
		game.start_match()
		if mode == "8bit":
			assert(audio.get_node("Music").playing, "music continues after match reset")
		for key: StringName in audio.cue_keys():
			assert(not audio.get_cue_player(key).playing, "%s cue %s: playback after match reset" % [mode, key])
		prototype.free()
	await create_timer(0.2).timeout
	print("Audio controller checks passed")
	quit()
