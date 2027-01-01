extends "res://modes/16bit/shared/match_component.gd"

const LivingCity := preload("res://modes/16bit/shared/living_city/living_city.gd")
const RooftopRivals := preload("res://modes/16bit/rooftop_rivals/rooftop_rivals.gd")
const CityScenery := preload("res://modes/16bit/shared/city_scenery.gd")
var scenery: CityScenery
var rivals: RooftopRivals
var living: LivingCity
const NeonRain := preload("res://modes/16bit/neon_rain/neon_rain.gd")
var neon: NeonRain
const SeasonalData := preload("res://modes/16bit/shared/seasonal_data.gd")
const NAMES := ["SPRING   /   CANAL ROW", "SUMMER   /   SUNSET BEACH", "AUTUMN   /   IRON WHARF", "WINTER   /   CLOCK HILL"]
@export var seasonal_data: SeasonalData
@export var audio_config: GameAudioConfig = preload("res://modes/16bit/shared/audio/district_audio.tres")
const INK := Color("241e43")
@onready var overlay: Node2D = $Overlay
var city_mask: ShaderMaterial

func setup(controller: GameController) -> void:
	super(controller)
	scenery = $City as CityScenery
	living = scenery as LivingCity
	neon = scenery as NeonRain
	rivals = scenery as RooftopRivals
	if rivals:
		rivals.game = game
		rivals.match_view = self
	game._visuals.wind_indicator.z_index = 101
	overlay.draw.connect(_draw_effects)
	game._audio.configure_district(audio_config, [1.32, 1.08, .72][living.kind] if living else 1.0)


func refresh() -> void:
	var title: String = LivingCity.TITLES[living.kind].to_upper() if living else "NEON RAIN"
	var location: String = title + "   /   " + neon.PHASES[season] if neon else NAMES[season]
	hud.refresh(location, seasonal_data.tints[season], game.phase == game.Phase.AIMING,
		game.confirmation == game.Confirmation.NONE, game.phase == game.Phase.MATCH_OVER,
		game.active_player_index, motion, particles,
		game._audio.music_enabled, game._audio.sound_enabled, neon != null, living != null)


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

func effect_living_kind() -> int:
	return living.kind if living else -1
