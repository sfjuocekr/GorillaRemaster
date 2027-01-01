extends GdUnitTestSuite

const Bandana = preload("res://core/actors/bandana/bandana.gd")

var entered_settings: Dictionary = {}
var menu_cues: Array[StringName] = []
# The sound file number behind each menu cue (play-<number>.wav, or beep-572.wav).
const CUE_NUMBERS := {
	AudioKeys.MENU_TITLE: 689,
	AudioKeys.MENU_BEEP: 572,
	AudioKeys.MENU_INTRO_MELODY_1: 638,
	AudioKeys.MENU_INTRO_MELODY_2: 643,
	AudioKeys.MENU_INTRO_MELODY_3: 648,
	AudioKeys.MENU_INTRO_MELODY_4: 653,
	AudioKeys.MENU_INTRO_DANCE_A: 659,
	AudioKeys.MENU_INTRO_DANCE_B: 663,
}

var _window_size: Vector2i


func before_test() -> void:
	_window_size = get_tree().root.size
	# The layout checks below are written for this size.
	get_tree().root.size = Vector2i(1280, 720)


func after_test() -> void:
	get_tree().root.size = _window_size


func _record_cue(key: StringName) -> void:
	menu_cues.append(key)

func _observe(node: Node) -> void:
	if node is GameController:
		call_deferred("_capture_settings", node)


func _capture_settings(node: GameController) -> void:
	if is_instance_valid(node):
		entered_settings = {"one": node.player_one.player_name, "two": node.player_two.player_name, "rounds": node.gameplay_values().round_count, "gravity": node.gameplay_values().gravity}

func _assert_invalid_inputs(menu: Control, field: LineEdit, values: Array[String]) -> void:
	for invalid: String in values:
		field.text = invalid
		menu._on_play_pressed()
		assert(not menu.error_label.text.is_empty() and not menu._launching)

func _key_for_test(code: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	return event

func test_prototype_main_menu() -> void:
	var catalog: GameModeCatalog = load("res://shell/catalog.tres")
	assert(catalog.validation_error().is_empty() and catalog.modes.size() == 10)
	var invalid: GameModeCatalog = catalog.duplicate(true) as GameModeCatalog
	invalid.modes[1].label = invalid.modes[0].label
	assert(not invalid.validation_error().is_empty())
	invalid.modes[1].label = "Distinct"
	invalid.modes[1].scene = null
	assert(not invalid.validation_error().is_empty())
	Bandana.settings_path = "user://menu-test-bandanas-%s.cfg" % OS.get_process_id()
	assert(ResourceLoader.get_resource_uid("res://shell/prototype_gorilla_game.tscn") == ResourceUID.text_to_id(ProjectSettings.get_setting("application/run/main_scene")))
	# The menu itself must expose useful authored content without entering the tree.
	var menu_preview: Control = load("res://shell/prototype_main_menu.tscn").instantiate()
	assert(menu_preview.get_node("Scroll/Center/Form/PlayerOne").text == "Player 1")
	assert(menu_preview.get_node("Scroll/Center/Form/Level").item_count == 10)
	assert(not menu_preview.has_node("IntroPanel"))
	for entry in catalog.modes:
		var intro := entry.intro_scene.instantiate()
		assert(intro.get_node("IntroContent/Stage/Player1Sprite").texture != null)
		assert(not intro.has_node("EgaNightFilter"))
		assert(intro.has_node("CityTitle") == (entry.intro_theme != null))
		intro.free()
	menu_preview.free()
	# The editor and other scene consumers must see the UI before _ready runs.
	var shell: Node = load("res://shell/prototype_gorilla_game.tscn").instantiate()
	var preview := shell.get_node("MainMenu")
	assert(shell.has_node("AudioController/Music"))
	for path: String in ["Scroll/Center/Form/PlayerOne", "Scroll/Center/Form/PlayerTwo", "Scroll/Center/Form/Points", "Scroll/Center/Form/Seed", "Scroll/Center/Form/ViewIntro", "Scroll/Center/Form/Play", "ModalBackdrop/ConfirmationPanel"]:
		assert(preview.has_node(path))
	assert(not preview.has_node("Scroll/Center/Form/Gravity") and not preview.has_node("Scroll/Center/Form/GravityLabel"))
	assert(preview.get_node("Scroll/Center/Form/Level").item_count == 10)
	for row: String in ["PlayerOneAccentRow/Player1Accent", "PlayerTwoAccentRow/Player2Accent"]:
		assert(preview.get_node("Scroll/Center/Form/" + row).item_count == Bandana.NAMES.size())
	shell.free()
	get_tree().node_added.connect(_observe)
	var labels := ["CGA · Day", "CGA · Night", "EGA · Day", "EGA · Night", "8-bit", "16-bit · Rooftop Rivals",
		"16-bit · Neon Rain", "16-bit · Glassgarden", "16-bit · Ember Steps", "16-bit · Polar Harbor"]
	for mode in labels.size():
		var app: Node = load("res://shell/prototype_gorilla_game.tscn").instantiate()
		var menu: Control = app.get_node("MainMenu")
		menu_cues.clear()
		app.get_node("AudioController").cue_started.connect(_record_cue)
		get_tree().root.add_child(app)
		assert(menu_cues == [AudioKeys.MENU_TITLE])
		var gameplay_defaults := preload("res://core/config/gameplay_defaults.gd").new()
		assert(menu.points.text == str(gameplay_defaults.round_count))
		var audio: AudioController = app.get_node("AudioController")
		assert(audio.cue_keys().size() == 8)
		for key: StringName in CUE_NUMBERS:
			var filename := "beep-572.wav" if key == AudioKeys.MENU_BEEP else "play-%d.wav" % CUE_NUMBERS[key]
			assert(audio.get_cue_stream(key) == load("res://modes/classic/soundbank/" + filename))
		get_tree().current_scene = app
		await get_tree().process_frame
		await get_tree().process_frame
		assert(get_tree().root.gui_get_focus_owner() == null)
		var form: VBoxContainer = menu.player_one.get_parent()
		var center_x := form.global_position.x + form.size.x / 2.0
		assert(form.global_position.y >= 0 and form.global_position.y + form.size.y <= 720)
		assert(menu.accent_selectors[0].visible and menu.accent_selectors[1].visible)
		if mode == 4:
			menu.accent_selectors[0].select(4)
			menu.accent_selectors[0].item_selected.emit(4)
		for child: Control in form.get_children():
			assert(absf(child.global_position.x + child.size.x / 2.0 - center_x) < 1.0)
			if child is Label:
				assert(child.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER)
		for field: LineEdit in [menu.player_one, menu.player_two, menu.points]:
			assert(field.alignment == HORIZONTAL_ALIGNMENT_CENTER)
			var width := field.get_theme_font("font").get_string_size("0000000000", HORIZONTAL_ALIGNMENT_LEFT, -1, field.get_theme_font_size("font_size")).x
			var margins := maxf(field.get_theme_stylebox("normal").get_minimum_size().x, field.get_theme_stylebox("focus").get_minimum_size().x)
			assert(field.size.x >= width + margins + 8.0)
		var focus_chain: Array[Control] = [
			menu.player_one, menu.accent_selectors[0], menu.player_two, menu.accent_selectors[1], menu.points,
			menu.level, menu.seed_field, menu.view_intro, menu.play,
		]
		for index: int in range(focus_chain.size() - 1):
			assert(focus_chain[index].find_next_valid_focus() == focus_chain[index + 1])
		var above: Control = form.get_node("PlaySpacerAbove")
		var below: Control = form.get_node("PlaySpacerBelow")
		var footer: Control = form.get_node("ControlsFooter")
		var line_height := menu.get_theme_default_font().get_height(menu.get_theme_default_font_size())
		assert(above.get_index() == menu.view_intro.get_index() + 1)
		assert(menu.play.get_index() == above.get_index() + 1)
		assert(below.get_index() == menu.play.get_index() + 1)
		assert(footer.get_index() == below.get_index() + 1)
		for spacer: Control in [above, below]:
			assert(spacer.focus_mode == Control.FOCUS_NONE)
			assert(is_equal_approx(spacer.custom_minimum_size.y, line_height))
			assert(is_equal_approx(spacer.size.y, line_height))
		assert(menu.seed_field.text.is_valid_int())
		assert(menu.seed_field.text.to_int() >= 0 and menu.seed_field.text.to_int() <= 2147483646)
		assert(form.get_node("ControlsFooter").text.contains("R RESTART / E EXIT"))
		menu.player_one.grab_focus()
		var intro_key := InputEventKey.new()
		intro_key.pressed = true
		intro_key.keycode = KEY_V
		menu._unhandled_key_input(intro_key)
		assert(menu._intro_step == -1)
		menu.level.select(mode)
		menu.level.item_selected.emit(mode)
		if mode >= 4:
			# The 16-bit cities play their own theme instead of the title cue.
			assert(menu_cues == ([AudioKeys.MENU_TITLE, AudioKeys.MENU_TITLE] if mode == 4 else [AudioKeys.MENU_TITLE]))
			var expected_count := 8 if mode == 4 else 2
			assert(audio.cue_keys().size() == expected_count and audio.get_child_count() == expected_count + 1)
			assert(audio.get_cue_player(AudioKeys.MENU_TITLE).playing == (mode == 4))
			assert(audio.get_node("Music").playing == (mode >= 5))
			for key: StringName in audio.cue_keys():
				var era := "16bit" if mode >= 5 else "8bit"
				assert(audio.get_cue_stream(key).resource_path == "res://modes/%s/soundbank/play-%d.wav" % [era, CUE_NUMBERS[key]])
			if mode == 5:
				for choice in [4, 5, 6, 5]:
					menu.level.select(choice)
					menu.level.item_selected.emit(choice)
					var era := "8bit" if choice == 4 else "16bit"
					assert(audio.get_cue_stream(AudioKeys.MENU_TITLE).resource_path == "res://modes/%s/soundbank/play-689.wav" % era)
				assert(menu_cues == [AudioKeys.MENU_TITLE, AudioKeys.MENU_TITLE])
			menu.points.text = "0"
			menu._on_play_pressed()
			assert(menu_cues.back() == AudioKeys.MENU_BEEP and audio.get_cue_player(AudioKeys.MENU_BEEP).playing)
			menu.points.text = "3"
		menu.level.grab_focus()
		menu._unhandled_key_input(intro_key)
		assert(menu._intro_panel.visible and menu._intro_step == 0)
		var heading: Label = menu._intro_panel.get_node("IntroContent/IntroHeading")
		assert(heading.has_theme_font_override("font") == (mode < 2 or mode == 3))
		if mode < 2:
			var cga_font := heading.get_theme_font("font") as SystemFont
			assert(cga_font.antialiasing == TextServer.FONT_ANTIALIASING_NONE)
			assert(cga_font.subpixel_positioning == TextServer.SUBPIXEL_POSITIONING_DISABLED and not cga_font.generate_mipmaps)
		var expected_texture: Texture2D = load(["res://modes/classic/cga/art/gorilla-cga-sheet.png", "res://modes/classic/ega/art/gorilla-ega-sheet.png", "res://modes/8bit/art/nes-atlas.svg", "res://modes/16bit/shared/art/rivals.png", "res://modes/16bit/shared/art/rivals.png"][min(mode / 2, 1) if mode < 4 else min(mode - 2, 3)])
		for player: int in range(2):
			var sprite: Sprite2D = menu._intro_sprites[player]
			assert(sprite.texture == expected_texture)
			assert(sprite.region_enabled == (mode >= 4))
			if mode >= 4:
				assert(sprite.region_rect == Rect2(0, 112 + player * 32, 32, 32))
		assert(not menu._intro_sprites[0].flip_h)
		assert(not menu._intro_sprites[1].flip_h)
		if mode < 4:
			assert(menu._intro_sprites[0].frame_coords == Vector2i(0, 2 if mode in [1, 3] else 0) and menu._intro_sprites[1].frame_coords == Vector2i(0, 3 if mode in [1, 3] else 1))
		assert(not audio.get_cue_player(AudioKeys.MENU_TITLE).playing)
		menu_cues.clear()
		menu._process(menu._intro_remaining - 0.1)
		assert(menu_cues.is_empty())
		menu._process(0.11)
		assert(menu_cues == ([AudioKeys.MENU_INTRO_MELODY_1] if mode < 5 else []))
		for index: int in range(12):
			for player: int in range(2):
				var sprite: Sprite2D = menu._intro_sprites[player]
				var frame: int = 1 + index % 2 if player == 0 else 2 - index % 2
				assert(not sprite.flip_h)
				if mode >= 4:
					assert(sprite.region_rect == Rect2([0, 2, 3][frame] * 32, 112 + player * 32, 32, 32))
				else:
					assert(sprite.frame_coords == Vector2i(frame, player + (2 if mode in [1, 3] else 0)))
			var key: StringName = menu.INTRO_LINES[index]
			var rest: float = 0.3 if index < 4 else 0.1
			var remaining: float = menu._intro_remaining
			if mode < 5:
				assert(remaining > audio.get_cue_stream(key).get_length() + rest - 0.02)
			menu._process(remaining + 0.001)
		assert(menu_cues == (menu.INTRO_LINES if mode < 5 else []))
		assert(not menu._intro_panel.visible and menu._intro_step == -1)
		assert(menu.view_intro.has_focus())
		if mode == 0:
			menu.level.select(2)
			menu._on_view_intro_pressed()
			heading = menu._intro_panel.get_node("IntroContent/IntroHeading")
			assert(not heading.has_theme_font_override("font"))
			assert(heading.get_theme_font_size("font_size") == 16)
			assert(heading.get_theme_constant("outline_size") == 0)
			menu._process(1000.0)
		if mode >= 4:
			menu.level.select(0)
			menu.level.item_selected.emit(0)
			assert(audio.cue_set.resource_path == "res://modes/classic/shared/audio/classic_menu_cues.tres")
			menu._on_view_intro_pressed()
			for sprite: Sprite2D in menu._intro_sprites:
				assert(not sprite.region_enabled and sprite.hframes == 3 and sprite.frame_coords == Vector2i(0, menu._intro_sprites.find(sprite)) and not sprite.flip_h)
			menu._process(1000.0)
			assert(not menu._intro_panel.visible)
		menu.level.select(0)
		menu.level.grab_focus()
		var exit_key := InputEventKey.new()
		exit_key.pressed = true
		exit_key.keycode = KEY_E
		menu._unhandled_key_input(exit_key)
		assert(menu.confirmation_panel.is_visible_in_tree())
		assert(menu.confirmation_panel.color == Color.BLACK)
		assert(menu.confirmation_panel.size.is_equal_approx(menu.size))
		assert(menu.confirmation_panel.get_child(0).text == "Exit Game?\nY / N")
		menu._on_play_pressed()
		assert(not menu._launching)
		exit_key.keycode = KEY_N
		menu._input(exit_key)
		assert(not menu.confirmation_panel.is_visible_in_tree())
		menu.player_one.grab_focus()
		assert(menu.player_one.text == "Player 1" and menu.player_two.text == "Player 2")
		assert(menu.player_one.max_length == 10 and menu.player_two.max_length == 10)
		assert(menu.points.text == "3")
		assert(menu.level.selected == 0 and menu.level.item_count == 10)
		assert(menu.level.get_item_text(mode) == labels[mode])
		assert(menu.player_one.has_focus())
		var typing_key := InputEventKey.new()
		typing_key.pressed = true
		typing_key.keycode = KEY_P
		menu._unhandled_key_input(typing_key)
		assert(not menu._launching)
		_assert_invalid_inputs(menu, menu.points, ["0", "-1", "a", "+1"])
		menu.points.text = "3"
		_assert_invalid_inputs(menu, menu.seed_field, ["", "-1", "+1", "2147483647", "abc"])
		menu.seed_field.text = "123456" if mode == 0 else "0"
		menu.level.select(mode)
		menu.player_one.text = "Player" if mode == 0 else "Alice"
		menu.player_two.text = "" if mode == 0 else "Bob"
		menu.points.text = "" if mode == 0 else "99"
		entered_settings.clear()
		if mode == 2:
			menu.level.grab_focus()
		else:
			get_tree().root.gui_get_focus_owner().release_focus()
		var key := InputEventKey.new()
		key.pressed = true
		key.keycode = KEY_P
		menu._unhandled_key_input(key)
		await get_tree().process_frame
		await get_tree().process_frame
		assert(not menu.visible)
		var game: Node = app.get_child(-1)
		assert(game.scene_file_path == catalog.modes[mode].scene.resource_path)
		var controller: GameController = game.get_node("GameController")
		assert(entered_settings.one == ("Player" if mode == 0 else "Alice"))
		assert(entered_settings.two == ("Player 2" if mode == 0 else "Bob"))
		assert(entered_settings.rounds == (3 if mode == 0 else 99))
		assert(is_equal_approx(entered_settings.gravity, 9.8))
		assert(controller.player_one.player_name == entered_settings.one and controller.gameplay_values().round_count == entered_settings.rounds)
		assert(is_equal_approx(controller.gameplay_values().gravity, entered_settings.gravity))
		assert(controller.match_seed == (123456 if mode == 0 else 0))
		if mode == 4:
			assert(controller._visuals.bandanas[0].style == 4)
			controller._unhandled_input(_key_for_test(KEY_B))
			assert(controller._visuals.bandanas[0].style == 5)
		controller.start_match()
		assert(controller.match_seed != (123456 if mode == 0 else 0))
		var return_key := InputEventKey.new()
		return_key.pressed = true
		return_key.keycode = KEY_E
		controller._unhandled_input(return_key)
		return_key.keycode = KEY_Y
		controller._unhandled_input(return_key)
		await get_tree().process_frame
		await get_tree().process_frame
		assert(get_tree().current_scene == app and menu.visible and not menu._launching)
		assert(menu.player_one.has_focus() and menu.player_one.text == entered_settings.one)
		assert(menu.seed_field.text == ("123456" if mode == 0 else "0"))
		if mode == 4:
			assert(menu.accent_selectors[0].selected == 5)
		app.queue_free()
		await get_tree().process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Bandana.settings_path))
