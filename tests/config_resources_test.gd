extends SceneTree

func _initialize() -> void:
	_check.call_deferred()

func _check() -> void:
	var configs: Array[GraphicsDefaults] = [load("res://resources/config/cga_graphics.tres"), load("res://resources/config/ega_graphics.tres"), load("res://resources/config/8bit_graphics.tres")]
	for mode: int in range(configs.size()):
		var expected := GraphicsDefaults.for_mode(mode)
		assert(configs[mode].screen_size == expected.screen_size)
		assert(configs[mode].world_size == expected.world_size)
		assert(configs[mode].sun_color == expected.sun_color)
		assert(configs[mode].moon_color == expected.moon_color)
		assert(configs[mode].explosion_radius == expected.explosion_radius)
	var theme := ThemeController.new()
	for phase: int in range(4):
		theme.set_phase(phase)
		assert(theme.window_color() == Color(ThemeController.SKY_PALETTES[phase][0]))
		assert(theme.sky_palette() == TimeOfDayDefaults.SKY_PALETTES[phase])
	var custom_theme := TimeOfDayDefaults.new()
	custom_theme.window_colors[0] = Color("123456")
	theme.defaults = custom_theme
	theme.set_phase(0)
	assert(theme.window_color() == Color("123456"))
	theme.free()
	var game := GameController.new()
	game.aim_default = 37.0
	game._apply_resource_settings()
	assert(game.aim_default == 37.0)
	game.aim_settings = load("res://resources/config/aim_defaults.tres")
	game.gameplay_settings = load("res://resources/config/gameplay_defaults.tres")
	game.impact_settings = load("res://resources/config/impact_defaults.tres")
	game._apply_resource_settings()
	assert(game.aim_default == 45.0 and game.round_count == 3 and game.impact_hold == 0.5)
	game.aim_settings = game.aim_settings.duplicate() as AimDefaults
	game.gameplay_settings = game.gameplay_settings.duplicate() as GameplayDefaults
	game.impact_settings = game.impact_settings.duplicate() as ImpactDefaults
	game.aim_settings.aim_default = 37.0
	game.gameplay_settings.gravity = 7.5
	game.impact_settings.hold = 0.75
	game._apply_resource_settings()
	assert(game.aim_default == 37.0 and game.gravity == 7.5 and game.impact_hold == 0.75)
	game.free()
	var authored: PlayerState = load("res://resources/config/player_defaults.tres")
	var scene: PackedScene = load("res://scenes/prototype/modes/prototype_EGA.tscn")
	if scene == null:
		push_error("Missing EGA mode scene")
		quit(1)
		return
	var mode := scene.instantiate()
	var controller := mode.find_child("GameController", true, false) as GameController
	controller.player_one = authored
	controller.player_two = authored
	root.add_child(mode)
	assert(controller.player_one != authored and controller.player_two != authored and controller.player_one != controller.player_two)
	controller.player_one.score = 7
	assert(controller.player_two.score == 0 and authored.score == 0)
	mode.free()
	print("Configuration resources and player isolation passed")
	quit()
