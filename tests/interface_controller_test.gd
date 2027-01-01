extends GdUnitTestSuite

var _window_size: Vector2i


func before_test() -> void:
	_window_size = get_tree().root.size


func after_test() -> void:
	get_tree().root.size = _window_size


func _assert_sun_layout(controller: GameController, interface: InterfaceController) -> void:
	var container: Control = controller.get_node("../GameViewportContainer")
	var sun: DayNight = controller._visuals._sun
	var clearance: float = interface._score_label.offset_bottom + interface._score_label.get_line_height()
	var expected_y: float = maxf(8.0, ceilf((clearance - container.position.y) / container.scale.y))
	assert(is_equal_approx(sun.position.y, expected_y + sun.region_rect.size.y * 0.5))
	assert(is_equal_approx(sun.position.x, controller._world_size.x * 0.5))


func test_interface_controller() -> void:
	get_tree().root.size = Vector2i(1920, 1080)
	for mode: String in ["CGA", "EGA", "8bit"]:
		var scene: PackedScene = load(preload("res://tests/mode_paths.gd").scene(mode))
		var prototype: Node = scene.instantiate()
		get_tree().root.add_child(prototype)
		var controller: GameController = prototype.get_node("GameController")
		var interface: InterfaceController = controller.get_node("InterfaceController")
		await get_tree().process_frame
		if not _check_input_behavior(prototype, controller, interface):
			prototype.free()
			get_tree().root.size = Vector2i(1920, 1080)
			fail("See the error above")
			return
		if not await _check_layout(controller, interface):
			prototype.free()
			get_tree().root.size = Vector2i(1920, 1080)
			fail("See the error above")
			return
		if not _check_wind_geometry(mode, prototype, controller):
			prototype.free()
			get_tree().root.size = Vector2i(1920, 1080)
			fail("See the error above")
			return

		prototype.free()
		get_tree().root.size = Vector2i(1920, 1080)
	# Exercise the fourth theme without imposing classic wind geometry on 16-bit.
	var modern: Node = load("res://modes/16bit/rooftop_rivals/prototype_16bit.tscn").instantiate()
	get_tree().root.add_child(modern)
	await get_tree().process_frame
	var modern_controller: GameController = modern.get_node("GameController")
	var modern_ui: InterfaceController = modern_controller.get_node("InterfaceController")
	assert(modern_ui.get_node("WindowHUD").theme.resource_path == "res://modes/16bit/shared/theme.tres")
	assert(modern_ui._round_label.get_theme_font_size("font_size") == 21)
	assert(modern_ui._confirmation_panel.scene_file_path.ends_with("confirmation_panel.tscn"))
	_check_backgrounds(modern_ui)
	modern_controller.phase = GameController.Phase.MATCH_OVER
	modern_controller._update_hud()
	await get_tree().process_frame
	assert(modern_ui._match_label.get_rect().grow(4.0).end.y <= modern_ui._replay_label.get_rect().grow(4.0).position.y + 0.5)
	assert(modern_ui._replay_label.visible and modern_ui._replay_label.text.contains("[T]"))
	var replay := InputEventKey.new()
	replay.pressed = true
	replay.keycode = KEY_T
	var seed := modern_controller.match_seed
	modern_controller._unhandled_input(replay)
	assert(modern_controller.phase == GameController.Phase.AIMING and modern_controller.match_seed == seed and not modern_controller.replay_available)
	modern_controller.phase = GameController.Phase.MATCH_OVER
	modern_controller._update_hud()
	assert(modern_ui._replay_label.visible and not modern_ui._replay_label.text.contains("[T]"))
	modern_controller._unhandled_input(replay)
	assert(modern_controller.phase == GameController.Phase.MATCH_OVER)
	var confirm := InputEventKey.new()
	confirm.pressed = true
	confirm.keycode = KEY_R
	modern_controller._unhandled_input(confirm)
	assert(modern_ui._confirmation_panel.visible)
	confirm.keycode = KEY_N
	modern_controller._unhandled_input(confirm)
	assert(not modern_ui._confirmation_panel.visible)
	modern.free()


func _check_input_behavior(prototype: Node, controller: GameController, interface: InterfaceController) -> bool:
	var labels: Array[Label] = interface._player_labels
	var round_label: Label = interface._round_label
	var score: Label = interface._score_label
	var match_label: Label = interface._match_label
	var message: Label = interface._message_label
	if prototype.scene_file_path.contains("/cga/"):
		for label: Label in [labels[0], labels[1], round_label, score, match_label, message, interface._replay_label, interface._confirmation_label]:
			var font := label.get_theme_font("font") as SystemFont
			assert(font != null and font.antialiasing == TextServer.FONT_ANTIALIASING_NONE)
			assert(font.subpixel_positioning == TextServer.SUBPIXEL_POSITIONING_DISABLED and not font.generate_mipmaps)
	var screen: Vector2 = get_tree().root.get_visible_rect().size
	assert(interface.get_parent() == controller)
	assert(interface.get_viewport() == get_tree().root)
	assert(interface.get_viewport() != prototype.get_node("GameViewportContainer/GameViewport"))
	assert(interface.get_node("WindowHUD").size == screen)
	assert(controller.world_root.find_children("*", "Label", true, false).is_empty())
	assert(labels[0].position.x < screen.x / 2.0 and labels[0].position.y < screen.y / 2.0)
	assert(labels[1].position.x > screen.x / 2.0 and labels[1].position.y < screen.y / 2.0)
	assert(round_label.text == "ROUND 1/3")
	assert(score.text == "0 - 0")
	_assert_sun_layout(controller, interface)
	assert(interface.get_node_or_null("WindowHUD/ControlsHud") == null)
	var prompt_key: InputEventKey = InputEventKey.new()
	prompt_key.pressed = true
	prompt_key.keycode = KEY_R
	controller._unhandled_input(prompt_key)
	assert(interface._confirmation_panel.visible)
	assert(interface._confirmation_label.text == "RESTART MATCH?\nY / N")
	prompt_key.keycode = KEY_N
	controller._unhandled_input(prompt_key)
	assert(not interface._confirmation_panel.visible)
	prompt_key.keycode = KEY_E
	controller._unhandled_input(prompt_key)
	assert(interface._confirmation_label.text == "RETURN TO MENU?\nY / N")
	prompt_key.keycode = KEY_N
	controller._unhandled_input(prompt_key)
	assert(labels[0].text.contains("PLAYER 1\nANGLE 45\nVELOCITY 060"))
	assert(labels[1].text == "PLAYER 2")
	var key: InputEventKey = InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_RIGHT
	controller._unhandled_input(key)
	assert(labels[0].text.contains("ANGLE 44"))
	key.pressed = false
	controller._input(key)
	if not _check_velocity_repeat(controller, labels[0]):
		return false
	controller._fire_shot()
	controller._round.resolve_miss()
	assert(labels[0].text == "PLAYER 1")
	assert(labels[1].text.contains("PLAYER 2\nANGLE 45\nVELOCITY 060"))
	controller.phase = GameController.Phase.AIMING
	key.keycode = KEY_RIGHT
	key.pressed = true
	controller._unhandled_input(key)
	assert(labels[1].text.contains("ANGLE 46") and labels[0].text == "PLAYER 1")
	key.pressed = false
	controller._input(key)
	key.pressed = true
	key.keycode = KEY_LEFT
	controller._unhandled_input(key)
	assert(labels[1].text.contains("ANGLE 45"))
	key.pressed = false
	controller._input(key)
	if not _check_velocity_repeat(controller, labels[1]):
		return false
	for phase: GameController.Phase in [GameController.Phase.AIMING, GameController.Phase.PROJECTILE, GameController.Phase.IMPACT_PAUSE, GameController.Phase.TURN_PAUSE, GameController.Phase.VICTORY_DANCE, GameController.Phase.ROUND_PAUSE, GameController.Phase.MATCH_OVER]:
		controller.phase = phase
		controller._update_hud()
		assert(message.visible == (phase == GameController.Phase.VICTORY_DANCE or phase == GameController.Phase.ROUND_PAUSE))
		assert(message.text == "GORILLA HIT!")
		assert(score.text == "0 - 0")
	controller.phase = GameController.Phase.MATCH_OVER
	controller._update_hud()
	assert(match_label.text == "MATCH DRAW")
	assert(interface._replay_label.visible and interface._replay_label.text == "[T] SAME ROOFS  /  [R] RESTART  /  [E] EXIT")
	var replay_seed := controller.match_seed
	prompt_key.keycode = KEY_T
	controller._unhandled_input(prompt_key)
	assert(controller.phase == GameController.Phase.AIMING and controller.match_seed == replay_seed and not controller.replay_available)
	controller.phase = GameController.Phase.MATCH_OVER
	controller._update_hud()
	controller._unhandled_input(prompt_key)
	assert(controller.phase == GameController.Phase.MATCH_OVER and controller.match_seed == replay_seed)
	controller.replay_available = false
	controller._update_hud()
	assert(interface._replay_label.text == "[R] RESTART  /  [E] EXIT")
	prompt_key.keycode = KEY_E
	controller._unhandled_input(prompt_key)
	assert(interface._confirmation_label.text == "RETURN TO MENU?\nY / N" and interface._confirmation_panel.visible)
	prompt_key.keycode = KEY_N
	controller._unhandled_input(prompt_key)
	assert(controller.phase == GameController.Phase.MATCH_OVER and interface._replay_label.visible)
	prompt_key.keycode = KEY_R
	controller._unhandled_input(prompt_key)
	assert(interface._confirmation_panel.visible and not interface._replay_label.visible)
	prompt_key.keycode = KEY_N
	controller._unhandled_input(prompt_key)
	controller.player_two.score = 1
	controller.phase = GameController.Phase.MATCH_OVER
	controller._update_hud()
	assert(score.text == "0 - 1" and match_label.text == "PLAYER 2 WINS")
	assert(not labels[1].text.contains("ANGLE"))
	controller.start_match()
	assert(score.text.contains("0 - 0") and labels[0].text.contains("ANGLE 45\nVELOCITY 060"))
	return true


func _check_velocity_repeat(controller: GameController, label: Label) -> bool:
	var key: InputEventKey = InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_UP
	controller._unhandled_input(key)
	assert(label.text.contains("VELOCITY 061"))
	controller._process(0.4375)
	assert(label.text.contains("VELOCITY 061"))
	controller._process(0.0625)
	assert(label.text.contains("VELOCITY 062"))
	controller._process(0.0625)
	assert(label.text.contains("VELOCITY 062"))
	controller._process(0.0625)
	assert(label.text.contains("VELOCITY 063"))
	controller._process(0.125)
	assert(label.text.contains("VELOCITY 064"))
	key.pressed = false
	controller._input(key)
	controller._process(0.25)
	assert(label.text.contains("VELOCITY 064"))
	return true


func _check_layout(controller: GameController, interface: InterfaceController) -> bool:
	var labels: Array[Label] = interface._player_labels
	var round_label: Label = interface._round_label
	var score: Label = interface._score_label
	var match_label: Label = interface._match_label
	var message: Label = interface._message_label
	for window_size: Vector2i in [Vector2i(1920, 1080), Vector2i(1280, 720)]:
		get_tree().root.size = window_size
		await get_tree().process_frame
		var screen: Vector2 = Vector2(window_size)
		assert(interface.get_node("WindowHUD").size == screen)
		_assert_centered(score, screen, false)
		_assert_centered(message, screen, true)
		_check_backgrounds(interface)
		assert(message.size == message.get_combined_minimum_size())
		_assert_centered(interface._confirmation_panel, screen, true)
		assert(message.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER and message.vertical_alignment == VERTICAL_ALIGNMENT_CENTER)
		assert(round_label.horizontal_alignment == HORIZONTAL_ALIGNMENT_LEFT)
		assert(score.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER)
		assert(labels[0].position.x + labels[0].size.x <= score.position.x)
		assert(score.position.x + score.size.x <= labels[1].position.x)
		var container: Control = controller.get_node("../GameViewportContainer")
		var sun := controller._visuals._sun
		_assert_sun_layout(controller, interface)
		var top := container.position.y + (sun.position.y - sun.region_rect.size.y * 0.5) * container.scale.y
		assert(sun.position.y >= 8.0)
		assert(top - score.get_rect().end.y >= score.get_line_height())
		assert(score.position.y == labels[0].position.y and score.position.y == labels[1].position.y)
		assert(round_label.position.x < screen.x / 2.0 and round_label.position.y > screen.y / 2.0)
		for active_index: int in [0, 1]:
			controller.active_player_index = active_index
			controller._update_hud()
			await get_tree().process_frame # Labels resize to their text at the end of the frame.
			assert(labels[active_index].text.contains("ANGLE") and labels[active_index].text.contains("VELOCITY"))
			assert(labels[active_index].get_combined_minimum_size().x <= labels[active_index].size.x)
		for label: Label in [labels[0], labels[1], round_label, score, match_label, message]:
			assert(label.get_theme_font_size("font_size") == 24)
			assert(label.get_viewport() == get_tree().root)
			assert(not label.text.contains("WIND"))
			assert(label.get_combined_minimum_size().x <= label.size.x)
			assert(label.get_combined_minimum_size().y <= label.size.y)
			assert(label.position.x >= 0.0 and label.position.y >= 0.0)
			assert(label.position.x + label.size.x <= screen.x and label.position.y + label.size.y <= screen.y)
		assert(labels[1].position.x + labels[1].size.x == screen.x - 24.0)
		assert(round_label.position.y + round_label.size.y == screen.y - 24.0)
	return true


## All text is plain, on a solid box in the background color of the mode, no larger than the words.
func _check_backgrounds(interface: InterfaceController) -> void:
	var background := interface.text_background
	assert(background.bg_color == interface.get_node("../../ViewportController").background_color)
	assert(background.bg_color.a == 1.0)
	assert(interface._confirmation_panel.color == background.bg_color)
	assert(interface._confirmation_label.get_theme_constant("outline_size") == 0)
	for label: Label in interface.get_node("WindowHUD").find_children("*", "Label", false, false):
		assert(label.get_theme_stylebox("normal") == background, str(label.name))
		assert(label.get_theme_constant("outline_size") == 0, str(label.name))
		assert(label.size.x <= label.get_combined_minimum_size().x + 1.0, str(label.name))
		assert(not label.visible or not label.text.is_empty(), str(label.name))


func _assert_centered(control: Control, screen: Vector2, check_y: bool) -> void:
	assert(is_equal_approx(control.position.x + control.size.x / 2.0, screen.x / 2.0), "%s x center at screen %s" % [control.get_path(), screen])
	if check_y:
		assert(is_equal_approx(control.position.y + control.size.y / 2.0, screen.y / 2.0), "%s y center at screen %s" % [control.get_path(), screen])


func _check_wind_geometry(mode: String, prototype: Node, controller: GameController) -> bool:
	for wind_value: int in [-15, -5, -1, 0, 1, 5, 15]:
		controller.wind = wind_value
		controller._visuals.wind_indicator.update_wind(controller.wind, -1.0, controller._building_bottom())
		assert(controller._visuals.wind_indicator.visible == (wind_value != 0))
		if wind_value == 0:
			continue
		var scale_factor: float = controller._screen_size.x / 320.0
		assert(scale_factor == (1.0 if mode == "CGA" else 2.0))
		var viewport_height: float = float(prototype.get_node("GameViewportContainer/GameViewport").size.y)
		assert(viewport_height == controller._screen_size.y)
		var start: Vector2 = Vector2(controller._screen_size.x / 2.0, controller._building_bottom() + 3.0 * scale_factor)
		var tip: Vector2 = start + Vector2(wind_value * 3.0 * scale_factor, 0.0)
		var shaft: PackedVector2Array = controller._visuals.wind_indicator.shaft.polygon
		var shaft_origin: Vector2 = Vector2(minf(start.x, tip.x), start.y)
		assert(shaft.size() == 4 and shaft[0] == shaft_origin)
		assert(shaft[1] == Vector2(maxf(start.x, tip.x) + scale_factor, start.y))
		assert(shaft[2] == shaft[1] + Vector2(0.0, scale_factor))
		assert(shaft[3] == shaft[0] + Vector2(0.0, scale_factor))
		var top: float = shaft[0].y
		var bottom: float = shaft[2].y
		assert(controller._visuals.wind_indicator.arrow.get_child_count() == 4)
		for index: int in range(4):
			var distance: float = float(index / 2 + 1)
			var side: float = -1.0 if index % 2 == 0 else 1.0
			var origin: Vector2 = tip + Vector2(-signf(float(wind_value)) * distance, side * distance) * scale_factor
			var pixel: Polygon2D = controller._visuals.wind_indicator.arrow.get_child(index)
			assert(pixel.polygon.size() == 4 and pixel.polygon[0] == origin)
			assert(pixel.polygon[1] == origin + Vector2(scale_factor, 0.0))
			assert(pixel.polygon[2] == origin + Vector2.ONE * scale_factor)
			assert(pixel.polygon[3] == origin + Vector2(0.0, scale_factor))
			top = minf(top, pixel.polygon[0].y)
			bottom = maxf(bottom, pixel.polygon[2].y)
		assert(top >= 0.0 and top < viewport_height)
		assert(bottom > 0.0 and bottom == start.y + 3.0 * scale_factor)
		var upper: Polygon2D = controller._visuals.wind_indicator.arrow.get_child(2)
		var lower: Polygon2D = controller._visuals.wind_indicator.arrow.get_child(3)
		assert(lower.polygon[2].y - upper.polygon[0].y == 5.0 * scale_factor)
		assert((upper.polygon[0] + lower.polygon[0]) / 2.0 == tip - Vector2(signf(float(wind_value)) * 2.0 * scale_factor, 0.0))
	return true
