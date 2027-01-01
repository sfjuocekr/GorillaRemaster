extends GdUnitTestSuite

const Harness := preload("res://tests/render_harness.gd")
const ModePaths := preload("res://tests/mode_paths.gd")

var _window_size: Vector2i


func before_test() -> void:
	_window_size = get_tree().root.size


func after_test() -> void:
	get_tree().root.size = _window_size


# Requires a rendering display. Set RIVALS_CAPTURE_DIR to an existing directory
# to keep a native-resolution contact sheet of all four playable districts.
func test_rivals_render(do_skip := DisplayServer.get_name() == "headless", skip_reason := "Needs a display") -> void:
	var scene := preload("res://modes/16bit/rooftop_rivals/prototype_16bit.tscn").instantiate()
	get_tree().root.size = Vector2i(1280,720)
	get_tree().root.add_child(scene)
	var game: GameController = scene.get_node("GameController")
	var viewport: SubViewport = scene.get_node("GameViewportContainer/GameViewport")
	var district = game.environment
	var sheet := Image.create(2560,1440,false,Image.FORMAT_RGBA8)
	game.start_match(18)
	assert(district.scenery == district.get_node("City"))
	district.particles = false
	district.clock = 12.0
	var colors: Array[Color] = []
	for i in 4:
		await Harness.frame(get_tree(), 2)
		var frame := Harness.capture_viewport(viewport)
		assert(frame.get_size() == Vector2i(1280,720))
		assert(not colors.has(frame.get_pixel(10,12)))
		colors.append(frame.get_pixel(10,12))
		assert(district.scenery.pennants.size() == 2)
		assert(is_equal_approx(district.hud.info.get_global_rect().get_center().x, get_tree().root.size.x * .5), "HUD %s get_tree().root %s window %s" % [district.hud.info.get_global_rect(), get_tree().root.size, district.hud.info.get_parent().get_global_rect()])
		sheet.blit_rect(frame,Rect2i(0,0,1280,720),Vector2i(i%2*1280,720 if i>=2 else 0))
		var event := InputEventAction.new()
		event.action = &"season"
		event.pressed = true
		district.handle(event)
	var out := OS.get_environment("RIVALS_CAPTURE_DIR")
	if not out.is_empty():
		assert(sheet.save_png(out.path_join("districts.png")) == OK)
	var city := game.building_generator
	var pixel := Vector2i(game.gorilla_positions[0]) + Vector2i(0,42)
	var view_pixel := Vector2i((Vector2(pixel) - game._camera.position) * game._camera.zoom) + Vector2i(640,360)
	await Harness.frame(get_tree(), 0)
	var before := Harness.capture_viewport(viewport).get_pixelv(view_pixel)
	city.clear_radius(pixel,12.0)
	await Harness.frame(get_tree(), 0)
	assert(not city.contains_solid_at(pixel))
	assert(before != Harness.capture_viewport(viewport).get_pixelv(view_pixel))
	var mask: ShaderMaterial = district.scenery.walls.material
	for i in 4:
		district.season = i
		district.load_environment()
		assert(district.scenery.walls.material == mask)
		assert(not city.contains_solid_at(pixel))
		assert(city.destruction_image.get_pixelv(pixel).a == 0.0)
	scene.free()
	await _wide_sky_coverage()


func _wide_sky_coverage() -> void:
	for scene_name in ["16bit", "neon", "glassgarden", "ember", "polar"]:
		var scene := (load(ModePaths.scene(scene_name)) as PackedScene).instantiate()
		get_tree().root.add_child(scene)
		var game: GameController = scene.get_node("GameController")
		var viewport: SubViewport = scene.get_node("GameViewportContainer/GameViewport")
		game.start_match(18)
		game.wind = 3
		game.environment.particles = false
		for zoom in [1.0, 1.25, 1.5]:
			game.set_camera_zoom(zoom)
			for moving in [false, true]:
				game.environment.motion = moving
				for edge in [0.0, 1280.0]:
					game._set_camera_target(edge)
					game.environment.update_camera_view()
					if "pennants" in game.environment.scenery:
						var left := roundf(game._camera.position.x - game._camera_half_view().x)
						assert(game.environment.scenery.layers[3].position.x == left - roundf(left * (0.6 if moving else 0.0)))
					else:
						assert(game.environment.get_node_or_null("RooftopRivals") == null)
					await Harness.frame(get_tree(), 1)
					var frame := Harness.capture_viewport(viewport)
					for part: Polygon2D in [game._visuals.wind_indicator.shaft, game._visuals.wind_indicator.arrow.get_child(0)]:
						var center := (part.polygon[0] + part.polygon[2]) * 0.5
						var pixel := Vector2i(part.get_global_transform_with_canvas() * center)
						assert(pixel.y >= 680 and pixel.y < frame.get_height(), "%s zoom %s motion %s edge %s wind pixel %s frame %s" % [scene_name, zoom, moving, edge, pixel, frame.get_size()])
						var color := frame.get_pixelv(pixel)
						assert(color.r > 0.9 and color.g > 0.9 and color.b < 0.5, "%s zoom %s motion %s edge %s wind pixel %s: %s" % [scene_name, zoom, moving, edge, pixel, color])
					var y := roundi((20.0 - game._camera.position.y) * zoom + 360.0)
					for x in range(2, 1279, 8):
						assert(frame.get_pixel(x, y).a > 0.99, "%s zoom %s motion %s edge %s x %s" % [scene_name, zoom, moving, edge, x])
		scene.free()
