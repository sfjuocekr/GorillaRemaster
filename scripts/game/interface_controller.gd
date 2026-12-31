class_name InterfaceController
extends CanvasLayer

const FONT_SIZE: int = 24
const MARGIN: float = 24.0
const PANEL_HEIGHT: float = 120.0

var _controller: GameController
var _player_labels: Array[Label] = []
var _bandana_label: Label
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
	var canvas: Control = _build_hud()
	_build_confirmation_modal(canvas)
	_controller.state_changed.connect(_refresh)
	_controller.get_node("../ViewportController").playfield_scaled.connect(_position_sun)


func _position_sun(top: float, factor: int) -> void:
	var sun := _controller._visuals._sun
	var row := _score_label.get_line_height()
	_score_label.offset_bottom = MARGIN + _score_label.get_combined_minimum_size().y
	var clearance := _score_label.offset_bottom + row
	if _controller.sixteen_bit:
		clearance = 122.0
	# Keep a full tile of sky even when the score fits in the window margin.
	var inset := maxf(8.0, ceilf((clearance - top) / (factor * _controller._camera.zoom.y)))
	sun.position.y = inset



func _build_hud() -> Control:
	var canvas: Control = Control.new()
	canvas.name = "WindowHUD"
	canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(canvas)
	_player_labels = [
		_make_label(canvas, "PlayerOneHud", false, false),
		_make_label(canvas, "PlayerTwoHud", true, false),
	]
	_bandana_label = _make_label(canvas, "BandanaHud", true, true)
	_bandana_label.anchor_left = 2.0 / 3.0
	_bandana_label.hide()
	_round_label = _make_label(canvas, "RoundHud", false, true)
	if _controller.sixteen_bit:
		for label: Label in [_round_label, _bandana_label]:
			label.offset_bottom = -4
			label.add_theme_font_size_override("font_size", 21)
	_score_label = _make_label(canvas, "ScoreHud", false, false)
	var top_labels: Array[Label] = [_player_labels[0], _score_label, _player_labels[1]]
	for index: int in range(top_labels.size()):
		var top_label: Label = top_labels[index]
		top_label.anchor_left = float(index) / float(top_labels.size())
		top_label.anchor_right = float(index + 1) / float(top_labels.size())
	_round_label.anchor_right = 1.0 / 3.0
	_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_match_label = _make_label(canvas, "MatchHud", false, true)
	_match_label.anchor_left = 1.0 / 3.0
	_match_label.anchor_right = 2.0 / 3.0
	_match_label.offset_bottom -= 32.0
	_match_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_replay_label = _make_label(canvas, "ReplayHud", false, true)
	_replay_label.anchor_left = 1.0 / 3.0
	_replay_label.anchor_right = 2.0 / 3.0
	_replay_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if _controller.building_generator.source_mode == 0:
		for label: Label in [_round_label, _match_label, _replay_label]:
			label.add_theme_color_override("font_shadow_color", Color.BLACK)
			label.add_theme_constant_override("shadow_offset_x", 0)
			label.add_theme_constant_override("shadow_offset_y", 0)
			label.add_theme_constant_override("shadow_outline_size", 4)
	_message_label = _make_label(canvas, "MessageOverlay", false, false)
	_message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_message_label.text = "GORILLA HIT!"
	var backdrop := StyleBoxFlat.new()
	backdrop.content_margin_left = 16
	backdrop.content_margin_right = 16
	backdrop.content_margin_top = 8
	backdrop.content_margin_bottom = 8
	_message_label.add_theme_stylebox_override("normal", backdrop)
	_message_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_message_label.hide()
	return canvas


func _build_confirmation_modal(canvas: Control) -> void:
	_confirmation_panel = ColorRect.new()
	_confirmation_panel.name = "ConfirmationPanel"
	_confirmation_panel.color = Color.BLACK if _controller.building_generator.source_mode == 0 else Color(0.0, 0.0, 0.0, 0.94)
	_confirmation_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	canvas.add_child(_confirmation_panel)
	_confirmation_panel.set_anchors_preset(Control.PRESET_CENTER)
	_confirmation_panel.offset_left = -240.0
	_confirmation_panel.offset_right = 240.0
	_confirmation_panel.offset_top = -80.0
	_confirmation_panel.offset_bottom = 80.0
	_confirmation_label = _make_label(_confirmation_panel, "ConfirmationText", false, false)
	_confirmation_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_confirmation_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_confirmation_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_confirmation_panel.hide()


func _make_label(canvas: Control, label_name: String, right: bool, bottom: bool) -> Label:
	var label: Label = Label.new()
	label.name = label_name
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(label)
	label.anchor_left = 0.5 if right else 0.0
	label.anchor_right = 1.0 if right else 0.5
	label.anchor_top = 1.0 if bottom else 0.0
	label.anchor_bottom = 1.0 if bottom else 0.0
	label.offset_left = MARGIN
	label.offset_right = -MARGIN
	label.offset_top = -MARGIN - PANEL_HEIGHT if bottom else MARGIN
	label.offset_bottom = -MARGIN if bottom else MARGIN + PANEL_HEIGHT
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if right else HORIZONTAL_ALIGNMENT_LEFT
	label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM if bottom else VERTICAL_ALIGNMENT_TOP
	label.add_theme_font_size_override("font_size", FONT_SIZE)
	if _controller.building_generator.source_mode == 0:
		label.add_theme_font_override("font", preload("res://scripts/game/config/cga.gd").pixel_font())
	label.add_theme_color_override("font_color", preload("res://scripts/game/config/cga.gd").ink(_controller.classic_night) if _controller.building_generator.source_mode == 0 else Color.WHITE)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 2)
	return label


func _refresh() -> void:
	if _controller.player_one == null or _controller.player_two == null:
		return
	var players: Array[PlayerState] = [_controller.player_one, _controller.player_two]
	for index: int in range(players.size()):
		var state: PlayerState = players[index]
		_player_labels[index].text = state.player_name.to_upper()
		if index == _controller.active_player_index and _controller.phase != GameController.Phase.MATCH_OVER:
			_player_labels[index].text += "\nANGLE %02.0f\nVELOCITY %03.0f" % [state.angle_degrees, state.velocity]
	_bandana_label.visible = _controller._is_8bit and _controller.phase == GameController.Phase.AIMING and _controller.confirmation == GameController.Confirmation.NONE
	if _bandana_label.visible:
		var bandana := _controller._visuals.bandanas[_controller.active_player_index]
		_bandana_label.text = "[B] BANDANA  " + bandana.NAMES[bandana.style]
	_round_label.text = "ROUND %d/%d" % [_controller.round_number, _controller.round_count]
	_score_label.text = "%d - %d" % [players[0].score, players[1].score]
	_match_label.text = ""
	var backdrop := _message_label.get_theme_stylebox("normal") as StyleBoxFlat
	backdrop.bg_color = _controller.get_node("../Background").color
	_message_label.visible = _controller.phase == GameController.Phase.VICTORY_DANCE or _controller.phase == GameController.Phase.ROUND_PAUSE
	if _controller.phase == GameController.Phase.MATCH_OVER:
		if players[0].score == players[1].score:
			_match_label.text = "MATCH DRAW"
		else:
			var winner: PlayerState = players[0] if players[0].score > players[1].score else players[1]
			_match_label.text = "%s WINS" % winner.player_name.to_upper()
	_replay_label.visible = not _controller.sixteen_bit and _controller.phase == GameController.Phase.MATCH_OVER and _controller.confirmation == GameController.Confirmation.NONE
	_replay_label.text = "[T] SAME ROOFS  /  [R] RESTART" if _controller.replay_available else "[R] RESTART"
	_confirmation_panel.visible = _controller.confirmation != GameController.Confirmation.NONE
	if _controller.confirmation == GameController.Confirmation.RESTART:
		_confirmation_label.text = "RESTART MATCH?\nY / N"
	elif _controller.confirmation == GameController.Confirmation.EXIT:
		_confirmation_label.text = "RETURN TO MENU?\nY / N"
