class_name WorldProfile
extends Resource

## Match rules and audio shared by the standalone and menu launch paths.
@export var gameplay_cues: AudioCueSet
@export var sixteen_bit := false
@export_range(0, 3) var initial_season := 0
@export_range(0, 3) var biome := 0
@export var camera_zoom_override := 0.0


func apply(controller: GameController) -> void:
	controller.sixteen_bit = sixteen_bit
	controller.initial_season = initial_season
	controller.biome = biome
	if camera_zoom_override > 0.0:
		controller.camera_zoom = camera_zoom_override
	if controller.shared_audio:
		controller.shared_audio.select_cues(gameplay_cues)
	else:
		controller.get_node("AudioController").cue_set = gameplay_cues
