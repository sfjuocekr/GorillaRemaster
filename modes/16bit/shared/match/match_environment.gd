extends "res://modes/16bit/shared/match/match_component.gd"

const CityScenery := preload("res://modes/16bit/shared/city/city_scenery.gd")
const SeasonalData := preload("res://modes/16bit/shared/city/seasonal_data.gd")
## The city around the match: the City node of each world scene.
var scenery: CityScenery
@export var seasonal_data: SeasonalData
@export var audio_config: GameAudioConfig = preload("res://modes/16bit/shared/audio/district_audio.tres")
const INK := Color("241e43")
@onready var overlay: Node2D = $Overlay
var city_mask: ShaderMaterial

func setup(controller: GameController) -> void:
	super(controller)
	scenery = $City as CityScenery
	scenery.setup(self)
	game._visuals.wind_indicator.z_index = 101
	overlay.draw.connect(_draw_effects)
	game._audio.configure_district(audio_config, scenery.bell_pitch)


func refresh() -> void:
	hud.refresh(scenery.location(season), seasonal_data.tints[season], game.phase == game.Phase.AIMING,
		game.confirmation == game.Confirmation.NONE, game.phase == game.Phase.MATCH_OVER,
		game.active_player_index)


func season_label() -> String:
	return scenery.season_label


func particles_label() -> String:
	return scenery.particles_label


func load_environment() -> void:
	var city := game.building_generator
	game._audio.play_district_theme(season)
	game._visuals.set_sun_night(season == 3)
	game.get_node("../ViewportController").set_background_color(INK)
	if city_mask == null or city_mask.get_shader_parameter("destruction_mask") != city.destruction_texture:
		city_mask = city.create_destruction_material()
	bell = Vector2(460, 92)
	scenery.rebuild(season, city, city_mask)
	refresh()


func update_camera_view() -> void:
	var x := roundf(game._camera.position.x - game._camera_half_view().x)
	scenery.advance(0.0, x, motion, particles, game._camera_half_view().x * 2.0, game.wind)
	overlay.queue_redraw()
	hud.update_margins(game._camera.position + game._camera.offset, game._camera_half_view(), game._world_size.y)


func _draw_effects() -> void:
	var x := roundf(game._camera.position.x - game._camera_half_view().x)
	var half_view := game._camera_half_view()
	var bottom := game._camera.position.y + game._camera.offset.y + half_view.y
	x = game._camera.position.x + game._camera.offset.x - half_view.x
	overlay.draw_rect(Rect2(x, bottom - 14.0, half_view.x * 2.0, 14.0), INK)

func on_bell_hit() -> void:
	scenery.react_to_bell()

func on_match_impact() -> void:
	scenery.react_to_impact()

func advance_scenery(delta: float) -> void:
	var x := roundf(game._camera.position.x - game._camera_half_view().x)
	scenery.advance(delta, x, motion, particles, game._camera_half_view().x * 2.0, game.wind)
