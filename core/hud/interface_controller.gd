class_name InterfaceController
extends CanvasLayer

const COMMON_KEYS := "ARROWS  AIM / POWER     SPACE  THROW     [R] RESTART     [E] EXIT"
## Margins and opacity of the boxes behind the text; the mode's background gives the color.
const TEXT_BACKGROUND: StyleBoxFlat = preload("res://core/hud/text_background.tres")
const CONFIRMATION_PANEL := preload("res://core/hud/confirmation_panel.tscn")
## Labels and panels of the mode. HudLabel constants may set sun_clearance (pixels kept
## free above the sun) and footer_margin (small labels close to the bottom edge).
var hud_theme: Theme
var text_background: StyleBoxFlat = TEXT_BACKGROUND.duplicate()
var _margin: float

var _controller: GameController
var _player_labels: Array[Label] = []
var _keys_label: Label
var _help_label: Label
var _round_label: Label
var _score_label: Label
var _match_label: Label
var _replay_label: Label
var _message_label: Label
var _confirmation_panel: ColorRect
var _confirmation_label: Label


func _ready() -> void:
	_controller = get_parent() as GameController
	if _controller == null:
		push_error("InterfaceController requires a GameController parent.")
		return
	$WindowHUD.theme = hud_theme
	_margin = $WindowHUD.theme.get_constant("margin", "HudLabel")
	var canvas: Control = _build_hud()
	_build_confirmation_modal(canvas)


## Colors the boxes behind all match text. Keeps the opacity of text_background.tres.
func set_text_background(color: Color) -> void:
	text_background.bg_color = Color(color, TEXT_BACKGROUND.bg_color.a)
	if _confirmation_panel:
		_confirmation_panel.color = text_background.bg_color


## Puts the box of this mode behind a label.
func add_text_background(label: Label) -> void:
	label.add_theme_stylebox_override("normal", text_background)


func toggle_help() -> void:
	_help_label.visible = not _help_label.visible


func _position_sun(top: float, factor: int) -> void:
	var sun := _controller._visuals._sun
	var row := _score_label.get_line_height()
	_score_label.offset_bottom = _margin + _score_label.get_combined_minimum_size().y
	var clearance := _score_label.offset_bottom + row
	if hud_theme.has_constant("sun_clearance", "HudLabel"):
		clearance = hud_theme.get_constant("sun_clearance", "HudLabel")
	# Keep a full tile of sky even when the score fits in the window margin.
	var inset := maxf(8.0, ceilf((clearance - top) / (factor * _controller._camera.zoom.y)))
	sun.position.y = inset + sun.region_rect.size.y * 0.5



func _build_hud() -> Control:
	var canvas: Control = $WindowHUD
	canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_player_labels = [
		_make_label(canvas, "PlayerOneHud", false, false),
		_make_label(canvas, "PlayerTwoHud", true, false),
	]
	_keys_label = _make_label(canvas, "KeysHud", true, true)
	_keys_label.hide()
	_help_label = canvas.get_node("HelpHud")
	_help_label.theme_type_variation = "HudHelp"
	# Each mode leaves room for its wind arrow below the panel.
	_help_label.offset_top = -_help_label.get_theme_constant("bottom_margin")
	_help_label.offset_bottom = _help_label.offset_top
	_round_label = _make_label(canvas, "RoundHud", false, true)
	var compact := hud_theme.has_constant("footer_margin", "HudLabel")
	if compact:
		for label: Label in [_round_label, _keys_label]:
			label.offset_bottom = -hud_theme.get_constant("footer_margin", "HudLabel")
			label.theme_type_variation = "HudSmallLabel"
	_score_label = _make_label(canvas, "ScoreHud", false, false)
	_center(_score_label)
	_match_label = _make_label(canvas, "MatchHud", false, true)
	_center(_match_label)
	_replay_label = _make_label(canvas, "ReplayHud", false, true)
	_center(_replay_label)
	for label: Label in [_round_label, _match_label, _replay_label]:
		label.theme_type_variation = "HudSmallLabel" if compact and label == _round_label else "HudBottomLabel"
	# Stack the result on the prompt without letting their backgrounds overlap.
	_match_label.offset_bottom -= _replay_label.get_line_height() + text_background.expand_margin_top + text_background.expand_margin_bottom
	_match_label.offset_top = _match_label.offset_bottom
	_message_label = _make_label(canvas, "MessageOverlay", false, false)
	_message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_message_label.text = "GORILLA HIT!"
	_message_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_message_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_message_label.grow_vertical = Control.GROW_DIRECTION_BOTH
	_message_label.hide()
	for label: Label in canvas.find_children("*", "Label", false, false):
		add_text_background(label)
	return canvas


func _build_confirmation_modal(canvas: Control) -> void:
	_confirmation_panel = CONFIRMATION_PANEL.instantiate()
	canvas.add_child(_confirmation_panel)
	_confirmation_panel.color = text_background.bg_color
	_confirmation_panel.set_anchors_preset(Control.PRESET_CENTER)
	_confirmation_panel.offset_left = -240.0
	_confirmation_panel.offset_right = 240.0
	_confirmation_panel.offset_top = -80.0
	_confirmation_panel.offset_bottom = 80.0
	_confirmation_label = _confirmation_panel.get_node("ConfirmationText")
	_confirmation_label.theme_type_variation = "HudLabel"
	_confirmation_panel.hide()


func _make_label(canvas: Control, label_name: String, right: bool, bottom: bool) -> Label:
	var label: Label = canvas.get_node_or_null(label_name) as Label
	if label == null:
		label = Label.new()
		label.name = label_name
		canvas.add_child(label)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Labels hug their text, so the background is only as large as the words.
	label.anchor_left = 1.0 if right else 0.0
	label.anchor_right = label.anchor_left
	label.anchor_top = 1.0 if bottom else 0.0
	label.anchor_bottom = 1.0 if bottom else 0.0
	label.offset_left = -_margin if right else _margin
	label.offset_right = label.offset_left
	label.offset_top = -_margin if bottom else _margin
	label.offset_bottom = label.offset_top
	label.grow_horizontal = Control.GROW_DIRECTION_BEGIN if right else Control.GROW_DIRECTION_END
	label.grow_vertical = Control.GROW_DIRECTION_BEGIN if bottom else Control.GROW_DIRECTION_END
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if right else HORIZONTAL_ALIGNMENT_LEFT
	label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM if bottom else VERTICAL_ALIGNMENT_TOP
	label.theme_type_variation = "HudLabel"
	return label


func _center(label: Label) -> void:
	label.anchor_left = 0.5
	label.anchor_right = 0.5
	label.offset_left = 0.0
	label.offset_right = 0.0
	label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _refresh() -> void:
	if _controller.player_one == null or _controller.player_two == null:
		return
	var players: Array[PlayerState] = [_controller.player_one, _controller.player_two]
	for index: int in range(players.size()):
		var state: PlayerState = players[index]
		_player_labels[index].text = state.player_name.to_upper()
		if index == _controller.active_player_index and _controller.phase != GameController.Phase.MATCH_OVER:
			_player_labels[index].text += "\nANGLE %02.0f\nVELOCITY %03.0f" % [state.angle_degrees, state.velocity]
	var aiming := _controller.phase == GameController.Phase.AIMING and _controller.confirmation == GameController.Confirmation.NONE
	var hints := PackedStringArray()
	if not _controller.environment.keys_hint().is_empty():
		hints.append(_controller.environment.keys_hint())
	if not _controller._visuals.bandanas.is_empty():
		var bandana := _controller._visuals.bandanas[_controller.active_player_index]
		hints.append("[B] BANDANA  " + bandana.NAMES[bandana.style])
	_keys_label.text = "    ".join(hints)
	_keys_label.visible = aiming and not hints.is_empty()
	var help := _controller.environment.help_lines()
	help.append(COMMON_KEYS)
	_help_label.text = "\n".join(help)
	if not aiming:
		_help_label.hide()
	_round_label.text = "ROUND %d/%d" % [_controller.round_number, _controller.gameplay_values().round_count]
	_score_label.text = "%d - %d" % [players[0].score, players[1].score]
	_match_label.text = ""
	_message_label.visible = (_controller.phase == GameController.Phase.VICTORY_DANCE or _controller.phase == GameController.Phase.ROUND_PAUSE) \
		and _controller.confirmation == GameController.Confirmation.NONE
	if _controller.phase == GameController.Phase.MATCH_OVER:
		if players[0].score == players[1].score:
			_match_label.text = "MATCH DRAW"
		else:
			var winner: PlayerState = players[0] if players[0].score > players[1].score else players[1]
			_match_label.text = "%s WINS" % winner.player_name.to_upper()
	_match_label.visible = not _match_label.text.is_empty()
	_round_label.visible = _controller.phase != GameController.Phase.MATCH_OVER
	_replay_label.text = _controller.replay_prompt()
	_replay_label.visible = not _replay_label.text.is_empty()
	_confirmation_panel.visible = _controller.confirmation != GameController.Confirmation.NONE
	if _controller.confirmation == GameController.Confirmation.RESTART:
		_confirmation_label.text = "RESTART MATCH?\nY / N"
	elif _controller.confirmation == GameController.Confirmation.EXIT:
		_confirmation_label.text = "RETURN TO MENU?\nY / N"
