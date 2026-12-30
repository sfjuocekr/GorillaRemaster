extends RefCounted

const SCREEN_SIZE := Vector2(320, 200)
const WORLD_SIZE := Vector2(320, 200)
# CGA Composite indices 12, 4 and 9 match the extracted game sheets.
const SUN_COLOR := Color("ea6502")
const WIND_COLOR := Color("a9002d")
const FLAME_COLOR := Color("00dc00")
const EXPLOSION_RADIUS := 5.25
const TILE_SIZE := Vector2i(4, 5)
const BOTTOM_LINE := 190
const HEIGHT_INCREMENT := 6
const BUILDING_WIDTH := 18
const RANDOM_HEIGHT := 54
const GORILLA_HEIGHT := 12
const WINDOW_STEP := Vector2i(4, 5)
