extends Node2D

# Shared scenery interface used by the match environment.
func rebuild(_time_index: int, _city: BuildingSkylineGenerator, _mask: ShaderMaterial) -> void: pass
func advance(_delta: float, _camera_left: float, _motion: bool, _particles: bool, _width: float = 856.0, _wind: float = 0.0) -> void: pass
func react_to_impact() -> void: pass
func react_to_bell() -> void: pass
