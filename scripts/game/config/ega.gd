extends RefCounted

const SCREEN_SIZE := Vector2(640, 350)
const WORLD_SIZE := Vector2(640, 350)
const SUN_COLOR := Color("ffff55")
const DAY_IMPACT := Color("ff0055")
const NIGHT_IMPACT := Color("aa0000")
const MOON_COLOR := Color("aaaaaa")
const EXPLOSION_RADIUS := 10.5
const TILE_SIZE := Vector2i(10, 15)
const BOTTOM_LINE := 335
const HEIGHT_INCREMENT := 10
const BUILDING_WIDTH := 37
const RANDOM_HEIGHT := 120
const GORILLA_HEIGHT := 25
const WINDOW_STEP := Vector2i(10, 15)


static func impact(night: bool) -> Color:
	return NIGHT_IMPACT if night else DAY_IMPACT
