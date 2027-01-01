extends GdUnitTestSuite

## Dynamic wind: small gusts that depend on where the banana is.
## Design: design/quick-specs/dynamic-wind.md

const SEED := 18
const STRENGTH := 1.0
const SIZE := 320.0
const WORLD := Rect2(0, -600, 1280, 1080)
const SAMPLE_STEP := 20
const ORIGINAL_MODES: Array[String] = [
	"res://modes/classic/cga/prototype_CGA.tscn",
	"res://modes/classic/cga/night/prototype_CGA_night.tscn",
	"res://modes/classic/ega/prototype_EGA.tscn",
	"res://modes/classic/ega/night/prototype_EGA_night.tscn",
]
const GUSTY_MODES: Array[String] = [
	"res://modes/8bit/prototype_8bit.tscn",
	"res://modes/16bit/rooftop_rivals/prototype_16bit.tscn",
	"res://modes/16bit/neon_rain/prototype_neon.tscn",
	"res://modes/16bit/glassgarden/prototype_glassgarden.tscn",
	"res://modes/16bit/ember_steps/prototype_ember.tscn",
	"res://modes/16bit/polar_harbor/prototype_polar.tscn",
]
const EIGHT_BIT := GUSTY_MODES[0]


func test_same_seed_gives_the_same_gusts() -> void:
	assert_array(_sample(_gusts(SEED, STRENGTH))).is_equal(_sample(_gusts(SEED, STRENGTH)))


func test_another_seed_gives_other_gusts() -> void:
	assert_array(_sample(_gusts(SEED, STRENGTH))).is_not_equal(_sample(_gusts(SEED + 1, STRENGTH)))


func test_gusts_blow_both_ways_within_their_strength() -> void:
	for strength: float in [STRENGTH, 3.0]:
		var samples := _sample(_gusts(SEED, strength))

		assert_float(samples.max()).is_greater(0.0).is_less_equal(strength)
		assert_float(samples.min()).is_less(0.0).is_greater_equal(-strength)


func test_zero_strength_is_calm() -> void:
	for value: float in _sample(_gusts(SEED, 0.0)):
		assert_float(value).is_equal(0.0)


func test_only_later_eras_have_gusts() -> void:
	for path: String in ORIGINAL_MODES:
		assert_float(_game(path).building_generator.layout.gust_strength).is_equal(0.0)
	for path: String in GUSTY_MODES:
		assert_float(_game(path).building_generator.layout.gust_strength).is_greater(0.0)


func test_flight_repeats_for_the_same_seed() -> void:
	var game := _game(EIGHT_BIT)

	assert_array(_fly(game, 1.0 / 60.0)).is_equal(_fly(game, 1.0 / 60.0))


func test_gusts_bend_the_flight_a_little() -> void:
	var game := _game(EIGHT_BIT)
	var gusty: Vector2 = _fly(game, 1.0 / 60.0)[-1]
	game.gusts.configure(0, 0.0, SIZE)

	var calm: Vector2 = _fly(game, 1.0 / 60.0, false)[-1]

	assert_float(absf(gusty.x - calm.x)).is_between(0.1, 20.0)


func test_frame_rate_does_not_change_the_flight() -> void:
	var game := _game(EIGHT_BIT)
	var slow: Vector2 = _fly(game, 1.0 / 30.0)[-1]

	var fast: Vector2 = _fly(game, 1.0 / 120.0)[-1]

	assert_float(slow.distance_to(fast)).is_less(0.1)


func _gusts(seed_value: int, strength: float) -> WindGusts:
	var gusts := WindGusts.new()
	gusts.configure(seed_value, strength, SIZE)
	return gusts


func _sample(gusts: WindGusts) -> Array[float]:
	var values: Array[float] = []
	for y: int in range(int(WORLD.position.y), int(WORLD.end.y), SAMPLE_STEP):
		for x: int in range(int(WORLD.position.x), int(WORLD.end.x), SAMPLE_STEP):
			values.append(gusts.at(Vector2(x, y)))
	return values


func _game(path: String) -> GameController:
	var scene: Node = auto_free(load(path).instantiate())
	add_child(scene)
	var game: GameController = scene.get_node("GameController")
	game.set_process(false)
	return game


## Positions of a high throw during its first 5 seconds, before it can land.
func _fly(game: GameController, delta: float, restart := true) -> Array[Vector2]:
	if restart:
		game.start_match(SEED)
	else:
		game.phase = GameController.Phase.AIMING
	game.player_one.angle_degrees = 75.0
	game.player_one.velocity = 110.0
	game._fire_shot()
	var positions: Array[Vector2] = []
	for step: int in roundi(5.0 / delta):
		game._advance_projectile(delta)
		positions.append(game._visuals._banana.position)
	assert_int(game.phase).is_equal(GameController.Phase.PROJECTILE)
	return positions
