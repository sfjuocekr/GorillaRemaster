class_name GorillaPlacer
extends RefCounted

## Chooses where the two gorillas stand on the generated skyline.
## Stateless: every function takes the generator and visuals it reads from.


## Picks a building pair for each player and returns the two gorilla positions, left player first.
## Draws the left index before the right index from the generator's source random.
## Returns an empty array (and reports an error) when the generator made fewer than four buildings.
static func place_gorillas(generator: BuildingSkylineGenerator, visuals: GameVisuals) -> Array[Vector2]:
	var buildings: Array[Rect2i] = generator.generated_buildings
	if buildings.size() < 4:
		push_error("The building generator did not create enough buildings for the players.")
		return []
	var left_building_index: int = generator.next_source_random(2)
	var right_building_index: int = buildings.size() - 1 - generator.next_source_random(2)
	return [
		position_for_building(generator, visuals, buildings[left_building_index], buildings[left_building_index + 1]),
		position_for_building(generator, visuals, buildings[right_building_index], buildings[right_building_index + 1]),
	]


## Returns the standing position on top of a building, given the building and the next one along.
static func position_for_building(generator: BuildingSkylineGenerator, visuals: GameVisuals, building: Rect2i, next_building: Rect2i) -> Vector2:
	return Vector2(generator.stand_x(building, next_building), float(building.position.y) - visuals.gorilla_frame_size().y * 0.5)


## Returns the lowest bottom edge of all generated buildings.
static func building_bottom(generator: BuildingSkylineGenerator) -> float:
	var bottom := 0.0
	for bounds: Rect2i in generator.generated_buildings:
		bottom = maxf(bottom, float(bounds.end.y))
	return bottom
