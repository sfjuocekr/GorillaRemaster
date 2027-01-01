class_name ModeEnvironment
extends Node2D

## What surrounds a match in one mode: scenery, music, sounds and extra controls.
## Each world scene contains one. This base plays the original game's sounds;
## modes extend it with their own behavior. It never changes the rules of a match.

var game: GameController


func setup(controller: GameController) -> void:
	game = controller


## A new match is about to build its first round.
func begin_match() -> void:
	pass


## The city is built and the gorillas stand in place.
func begin_round() -> void:
	pass


## Runs every frame, also while a confirmation is open.
func tick(_delta: float) -> void:
	pass


## Return true to keep a key press from reaching the match controls.
func handle(_event: InputEvent) -> bool:
	return false


## Keys this mode adds to the help panel. Aiming, throwing, restart and exit are always shown.
func help_lines() -> PackedStringArray:
	return PackedStringArray() if game._visuals.bandanas.is_empty() else PackedStringArray(["[B] BANDANA"])


## Shown in the corner while aiming. Leave it empty if the mode shows the hint elsewhere.
func keys_hint() -> String:
	return "[H] KEYS"


## For modes with music: M and N switch music and effects while aiming.
func toggle_audio(event: InputEvent) -> bool:
	if event.is_action_pressed("music"):
		game._audio.set_music_enabled(not game._audio.music_enabled)
	elif event.is_action_pressed("sound"):
		game._audio.set_sound_enabled(not game._audio.sound_enabled)
	else:
		return false
	return true


func audio_help() -> String:
	return "[M] MUSIC %s    [N] FX %s" % [on_off(game._audio.music_enabled), on_off(game._audio.sound_enabled)]


func on_off(value: bool) -> String:
	return "ON" if value else "OFF"


func launch(_state: PlayerState) -> void:
	game._audio.play_cue(AudioKeys.GAMEPLAY_LAUNCH)


func banana_apex() -> void:
	pass


func banana_moved(_from: Vector2, _to: Vector2) -> void:
	pass


func building_hit() -> void:
	game._audio.play_cue(AudioKeys.GAMEPLAY_BUILDING_HIT)


## Any impact, on a building or a gorilla.
func impact(_center: Vector2) -> void:
	pass


func victory_pose(step: int) -> void:
	game._audio.play_cue(AudioKeys.GAMEPLAY_VICTORY_A if step % 2 == 0 else AudioKeys.GAMEPLAY_VICTORY_B)


## The camera zoom changed outside the normal frame update.
func update_camera_view() -> void:
	pass


func shakes_camera() -> bool:
	return true


## Ambient phase (AmbientPhase.Phase) for this match. Stored as the "ambient_phase" key
## in match snapshots. The default is DAY; modes with a time of day override it.
func ambient_phase() -> int:
	return AmbientPhase.Phase.DAY
