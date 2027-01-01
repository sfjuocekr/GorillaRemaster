class_name WorldProfile
extends Resource

## Match sounds and HUD style of one mode, for the standalone and menu launch paths.
@export var gameplay_cues: AudioCueSet
@export var hud_theme: Theme


func apply(controller: GameController) -> void:
	controller.get_node("InterfaceController").hud_theme = hud_theme
	if controller.shared_audio:
		controller.shared_audio.select_cues(gameplay_cues)
	else:
		controller.get_node("AudioController").cue_set = gameplay_cues
