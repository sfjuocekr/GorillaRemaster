extends Control

const Bandana := preload("res://scripts/game/bandana.gd")
var _intro_bandanas: Array[Bandana] = []
var _bandana_hint := Label.new()

const LivingCity := preload("res://scripts/rivals/living_city.gd")
var _city_intro := AudioStreamPlayer.new()
var _intro_kind := -1
var _title := preload("res://scripts/rivals/city_title.gd").new()
const THEMES := [preload("res://assets/biomes/rivals.ogg"), preload("res://assets/biomes/neon.ogg"),
	LivingCity.INTRO[0], LivingCity.INTRO[1], LivingCity.INTRO[2]]
var _rgb_filter := preload("res://scenes/prototype/cga_rgb_filter.tscn").instantiate()
const NEON := "16-bit · Neon Rain"
const Defaults = preload("res://scripts/game/config/game_defaults.gd")

enum Intro { CGA, EGA, NES, RIVALS, NEON_RAIN, GLASSGARDEN, EMBER, POLAR }

class LevelData:
	var label: String
	var scene: PackedScene
	var intro: Intro
	var four_color: bool

	func _init(level_label: String, level_scene: PackedScene, level_intro: Intro, use_cga := false) -> void:
		label = level_label
		scene = level_scene
		intro = level_intro
		four_color = use_cga


var _levels: Array[LevelData] = [
	LevelData.new("CGA · Day", preload("res://scenes/prototype/prototype_CGA_RGB.tscn"), Intro.CGA, true),
	LevelData.new("CGA · Night", preload("res://scenes/prototype/prototype_CGA.tscn"), Intro.CGA),
	LevelData.new("EGA", preload("res://scenes/prototype/prototype_EGA.tscn"), Intro.EGA),
	LevelData.new("EGA · CGA Palette", preload("res://scenes/prototype/prototype_EGA_CGA.tscn"), Intro.EGA, true),
	LevelData.new("8-bit", preload("res://scenes/prototype/prototype_8bit.tscn"), Intro.NES),
	LevelData.new("16-bit · Rooftop Rivals", preload("res://scenes/prototype/prototype_16bit.tscn"), Intro.RIVALS),
	LevelData.new(NEON, preload("res://scenes/prototype/prototype_neon.tscn"), Intro.NEON_RAIN),
	LevelData.new("16-bit · Glassgarden", preload("res://scenes/prototype/prototype_glassgarden.tscn"), Intro.GLASSGARDEN),
	LevelData.new("16-bit · Ember Steps", preload("res://scenes/prototype/prototype_ember.tscn"), Intro.EMBER),
	LevelData.new("16-bit · Polar Harbor", preload("res://scenes/prototype/prototype_polar.tscn"), Intro.POLAR),
]

const INTRO_LINES: Array[int] = [638, 643, 648, 653, 659, 663, 659, 663, 659, 663, 659, 663]
const INTRO_INITIAL_REST: float = 1.0
const INTRO_MELODY_REST: float = 0.3
const INTRO_DANCE_REST: float = 0.1

@onready var _audio: AudioController = $AudioController
var _intro_panel: ColorRect
var _intro_sprites: Array[Sprite2D] = []
var _intro_step: int = -1
var _intro_remaining: float = 0.0
var view_intro: Button

var player_one: LineEdit
var player_two: LineEdit
var points: LineEdit
var gravity: LineEdit
var seed_field: LineEdit
var confirmation_panel: ColorRect
var _modal_backdrop: Control
var _confirming_exit: bool = false
var level: OptionButton
var play: Button
var error_label: Label
var _launching: bool = false


func _ready() -> void:
	_build_theme()
	_build_form()
	_build_confirmation_modal()
	_build_intro()
	_city_intro.volume_db = -8
	add_child(_city_intro)
	level.item_selected.connect(_on_level_selected)
	_audio.play_cue(689)


func _on_level_selected(index: int) -> void:
	var previous := _audio.cue_set
	if _levels[index].intro >= Intro.NES:
		_audio.select_cues(preload("res://resources/audio/8bit_menu_cues.tres"))
	else:
		_audio.select_cues(preload("res://resources/audio/classic_menu_cues.tres"))
	if previous != _audio.cue_set:
		_audio.play_cue(689)


func _build_theme() -> void:
	var theme_resource := Theme.new()
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["DejaVu Sans Mono", "Liberation Mono", "Courier New", "monospace"])
	theme_resource.default_font = font
	theme_resource.default_font_size = 24
	set_theme(theme_resource)


func _build_form() -> void:
	var background := ColorRect.new()
	background.color = Color.BLACK
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	add_child(scroll)
	var center := CenterContainer.new()
	center.custom_minimum_size = Vector2(740, 650)
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(center)
	var form := VBoxContainer.new()
	form.custom_minimum_size.x = 700
	form.add_theme_constant_override("separation", 14)
	center.add_child(form)
	var title := Label.new()
	title.text = "GORILLA.BAS: REASSEMBLED!"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", Color8(85, 255, 255))
	form.add_child(title)
	var help := Label.new()
	help.text = "SETUP   [TAB: NEXT FIELD]"
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	help.visible_characters = 0  # Keep the original label's layout space.
	form.add_child(help)
	player_one = _add_field(form, "Name of Player 1 (Default = 'Player 1')", "Player 1", 10)
	player_two = _add_field(form, "Name of Player 2 (Default = 'Player 2')", "Player 2", 10)
	points = _add_field(form, "Play to how many total points (Default = %d)" % Defaults.ROUND_COUNT, str(Defaults.ROUND_COUNT), 2)
	gravity = _add_field(form, "Gravity in Meters/Sec (Earth = %s)" % str(Defaults.GRAVITY), str(Defaults.GRAVITY), 0)
	var level_label := Label.new()
	level_label.text = "Level"
	level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	form.add_child(level_label)
	level = OptionButton.new()
	level.name = "Level"
	level.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	for item: LevelData in _levels:
		level.add_item(item.label)
	form.add_child(level)
	error_label = Label.new()
	error_label.name = "Error"
	error_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	error_label.add_theme_color_override("font_color", Color8(255, 85, 85))
	error_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	form.add_child(error_label)
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	seed_field = _add_field(form, "Match seed (0–2147483646)", str(rng.randi_range(0, 2147483646)), 10)
	seed_field.name = "Seed"
	view_intro = Button.new()
	view_intro.name = "ViewIntro"
	view_intro.text = "V / View Intro"
	view_intro.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	view_intro.pressed.connect(_on_view_intro_pressed)
	form.add_child(view_intro)
	_add_play_spacer(form, "PlaySpacerAbove")
	play = Button.new()
	play.name = "Play"
	play.text = "P / Play Game"
	play.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	play.pressed.connect(_on_play_pressed)
	form.add_child(play)
	_add_play_spacer(form, "PlaySpacerBelow")
	var footer := Label.new()
	footer.name = "ControlsFooter"
	footer.text = "LEFT / RIGHT = AIM   UP / DOWN = POWER\nSPACE / ENTER = FIRE\n\nR RESTART / E EXIT"
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	form.add_child(footer)


func _build_confirmation_modal() -> void:
	_modal_backdrop = Control.new()
	_modal_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_modal_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_modal_backdrop)
	confirmation_panel = ColorRect.new()
	confirmation_panel.name = "ConfirmationPanel"
	confirmation_panel.color = Color.BLACK
	confirmation_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_modal_backdrop.add_child(confirmation_panel)
	confirmation_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var confirmation_label := Label.new()
	confirmation_label.text = "Exit Game?\nY / N"
	confirmation_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	confirmation_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	confirmation_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	confirmation_panel.add_child(confirmation_label)
	_modal_backdrop.hide()


func _build_intro() -> void:
	_intro_panel = ColorRect.new()
	_intro_panel.name = "IntroPanel"
	_intro_panel.color = Color.BLACK
	_intro_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_intro_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_intro_panel)
	_intro_panel.add_child(_title)
	_title.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var content := VBoxContainer.new()
	content.name = "IntroContent"
	content.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	content.offset_left = -350
	content.offset_right = 350
	content.offset_top = -150
	content.offset_bottom = 150
	_intro_panel.add_child(content)
	var heading := Label.new()
	heading.name = "IntroHeading"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(heading)
	var stage := Control.new()
	stage.custom_minimum_size = Vector2(700, 180)
	content.add_child(stage)
	for index: int in range(2):
		var sprite := Sprite2D.new()
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sprite.hframes = 3
		sprite.position = Vector2(270 + index * 160, 90)
		sprite.scale = Vector2(4, 4)
		stage.add_child(sprite)
		var wrap := Node2D.new()
		wrap.position = Vector2(-16, -16)
		sprite.add_child(wrap)
		var bandana := Bandana.new()
		wrap.add_child(bandana)
		bandana.setup(index)
		_intro_bandanas.append(bandana)
		_intro_sprites.append(sprite)
	_bandana_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_bandana_hint.text = "BANDANAS    [1] PLAYER 1    [2] PLAYER 2"
	content.add_child(_bandana_hint)
	_intro_panel.add_child(_rgb_filter)
	_intro_panel.hide()


func _on_view_intro_pressed() -> void:
	if _launching or _confirming_exit or _intro_step >= 0:
		return
	_audio.stop_all()
	var heading: Label = _intro_panel.get_node("IntroContent/IntroHeading")
	heading.text = "Q B A S I C   G O R I L L A S\n\nSTARRING:\n%s AND %s" % [player_one.text if not player_one.text.is_empty() else "Player 1", player_two.text if not player_two.text.is_empty() else "Player 2"]
	_rgb_filter.visible = _levels[level.selected].four_color
	var mode := _levels[level.selected].intro
	var is_8bit := mode >= Intro.NES
	var texture: Texture2D = preload("res://assets/8bit/textures/nes-atlas.svg") if is_8bit else load("res://assets/gorilla-bas-extract/textures/gorilla-%s-sheet.png" % ("cga" if mode == Intro.CGA else "ega"))
	_intro_panel.color = Color.BLACK
	if mode >= Intro.RIVALS:
		_intro_panel.color = Color("241e43")
		heading.text = heading.text.replace("Q B A S I C   G O R I L L A S", "N E O N   R A I N" if _levels[level.selected].label == NEON else "R O O F T O P   R I V A L S")
		texture = preload("res://assets/16bit/rivals.png")
	for index: int in range(_intro_sprites.size()):
		var sprite: Sprite2D = _intro_sprites[index]
		sprite.texture = texture
		sprite.vframes = 1 if is_8bit else 2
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
		sprite.frame_coords = Vector2i(frame, _intro_sprites.find(sprite))


func _add_play_spacer(form: VBoxContainer, spacer_name: String) -> void:
	var spacer := Control.new()
	spacer.name = spacer_name
	spacer.focus_mode = Control.FOCUS_NONE
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spacer.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	spacer.custom_minimum_size.y = get_theme_default_font().get_height(get_theme_default_font_size())
	form.add_child(spacer)


func _add_field(form: VBoxContainer, prompt: String, initial: String, limit: int) -> LineEdit:
	var label := Label.new()
	label.text = prompt
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	form.add_child(label)
	var field := LineEdit.new()
	field.text = initial
	field.max_length = limit
	field.accessibility_name = prompt
	field.alignment = HORIZONTAL_ALIGNMENT_CENTER
	field.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	form.add_child(field)
	var font := field.get_theme_font("font")
	var font_size := field.get_theme_font_size("font_size")
	var normal := field.get_theme_stylebox("normal")
	var focus := field.get_theme_stylebox("focus")
	var margins := maxf(normal.get_minimum_size().x, focus.get_minimum_size().x)
	field.custom_minimum_size.x = ceilf(font.get_string_size("0000000000", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x + margins + 8.0)
	return field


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
			_intro_bandanas[int(event.keycode == KEY_2)].cycle()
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
