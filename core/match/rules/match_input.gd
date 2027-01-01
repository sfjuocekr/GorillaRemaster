class_name MatchInput
extends RefCounted

## Decides what a key press does during a match. Stateless.
## The first rule that matches wins: an open confirmation, replay, help, the keys
## of the mode, restart and exit, and last the controls of the player who aims.


## Acts on a key press. Returns true when nothing else may use the event.
static func handle(event: InputEvent, game: GameController) -> bool:
	if not event is InputEventKey or not event.pressed or event.echo:
		return false
	if game.confirmation != GameController.Confirmation.NONE:
		_answer_confirmation(event, game)
		return true
	if game.phase == GameController.Phase.MATCH_OVER and event.is_action_pressed("replay"):
		if game.replay_available:
			game.start_match(game.match_seed, true)
		return true
	if game.phase == GameController.Phase.AIMING and event.is_action_pressed("help"):
		game.get_node("InterfaceController").toggle_help()
		return true
	if game.environment.handle(event):
		return true
	if event.is_action_pressed("restart") or event.is_action_pressed("menu_exit"):
		game.confirmation = GameController.Confirmation.RESTART if event.is_action_pressed("restart") else GameController.Confirmation.EXIT
		game._aim.clear()
		game._update_hud()
		return true
	if game.phase != GameController.Phase.AIMING:
		return false
	if event.is_action_pressed("appearance") and not game._visuals.bandanas.is_empty():
		game._visuals.bandanas[game.active_player_index].cycle()
		game._update_hud()
		return true
	return game._aim.handle(event, game)


static func _answer_confirmation(event: InputEvent, game: GameController) -> void:
	if event.is_action_pressed("confirm_no"):
		game.confirmation = GameController.Confirmation.NONE
		game._update_hud()
	elif event.is_action_pressed("confirm_yes"):
		var action := game.confirmation
		game.confirmation = GameController.Confirmation.NONE
		if action == GameController.Confirmation.RESTART:
			game.start_match()
		else:
			game._update_hud()
			game.exit_requested.emit()
