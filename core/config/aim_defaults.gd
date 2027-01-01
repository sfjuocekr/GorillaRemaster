class_name AimDefaults
extends Resource

## Authored aim and power limits, and the timing of held aim keys.
## The initializers below are the only place these defaults are written down.

## Lowest launch angle in degrees.
@export var aim_min: float = 5.0
## Highest launch angle in degrees.
@export var aim_max: float = 85.0
## Launch angle at the start of a round, in degrees.
@export var aim_default: float = 45.0
## Lowest launch velocity.
@export var velocity_min: float = 10.0
## Highest launch velocity.
@export var velocity_max: float = 120.0
## Launch velocity at the start of a round.
@export var velocity_default: float = 60.0
## Seconds a held aim key waits before it starts repeating.
@export var repeat_initial_delay: float = 0.5
## Seconds between repeats while an aim key is held.
@export var repeat_interval: float = 0.125
