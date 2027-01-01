class_name GameplayDefaults
extends Resource

## Authored gameplay values for a match: rounds, physics, pacing, animation and camera.
## The initializers below are the only place these defaults are written down.

## Rounds played per match.
@export_range(1, 15) var round_count: int = 3
## Vertical acceleration of the banana, in world units per second squared.
@export_range(1.0, 30.0, 0.1) var gravity: float = 9.8
## Multiplies the width-adjusted projectile speed without changing the player's launch velocity.
@export_range(0.1, 4.0, 0.1) var banana_speed: float = 1.0
## Seconds each victory pose is shown.
@export var victory_pose_duration: float = 0.2
## Number of victory poses in one dance.
@export_range(1, 100) var victory_pose_count: int = 8
## Seconds the turn pause lasts after a miss.
@export var turn_pause: float = 0.45
## Seconds the round pause lasts after a victory dance.
@export var round_pause: float = 1.35
## Seconds per banana spin frame.
@export var banana_frame_duration: float = 0.1
## Seconds per gorilla idle frame.
@export var idle_frame_duration: float = 0.5
## Zoom of the gameplay camera; the controller clamps it to 1.0 to 2.0.
@export_range(1.0, 2.0, 0.05) var camera_zoom: float = 2.0
## Divisor turning the wind strength into horizontal acceleration of the banana.
@export var wind_camera_divisor: float = 5.0
## Seconds between the bandana victory-dance poses, sampled per pose step.
@export var bandana_pose_spacing: float = 0.2
## Seconds for half of the bandana idle cycle.
@export var bandana_idle_half_cycle: float = 0.5
