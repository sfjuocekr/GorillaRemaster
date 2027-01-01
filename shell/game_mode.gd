class_name GameMode
extends Resource

## One entry in the mode menu. The scenes carry everything specific to the mode.
@export var label: String
@export var scene: PackedScene
@export var intro_scene: PackedScene
@export var menu_cues: AudioCueSet
## Music for the intro. Without it the intro plays the original cues.
@export var intro_theme: AudioStream


func instantiate_match() -> Node:
	return scene.instantiate()


func validation_error() -> String:
	if label.strip_edges().is_empty() or scene == null or intro_scene == null or menu_cues == null:
		return "A mode needs a label, match scene, intro scene, and menu cues."
	return ""
