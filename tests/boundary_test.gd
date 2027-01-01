extends SceneTree

## Folder rules: core knows no mode and no menu, and modes never use each other.

const TEXT_FILES: Array[String] = ["gd", "tscn", "tres", "gdshader"]
const CITIES: Array[String] = ["rooftop_rivals", "neon_rain", "glassgarden", "ember_steps", "polar_harbor"]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var problems: Array[String] = []
	var checked := 0
	checked += _check("res://core", ["res://modes", "res://shell", "res://tests"], problems)
	checked += _check("res://modes", ["res://shell", "res://tests"], problems)
	checked += _check("res://modes/classic/cga", ["res://modes/classic/ega"], problems)
	checked += _check("res://modes/classic/ega", ["res://modes/classic/cga"], problems)
	checked += _check("res://modes/classic/shared", ["res://modes/classic/cga", "res://modes/classic/ega"], problems)
	for mode in ["classic", "8bit", "16bit"]:
		for other in ["classic", "8bit", "16bit"]:
			if other != mode:
				checked += _check("res://modes/" + mode, ["res://modes/" + other], problems)
	for city in CITIES:
		for other in CITIES:
			if other != city:
				checked += _check("res://modes/16bit/" + city, ["res://modes/16bit/" + other], problems)
	checked += _check("res://modes/16bit/shared", CITIES.map(func(city: String) -> String: return "res://modes/16bit/" + city), problems)
	for problem in problems:
		push_error(problem)
	print("Folder boundaries: %d checks, %d problems" % [checked, problems.size()])
	quit(0 if problems.is_empty() and checked > 0 else 1)


func _check(folder: String, forbidden: Array, problems: Array[String]) -> int:
	var count := 0
	for child in DirAccess.get_directories_at(folder):
		count += _check(folder.path_join(child), forbidden, problems)
	for file in DirAccess.get_files_at(folder):
		if file.get_extension() not in TEXT_FILES:
			continue
		count += 1
		var text := FileAccess.get_file_as_string(folder.path_join(file))
		for path: String in forbidden:
			if text.contains(path + "/"):
				problems.append("%s refers to %s" % [folder.path_join(file), path])
	return count
