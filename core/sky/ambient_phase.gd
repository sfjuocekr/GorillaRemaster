class_name AmbientPhase
extends RefCounted

## Time of day shared by every mode. 8-bit and 16-bit modes both map onto these
## phases. 16-bit seasons use the same index as their phase, so season 3 is NIGHT.
## Values are stored in match snapshots and palette tables; keep the order stable.
enum Phase { DAWN, DAY, DUSK, NIGHT }


## True for NIGHT, the only phase that shows the moon and night scenery.
static func is_night(phase: int) -> bool:
	return phase == Phase.NIGHT
