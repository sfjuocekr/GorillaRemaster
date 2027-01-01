extends SceneTree

# Rebuild the four fixed-seed sky textures from ThemeController's palettes.
const NAMES := ["sunrise", "day", "sunset", "night"]
const OUTPUT := "res://modes/8bit/art/skies/"

func _initialize() -> void:
	var error := DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))
	if error != OK:
		push_error("Cannot create sky output directory: %s" % error)
		quit(1)
		return
	for phase in NAMES.size():
		var image := Image.create(1280, 480, false, Image.FORMAT_RGBA8)
		var palette: Array = ThemeController.SKY_PALETTES[phase]
		var top := 0
		for band in 4:
			var bottom: int = [80, 152, 224, 466][band]
			var ink := Color(palette[band])
			image.fill_rect(Rect2i(0, top, 1280, bottom - top), ink)
			if band > 0:
				image.fill_rect(Rect2i(0, top - 12, 1280, 24), Color(palette[band - 1]).lerp(ink, 0.5))
			top = bottom
		image.fill_rect(Rect2i(0, 466, 1280, 14), Color("080e30"))
		var rng := RandomNumberGenerator.new()
		rng.seed = 814
		if AmbientPhase.is_night(phase):
			for i in 145:
				var point := Vector2i(rng.randi_range(1, 1278), rng.randi_range(4, 260))
				image.fill_rect(Rect2i(point, Vector2i(2, 2)), Color(palette[4 + i % 2]))
				if i % 13 == 0:
					image.fill_rect(Rect2i(point - Vector2i(2, 0), Vector2i(6, 2)), Color.WHITE)
					image.fill_rect(Rect2i(point - Vector2i(0, 2), Vector2i(2, 6)), Color.WHITE)
		else:
			for i in 10:
				var pos := Vector2i(i * 132 + rng.randi_range(-24, 24), rng.randi_range(12, 45) * 4)
				var extra := (i * 3 % 5) * 8
				image.fill_rect(Rect2i(pos, Vector2i(64 + extra, 4)), Color(palette[4]))
				image.fill_rect(Rect2i(pos + Vector2i(12, -4), Vector2i(40 + extra, 4)), Color(palette[5]))
				image.fill_rect(Rect2i(pos + Vector2i(20, -8), Vector2i(24 + extra, 4)), Color(palette[5]))
				image.fill_rect(Rect2i(pos + Vector2i(24 + extra / 2, -12), Vector2i(16, 4)), Color(palette[5]))
				image.fill_rect(Rect2i(pos + Vector2i(68 + extra, 0), Vector2i(8, 4)), Color(palette[4]))
		var path: String = OUTPUT + NAMES[phase] + ".png"
		error = image.save_png(path)
		if error != OK:
			push_error("Cannot write %s: %s" % [path, error])
			quit(1)
			return
		print("Baked ", path)
	quit()
