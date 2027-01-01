class_name WindGusts
extends RefCounted

## Small changes in the wind from place to place. The pattern follows the seed, so a
## replay of a round meets the same gusts. Strength 0 leaves the wind of the round alone.

var _strength := 0.0
var _noise := FastNoiseLite.new()


func _init() -> void:
	_noise.noise_type = FastNoiseLite.TYPE_PERLIN
	_noise.fractal_type = FastNoiseLite.FRACTAL_NONE


## Strength is the largest change in wind points, size the rough width of one gust in world units.
func configure(seed_value: int, strength: float, size: float) -> void:
	_strength = strength
	_noise.seed = seed_value
	_noise.frequency = 1.0 / maxf(size, 1.0)


## Wind points to add to the round's wind at this place in the world.
func at(place: Vector2) -> float:
	if _strength == 0.0:
		return 0.0
	return clampf(_noise.get_noise_2dv(place), -1.0, 1.0) * _strength
