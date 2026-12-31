extends Node

@export var world_profile: WorldProfile = preload("res://resources/world_profiles/16bit.tres")


func _enter_tree() -> void:
	if world_profile == null:
		push_error("A launch world profile is required.")
		return
	var world: BuildingSkylineGenerator = $GameViewportContainer/GameViewport/GameWorld
	var controller: GameController = $GameController
	var viewport: SubViewport = $GameViewportContainer/GameViewport
	var view = $ViewportController
	world.source_mode = world_profile.source
	world.neon_street = world_profile.neon_street
	if world_profile.classic_seed >= 0:
		world.random_seed = world_profile.classic_seed
	for layer: TileMapLayer in [world.get_node("Buildings"), world.get_node("Outlines"), world.get_node("Windows")]:
		layer.tile_set = world_profile.skyline_tiles
	if world_profile.classic_seed >= 0:
		world.get_node("Outlines").z_index = 0
		world.get_node("Windows").z_index = 2
	world.get_node("DayNight").tile_set = world_profile.celestial_tiles
	controller.classic_night = world_profile.classic_night
	controller.sixteen_bit = world_profile.sixteen_bit
	controller.biome = world_profile.biome
	controller.city_definition = world_profile.city_definition
	controller.initial_season = world_profile.initial_season
	if world_profile.camera_zoom_override > 0.0:
		controller.camera_zoom = world_profile.camera_zoom_override
	viewport.size = world_profile.viewport_size
	view.background_color = world_profile.background_color
	$Palette/EgaNightFilter.visible = world_profile.ega_night_filter
	if controller.shared_audio != null:
		controller.shared_audio.select_cues(world_profile.gameplay_cues)
	else:
		controller.get_node("AudioController").cue_set = world_profile.gameplay_cues
