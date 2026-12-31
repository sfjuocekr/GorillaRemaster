class_name GameModeCatalog
extends Resource

@export var modes: Array[GameMode] = []

func validation_error() -> String:
	if modes.is_empty():
		return "The mode catalog is empty."
	var labels: Dictionary[String, bool] = {}
	for mode: GameMode in modes:
		if mode == null:
			return "The mode catalog contains an empty entry."
		var error: String = mode.validation_error()
		if not error.is_empty():
			return error
		if labels.has(mode.label):
			return "Duplicate mode label: %s." % mode.label
		labels[mode.label] = true
	return ""
