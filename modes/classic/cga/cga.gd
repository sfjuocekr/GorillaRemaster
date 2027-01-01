extends RefCounted

const SCREEN_SIZE := Vector2(320, 200)
const WORLD_SIZE := Vector2(320, 200)
const SUN_COLOR := Color("ffff55")
const MOON_COLOR := Color.WHITE
const DAY_INK := Color("ffffff")
const NIGHT_INK := Color("aa5500")
const DAY_BUILDING := Color("ff55ff")
const NIGHT_BUILDING := Color("aa0000")
const DAY_GORILLA := Color("55ffff")
const NIGHT_GORILLA := Color("00aa00")
const IMPACT_COLOR := NIGHT_INK
const WIND_COLOR := NIGHT_BUILDING
const FLAME_COLOR := NIGHT_GORILLA

static func ink(night: bool) -> Color: return NIGHT_INK if night else DAY_INK
static func building(night: bool) -> Color: return NIGHT_BUILDING if night else DAY_BUILDING
static func gorilla(night: bool) -> Color: return NIGHT_GORILLA if night else DAY_GORILLA
const EXPLOSION_RADIUS := 5.25
const TILE_SIZE := Vector2i(4, 5)
const BOTTOM_LINE := 190
const HEIGHT_INCREMENT := 6
const BUILDING_WIDTH := 18
const RANDOM_HEIGHT := 54
const GORILLA_HEIGHT := 12
const WINDOW_STEP := Vector2i(4, 5)
