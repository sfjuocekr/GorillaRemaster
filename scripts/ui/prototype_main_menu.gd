extends Control

const Bandana := preload("res://scripts/game/bandana.gd")

const LivingCity := preload("res://scripts/rivals/living_city.gd")
var _intro_kind := -1
const THEMES := [preload("res://assets/biomes/rivals.ogg"), preload("res://assets/biomes/neon.ogg"),
	LivingCity.INTRO[0], LivingCity.INTRO[1], LivingCity.INTRO[2]]
const Defaults = preload("res://scripts/game/config/game_defaults.gd")

enum Intro { CGA, EGA, NES, RIVALS, NEON_RAIN, GLASSGARDEN, EMBER, POLAR }

class LevelData:
	var label: String
	var scene: PackedScene
	var intro: Intro
	var night: bool

	func _init(level_label: String, level_scene: PackedScene, level_intro: Intro, is_night := false) -> void:
		label = level_label
		scene = level_scene
		intro = level_intro
		night = is_night


var _levels: Array[LevelData] = [
	LevelData.new("CGA · Day", preload("res://scenes/prototype/modes/prototype_CGA_RGB.tscn"), Intro.CGA),
	LevelData.new("CGA · Night", preload("res://scenes/prototype/modes/prototype_CGA.tscn"), Intro.CGA, true),
	LevelData.new("EGA · Day", preload("res://scenes/prototype/modes/prototype_EGA.tscn"), Intro.EGA),
	LevelData.new("EGA · Night", preload("res://scenes/prototype/modes/prototype_EGA_Night.tscn"), Intro.EGA, true),
	LevelData.new("8-bit", preload("res://scenes/prototype/modes/prototype_8bit.tscn"), Intro.NES),
	LevelData.new("16-bit · Rooftop Rivals", preload("res://scenes/prototype/modes/prototype_16bit.tscn"), Intro.RIVALS),
	LevelData.new("16-bit · Neon Rain", preload("res://scenes/prototype/modes/prototype_neon.tscn"), Intro.NEON_RAIN),
	LevelData.new("16-bit · Glassgarden", preload("res://scenes/prototype/modes/prototype_glassgarden.tscn"), Intro.GLASSGARDEN),
	LevelData.new("16-bit · Ember Steps", preload("res://scenes/prototype/modes/prototype_ember.tscn"), Intro.EMBER),
	LevelData.new("16-bit · Polar Harbor", preload("res://scenes/prototype/modes/prototype_polar.tscn"), Intro.POLAR),
]

const INTRO_LINES: Array[int] = [638, 643, 648, 653, 659, 663, 659, 663, 659, 663, 659, 663]
const INTRO_INITIAL_REST: float = 1.0
const INTRO_MELODY_REST: float = 0.3
const INTRO_DANCE_REST: float = 0.1

@onready var _audio: AudioController = $"../AudioController"
@onready var _city_intro: AudioStreamPlayer = $"../AudioController/Music"
@onready var _intro_panel: ColorRect = $IntroPanel
@onready var _title = $IntroPanel/CityTitle
@onready var _ega_filter: ColorRect = $IntroPanel/EgaNightFilter
@onready var _bandana_hint: Label = $IntroPanel/IntroContent/BandanaHint
@onready var _intro_sprites: Array[Sprite2D] = [$IntroPanel/IntroContent/Stage/Player1Sprite, $IntroPanel/IntroContent/Stage/Player2Sprite]
@onready var _intro_bandanas: Array[Bandana] = [$IntroPanel/IntroContent/Stage/Player1Sprite/Wrap/Bandana, $IntroPanel/IntroContent/Stage/Player2Sprite/Wrap/Bandana]
@onready var player_one: LineEdit = $Scroll/Center/Form/PlayerOne
@onready var player_two: LineEdit = $Scroll/Center/Form/PlayerTwo
@onready var points: LineEdit = $Scroll/Center/Form/Points
@onready var gravity: LineEdit = $Scroll/Center/Form/Gravity
@onready var seed_field: LineEdit = $Scroll/Center/Form/Seed
@onready var level: OptionButton = $Scroll/Center/Form/Level
@onready var play: Button = $Scroll/Center/Form/Play
@onready var view_intro: Button = $Scroll/Center/Form/ViewIntro
@onready var error_label: Label = $Scroll/Center/Form/Error
@onready var accent_selectors: Array[OptionButton] = [$Scroll/Center/Form/PlayerOneAccentRow/Player1Accent, $Scroll/Center/Form/PlayerTwoAccentRow/Player2Accent]
@onready var _accent_swatches: Array[ColorRect] = [$Scroll/Center/Form/PlayerOneAccentRow/Swatch, $Scroll/Center/Form/PlayerTwoAccentRow/Swatch]
@onready var _modal_backdrop: Control = $ModalBackdrop
@onready var confirmation_panel: ColorRect = $ModalBackdrop/ConfirmationPanel
var _intro_step: int = -1
var _intro_remaining: float = 0.0
var _confirming_exit: bool = false
var _launching: bool = false


func _ready() -> void:
	for index in range(2):
		_intro_bandanas[index].setup(index)
		accent_selectors[index].item_selected.connect(_on_accent_selected.bind(index))
		_sync_accent(index)
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	seed_field.text = str(rng.randi_range(0, 2147483646))
	for field: LineEdit in [player_one, player_two, points, gravity, seed_field]:
		var margins := maxf(field.get_theme_stylebox("normal").get_minimum_size().x, field.get_theme_stylebox("focus").get_minimum_size().x)
		field.custom_minimum_size.x = ceilf(field.get_theme_font("font").get_string_size("0000000000", HORIZONTAL_ALIGNMENT_LEFT, -1, field.get_theme_font_size("font_size")).x + margins + 8.0)
	for spacer: Control in [$Scroll/Center/Form/PlaySpacerAbove, $Scroll/Center/Form/PlaySpacerBelow]:
		spacer.custom_minimum_size.y = get_theme_default_font().get_height(get_theme_default_font_size())
	level.item_selected.connect(_on_level_selected)
	view_intro.pressed.connect(_on_view_intro_pressed)
	play.pressed.connect(_on_play_pressed)
	_audio.play_cue(689)


func _on_level_selected(index: int) -> void:
	var previous := _audio.cue_set
	if _levels[index].intro >= Intro.RIVALS:
		_audio.select_cues(preload("res://resources/audio/16bit_menu_cues.tres"))
	elif _levels[index].intro == Intro.NES:
		_audio.select_cues(preload("res://resources/audio/8bit_menu_cues.tres"))
	else:
		_audio.select_cues(preload("res://resources/audio/classic_menu_cues.tres"))
	if previous != _audio.cue_set:
		_audio.play_cue(689)


func _on_accent_selected(style: int, index: int) -> void:
	_intro_bandanas[index].set_style(style)
	_sync_accent(index)


func _sync_accent(index: int) -> void:
	var style: int = _intro_bandanas[index].style
	accent_selectors[index].select(style)
	_accent_swatches[index].color = Bandana.COLORS[style] if style != 0 else Color.DIM_GRAY
	_accent_swatches[index].tooltip_text = Bandana.NAMES[style]


func _on_view_intro_pressed() -> void:
	if _launching or _confirming_exit or _intro_step >= 0:
		return
	_audio.stop_all()
	var heading: Label = _intro_panel.get_node("IntroContent/IntroHeading")
	heading.text = "Q B A S I C   G O R I L L A S\n\nSTARRING:\n%s AND %s" % [player_one.text if not player_one.text.is_empty() else "Player 1", player_two.text if not player_two.text.is_empty() else "Player 2"]
	var mode := _levels[level.selected].intro
	var night := _levels[level.selected].night
	_ega_filter.visible = mode == Intro.EGA and night
	var is_8bit := mode >= Intro.NES
	var texture: Texture2D = preload("res://assets/8bit/textures/nes-atlas.svg") if is_8bit else load("res://assets/gorilla-bas-extract/textures/gorilla-%s-sheet.png" % ("cga" if mode == Intro.CGA else "ega"))
	_intro_panel.color = Color.BLACK
	heading.add_theme_color_override("font_color", preload("res://scripts/game/config/cga.gd").ink(night) if mode == Intro.CGA else Color.WHITE)
	if mode == Intro.CGA:
		heading.add_theme_font_override("font", preload("res://scripts/game/config/cga.gd").pixel_font())
	else:
		heading.remove_theme_font_override("font")
	if mode >= Intro.RIVALS:
		_intro_panel.color = Color("241e43")
		heading.text = heading.text.replace("Q B A S I C   G O R I L L A S", "N E O N   R A I N" if _levels[level.selected].label == "16-bit · Neon Rain" else "R O O F T O P   R I V A L S")
		texture = preload("res://assets/16bit/rivals.png")
	for index: int in range(_intro_sprites.size()):
		var sprite: Sprite2D = _intro_sprites[index]
		sprite.texture = texture
		sprite.vframes = 1 if is_8bit else (4 if mode == Intro.CGA else 2)
		sprite.hframes = 1 if is_8bit else 3
		sprite.region_enabled = is_8bit
		_intro_bandanas[index].visible = is_8bit
		_set_intro_frame(sprite, 0)
	_bandana_hint.visible = is_8bit
	_intro_kind = mode - Intro.RIVALS
	_title.show_city(_intro_kind)
	heading.add_theme_font_size_override("font_size",24 if _intro_kind >= 0 else 16)
	heading.add_theme_constant_override("outline_size",6 if _intro_kind >= 0 else 0)
	if _intro_kind >= 2:
		heading.text = heading.text.replace("R O O F T O P   R I V A L S",LivingCity.TITLES[_intro_kind-2].to_upper())
	if _intro_kind >= 0:
		_city_intro.stream = THEMES[_intro_kind]
		_city_intro.play()
	_intro_panel.show()
	_intro_step = 0
	_intro_remaining = _city_intro.stream.get_length() / (INTRO_LINES.size() + 1) if _intro_kind >= 0 else INTRO_INITIAL_REST


func _process(delta: float) -> void:
	if _intro_step < 0:
		return
	_intro_remaining -= delta
	while _intro_step >= 0 and _intro_remaining <= 0.0:
		if _intro_step == INTRO_LINES.size():
			_city_intro.stop()
			_intro_step = -1
			_intro_panel.hide()
			view_intro.grab_focus()
			return
		var line: int = INTRO_LINES[_intro_step]
		_set_intro_frame(_intro_sprites[0], 1 + _intro_step % 2)
		_set_intro_frame(_intro_sprites[1], 2 - _intro_step % 2)
		if _intro_kind >= 0:
			_intro_remaining += _city_intro.stream.get_length() / (INTRO_LINES.size() + 1)
		else:
			_audio.play_cue(line)
			var cue: AudioCue = _audio._entries[line].cue
			_intro_remaining += cue.stream.get_length() + (INTRO_MELODY_REST if _intro_step < 4 else INTRO_DANCE_REST)
		_intro_step += 1


func _set_intro_frame(sprite: Sprite2D, frame: int) -> void:
	if sprite.region_enabled:
		var index := _intro_sprites.find(sprite)
		var column: int = [0, 2, 3][frame]
		sprite.region_rect = Rect2(column * 32, 112 + index * 32, 32, 32)
		_intro_bandanas[index].set_pose(column)
	else:
		sprite.frame_coords = Vector2i(frame, _intro_sprites.find(sprite) + (2 if _levels[level.selected].intro == Intro.CGA and _levels[level.selected].night else 0))


func _input(event: InputEvent) -> void:
	if not _confirming_exit or not event is InputEventKey or not event.pressed:
		return
	if not event.echo:
		if event.keycode == KEY_N:
			_confirming_exit = false
			_modal_backdrop.hide()
		elif event.keycode == KEY_Y:
			get_tree().quit()
	get_viewport().set_input_as_handled()


func _unhandled_key_input(event: InputEvent) -> void:
	if _confirming_exit or not event is InputEventKey or not event.pressed or event.echo:
		return
	if _intro_step >= 0:
		if _bandana_hint.visible and event.keycode in [KEY_1, KEY_2]:
			var index := int(event.keycode == KEY_2)
			_intro_bandanas[index].cycle()
			_sync_accent(index)
			get_viewport().set_input_as_handled()
		return
	if get_viewport().gui_get_focus_owner() is LineEdit:
		return
	if event.keycode == KEY_E:
		_confirming_exit = true
		_modal_backdrop.show()
		get_viewport().set_input_as_handled()
		return
	if event.keycode == KEY_V:
		_on_view_intro_pressed()
		get_viewport().set_input_as_handled()
		return
	if event.keycode == KEY_P:
		_on_play_pressed()
		get_viewport().set_input_as_handled()


func _on_play_pressed() -> void:
	if _launching or _confirming_exit or _intro_step >= 0:
		return
	var points_text := points.text.strip_edges()
	var gravity_text := gravity.text.strip_edges()
	if points_text.is_empty():
		points_text = str(Defaults.ROUND_COUNT)
	if gravity_text.is_empty():
		gravity_text = str(Defaults.GRAVITY)
	if points_text.length() > 2 or not points_text.is_valid_int():
		_show_error("Enter a positive one- or two-digit point count.", points)
		return
	if not _has_only_ascii_digits(points_text):
		_show_error("Enter a positive one- or two-digit point count.", points)
		return
	if points_text.to_int() < 1:
		_show_error("Enter a positive one- or two-digit point count.", points)
		return
	if not gravity_text.is_valid_float() or not is_finite(gravity_text.to_float()) or gravity_text.to_float() <= 0.0:
		_show_error("Enter a positive numeric gravity.", gravity)
		return
	var seed_text := seed_field.text.strip_edges()
	if seed_text.is_empty() or not seed_text.is_valid_int() or seed_text.length() > 10 or seed_text.to_int() < 0 or seed_text.to_int() > 2147483646:
		_show_error("Enter a seed from 0 to 2147483646.", seed_field)
		return
	if not _has_only_ascii_digits(seed_text):
		_show_error("Enter a seed from 0 to 2147483646.", seed_field)
		return
	(get_node("/root/StateController") as Node).configure_match(
		seed_text.to_int(),
		points_text.to_int(),
		gravity_text.to_float(),
		[player_one.text if not player_one.text.is_empty() else "Player 1", player_two.text if not player_two.text.is_empty() else "Player 2"]
	)
	var game := _levels[level.selected].scene.instantiate()
	_launching = true
	call_deferred("_switch_scene", game)


func _has_only_ascii_digits(text: String) -> bool:
	for character: String in text:
		if character < "0" or character > "9":
			return false
	return true


func _show_error(message: String, field: Control) -> void:
	if _audio._entries.has(572):
		_audio.play_cue(572)
	error_label.text = message
	field.grab_focus()


func _switch_scene(game: Node) -> void:
	var tree := get_tree()
	tree.root.add_child(game)
	tree.current_scene = game
	queue_free()
