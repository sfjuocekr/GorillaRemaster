@tool
class_name WorldLayout
extends Resource

## Dimensions of one mode's world, in source pixels. Every mode scene supplies its own.

@export_group("World")
## Area the camera frames at zoom 1.
@export var screen_size := Vector2(640, 350)
## Full playfield; wider than the screen in scrolling modes.
@export var world_size := Vector2(640, 350)
## Radius of the hole a banana leaves in a building.
@export var explosion_radius: float = 10.5

@export_group("Wind")
## Largest change a gust makes to the wind of the round, in wind points. Zero keeps the wind even.
@export_range(0.0, 5.0, 0.1) var gust_strength: float = 0.0
## Rough width of one gust, in source pixels.
@export_range(32.0, 1280.0, 1.0) var gust_size: float = 320.0

@export_group("Buildings")
@export var tile_size := Vector2i(10, 15)
@export var bottom_line: int = 335
@export var height_increment: int = 10
## Starting height for skylines that rise from the left.
@export var low_start_height: int = 15
## Starting height for skylines that fall from the left.
@export var high_start_height: int = 130
@export var building_width: int = 37
@export var minimum_width: int = 0
@export var random_height: int = 120
@export var gorilla_height: int = 25
## Added to each rolled height before the limits below apply.
@export var height_offset: int = 0
## Smallest and largest height; zero leaves heights unlimited.
@export var height_limits := Vector2i.ZERO
@export var first_color: int = 5
## One color skips the color roll, as CGA did.
@export var color_count: int = 3

@export_group("Windows")
@export var window_step := Vector2i(10, 15)
## A window is dark when a roll from 1 to dark_window_odds lands on dark_window_roll.
@export var dark_window_odds: int = 4
@export var dark_window_roll: int = 1
