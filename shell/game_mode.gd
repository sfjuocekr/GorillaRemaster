class_name GameMode
extends Resource

## One entry in the mode menu. The scenes carry everything specific to the mode.
@export var label: String
@export var scene: PackedScene
@export var intro_scene: PackedScene
@export var menu_cues: AudioCueSet
## Short theme, played once when the mode is selected in the menu and again during its
## intro. Without it the menu and intro play the original cues.
@export var intro_theme: AudioStream
## Evens out how loud the intro theme is; see tools/measure_loudness.py.
@export_range(-24.0, 24.0, 0.5, "suffix:dB") var intro_volume_db: float = 0.0


func instantiate_match() -> Node:
	return scene.instantiate()


func validation_error() -> String:
	if label.strip_edges().is_empty() or scene == null or intro_scene == null or menu_cues == null:
		return "A mode needs a label, match scene, intro scene, and menu cues."
	return ""
