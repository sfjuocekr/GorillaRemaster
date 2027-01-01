extends SceneTree

## Every mode offers bandana colors from its own palette: cloths, shadows, highlights, ink.
const CLASSIC := [
	["ff5555", "00aaaa", "55ffff", "ffff55", "ff55ff"],
	["aa0000", "555555", "00aaaa", "aa5500", "555555"],
	["aaaaaa", "55ffff", "ffffff", "ffffff", "aaaaaa"],
	"000000",
]
const EIGHT_BIT := [
	["f83800", "6888fc", "00e8d8", "f8b800", "9878f8"],
	["a80020", "004058", "008888", "ac7c00", "940084"],
	["f8a4c0", "a4e4fc", "b8f8d8", "fce0a8", "d8b8f8"],
	"004058",
]
const SIXTEEN_BIT := [
	["ff3457", "3490ff", "34ceac", "ffce34", "ac74ff"],
	["903434", "005790", "009057", "907400", "743490"],
	["ffacac", "acceff", "acffce", "ffceac", "ceceff"],
	"000034",
]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var expected := {
		"classic/cga": CLASSIC, "classic/ega": CLASSIC, "8bit": EIGHT_BIT, "16bit/shared": SIXTEEN_BIT,
	}
	for folder: String in expected:
		var palette: BandanaPalette = load("res://modes/%s/bandana_palette.tres" % folder)
		assert(_hex(palette.colors) == expected[folder][0], folder)
		assert(_hex(palette.shadows) == expected[folder][1], folder)
		assert(_hex(palette.highlights) == expected[folder][2], folder)
		assert(palette.ink.to_html(false) == expected[folder][3], folder)
		for index in 5:
			assert(expected[folder][0].count(expected[folder][0][index]) == 1, folder)
	_check_menu(expected)
	print("Bandana palettes of every mode passed")
	quit()


## The swatches follow the selected mode, and a match wears the same palette as its intro.
func _check_menu(expected: Dictionary) -> void:
	GameVisuals.Bandana.settings_path = "user://test-bandana-palettes-%s.cfg" % OS.get_process_id()
	var shell: Node = load("res://shell/prototype_gorilla_game.tscn").instantiate()
	root.add_child(shell)
	var menu: Control = shell.get_node("MainMenu")
	for index in menu._levels.size():
		menu.level.select(index)
		menu.level.item_selected.emit(index)
		var path: String = menu._levels[index].scene.resource_path
		var folder := "16bit/shared"
		for mode: String in expected:
			if path.begins_with("res://modes/%s/" % mode):
				folder = mode
		var palette: BandanaPalette = load("res://modes/%s/bandana_palette.tres" % folder)
		for player in 2:
			assert(menu._intro_bandanas[player].palette == palette, path)
			assert(menu._accent_swatches[player].color == palette.colors[player + 1], path)
		var scene: Node = menu._levels[index].instantiate_match()
		root.add_child(scene)
		for bandana in scene.get_node("GameController")._visuals.bandanas:
			assert(bandana.palette == palette, path)
		scene.free()
	shell.free()


func _hex(colors: Array[Color]) -> Array:
	assert(colors.size() == 6 and colors[0].a == 0.0)
	return colors.slice(1).map(func(color: Color) -> String: return color.to_html(false))
