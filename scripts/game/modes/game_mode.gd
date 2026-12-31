class_name GameMode
extends Resource

## The scene contains the authored world, environment, appearances and gameplay overrides.
@export var label: String
@export var scene: PackedScene
@export var intro_scene: PackedScene
@export_enum("CGA", "EGA", "8-bit", "Rooftop Rivals", "Neon Rain", "Glassgarden", "Ember Steps", "Polar Harbor") var intro: int
@export var night: bool = false
@export var menu_cues: AudioCueSet
@export var intro_theme: AudioStream

func instantiate_match() -> Node:
	var match_scene := scene.instantiate()
	var controller := match_scene.get_node("GameController") as GameController
	controller.classic_night = night
	return match_scene


func validation_error() -> String:
	if label.strip_edges().is_empty() or scene == null or intro_scene == null or menu_cues == null:
		return "A mode needs a label, match scene, intro scene, and menu cues."
	if intro < 0 or intro > 7:
		return "Invalid intro for %s." % label
	if intro >= 3 and intro_theme == null:
		return "Missing intro theme for %s." % label
	return ""
