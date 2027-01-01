extends SceneTree

func _initialize() -> void:
	_check.call_deferred()

func _check() -> void:
	var sizes := {
		"classic/cga": [Vector2(320, 200), Vector2(320, 200), 5.25],
		"classic/ega": [Vector2(640, 350), Vector2(640, 350), 10.5],
		"8bit": [Vector2(640, 480), Vector2(1280, 480), 10.5],
		"16bit/rooftop_rivals": [Vector2(640, 480), Vector2(1280, 480), 10.5],
		"16bit/shared/street": [Vector2(640, 480), Vector2(1280, 480), 10.5],
	}
	for mode: String in sizes:
		var path := "res://modes/16bit/shared/city/street_layout.tres" if mode.ends_with("street") else "res://modes/%s/world_layout.tres" % mode
		var layout: WorldLayout = load(path)
		assert([layout.screen_size, layout.world_size, layout.explosion_radius] == sizes[mode], mode)
	for path: String in ["classic/cga", "classic/ega"]:
		for night: bool in [false, true]:
			var sun: CelestialAppearance = load("res://modes/%s/%s.tres" % [path, "night/celestial_night" if night else "celestial"])
			assert(sun.solid_color.a == 1.0, path)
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
	# A controller with no settings resources gets default instances, equal to the resource defaults.
	var bare := GameController.new()
	bare._apply_resource_settings()
	assert(bare.aim_settings != null and bare.gameplay_settings != null and bare.impact_settings != null)
	assert(bare.aim_settings.aim_default == AimDefaults.new().aim_default and bare.aim_values().aim_default == AimDefaults.new().aim_default)
	assert(bare.gameplay_settings.round_count == GameplayDefaults.new().round_count and bare.gameplay_values().round_count == GameplayDefaults.new().round_count)
	assert(bare.gameplay_settings.gravity == GameplayDefaults.new().gravity and bare.gameplay_values().gravity == GameplayDefaults.new().gravity)
	assert(bare.impact_settings.hold == ImpactDefaults.new().hold and bare.impact_values().hold == ImpactDefaults.new().hold)
	bare.free()
	var game := GameController.new()
	game.aim_values().aim_default = 37.0
	game._apply_resource_settings()
	assert(game.aim_values().aim_default == 37.0)
	var aim_resource: AimDefaults = load("res://core/config/aim_defaults.tres")
	var gameplay_resource: GameplayDefaults = load("res://core/config/gameplay_defaults.tres")
	var impact_resource: ImpactDefaults = load("res://core/config/impact_defaults.tres")
	game.aim_settings = aim_resource
	game.gameplay_settings = gameplay_resource
	game.impact_settings = impact_resource
	game._apply_resource_settings()
	# The controller works on copies: its values match the resources it was given.
	assert(game.aim_settings != aim_resource and game.gameplay_settings != gameplay_resource and game.impact_settings != impact_resource)
	assert(game.aim_values().aim_default == aim_resource.aim_default and game.gameplay_values().round_count == gameplay_resource.round_count and game.impact_values().hold == impact_resource.hold)
	assert(game.aim_settings.aim_default == game.aim_values().aim_default and game.gameplay_settings.round_count == game.gameplay_values().round_count)
	assert(game.aim_values().aim_default == AimDefaults.new().aim_default and game.gameplay_values().round_count == GameplayDefaults.new().round_count and game.impact_values().hold == ImpactDefaults.new().hold)
	game.aim_settings = game.aim_settings.duplicate() as AimDefaults
	game.gameplay_settings = game.gameplay_settings.duplicate() as GameplayDefaults
	game.impact_settings = game.impact_settings.duplicate() as ImpactDefaults
	game.aim_settings.aim_default = 37.0
	game.gameplay_settings.gravity = 7.5
	game.impact_settings.hold = 0.75
	game._apply_resource_settings()
	assert(game.aim_values().aim_default == 37.0 and game.gameplay_values().gravity == 7.5 and game.impact_values().hold == 0.75)
	game.free()
	var authored: PlayerState = load("res://core/config/player_defaults.tres")
	var scene: PackedScene = load("res://modes/classic/ega/prototype_EGA.tscn")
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
