extends GdUnitTestSuite

const Harness := preload("res://tests/render_harness.gd")
const ModePaths := preload("res://tests/mode_paths.gd")

# Compare the center of the disk against the same scene with it hidden.
func _sample(view: SubViewport, sun: DayNight, center: Vector2i) -> Image:
	sun.position = Vector2(center)
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	await Harness.frame(get_tree(), 1)
	await Harness.frame(get_tree(), 1)
	var at := Vector2i(view.get_canvas_transform() * Vector2(center))
	var sample := Rect2i(at - Vector2i(3, 3), Vector2i(6, 6))
	assert(Rect2i(Vector2i.ZERO, view.size).encloses(sample), str(sample))
	return Harness.capture_viewport(view).get_region(sample)


func test_sun_depth_render(do_skip := DisplayServer.get_name() == "headless", skip_reason := "Needs a display") -> void:
	for mode in ["CGA_Day", "CGA", "EGA", "EGA_Night", "8bit", "16bit", "neon", "glassgarden", "ember", "polar"]:
		var scene: Node = load(ModePaths.scene(mode)).instantiate()
		get_tree().root.add_child(scene)
		var game: GameController = scene.get_node("GameController")
		var view: SubViewport = scene.get_node("GameViewportContainer/GameViewport")
		game.start_match(18)
		var sixteen_bit: bool = mode in ["16bit", "neon", "glassgarden", "ember", "polar"]
		if sixteen_bit:
			game.set_camera_zoom(1.5)
		await Harness.frame(get_tree(), 2)
		scene.process_mode = Node.PROCESS_MODE_DISABLED
		var sun := game._visuals._sun
		var building: Rect2i = game.building_generator.generated_buildings[2]
		for covered in [false, true]:
			var center := building.get_center()
			if not covered:
				center.y = 150 if sixteen_bit else 32
			if sixteen_bit or mode == "8bit":
				game._set_camera_target(center.x, center.y)
				game._camera.force_update_scroll()
			sun.show()
			var shown := await _sample(view, sun, center)
			sun.hide()
			var hidden := await _sample(view, sun, center)
			if (shown.get_data() == hidden.get_data()) != covered:
				push_error("%s unexpected visibility at %s, covered=%s" % [mode, center, covered])
				fail("See the error above")
				return
		print(mode, " sky and building depth passed")
		scene.free()
