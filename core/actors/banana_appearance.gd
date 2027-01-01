extends Resource

@export_range(0.001, 1000.0, 0.001, "or_greater") var reference_speed: float = 60.0
@export_range(0.0, 10.0, 0.01, "or_greater") var minimum_rate: float = 0.5
@export_range(0.0, 10.0, 0.01, "or_greater") var maximum_rate: float = 1.5
