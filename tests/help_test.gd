extends SceneTree

## H opens the key list in every mode, with only the keys that mode uses.
const COMMON := "ARROWS  AIM / POWER     SPACE  THROW     [R] RESTART     [E] EXIT"
const TOGGLES := "[S] %s    [B] BANDANA    [K] KNOT    [P] MOTION ON\n[F] %s ON    [M] MUSIC ON    [N] FX ON\n"
const SETTINGS := "user://test-help-%s.cfg"


func _initialize() -> void:
	_run.call_deferred()


func _press(game: GameController, code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	game._unhandled_input(event)


func _run() -> void:
	GameVisuals.Bandana.settings_path = SETTINGS % OS.get_process_id()
	var expected := {
		"CGA": "", "CGA_Day": "", "EGA": "", "EGA_Night": "", "8bit": "[B] BANDANA    [M] MUSIC ON    [N] FX ON\n",
		"16bit": TOGGLES % ["SEASON", "PARTICLES"], "neon": TOGGLES % ["TIME", "RAIN"],
		"glassgarden": TOGGLES % ["TIME", "WEATHER"], "ember": TOGGLES % ["TIME", "WEATHER"],
		"polar": TOGGLES % ["TIME", "WEATHER"],
	}
	for mode: String in expected:
		var scene: Node = load(preload("res://tests/mode_paths.gd").scene(mode)).instantiate()
		root.add_child(scene)
		var game: GameController = scene.get_node("GameController")
		var hud: InterfaceController = game.get_node("InterfaceController")
		var help := hud._help_label
		var modern := expected[mode].contains("[K]") as bool
		assert(not help.visible, mode)
		var hint: String = game.environment.hud.info.text if modern else hud._keys_label.text
		assert(hint.contains("[H] KEYS"), mode)
		assert(modern or hud._keys_label.visible, mode)
		_press(game, KEY_H)
		assert(help.visible and help.text == expected[mode] + COMMON, mode)
		_press(game, KEY_H)
		assert(not help.visible, mode)
		_press(game, KEY_H)
		_press(game, KEY_R)
		assert(not help.visible, mode)
		_press(game, KEY_N)
		_press(game, KEY_H)
		# The knot belongs to the 16-bit modes.
		_press(game, KEY_K)
		for bandana in game._visuals.bandanas:
			assert(bandana.short_knot == (modern and bandana.player == 0), mode)
		_press(game, KEY_M)
		assert(help.text.contains("MUSIC OFF") == (modern or mode == "8bit"), mode)
		_press(game, KEY_N)
		assert(help.text.contains("FX OFF") == (modern or mode == "8bit"), mode)
		_press(game, KEY_K)
		game._fire_shot()
		assert(not help.visible, mode)
		_press(game, KEY_H)
		assert(not help.visible, mode)
		scene.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GameVisuals.Bandana.settings_path))
	print("Help in all modes passed")
	quit()
