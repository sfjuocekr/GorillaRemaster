extends SceneTree

# Compare the center of the disk against the same scene with it hidden.
func _initialize() -> void:
	call_deferred("_run")


func _sample(view: SubViewport, sun: TileMapLayer, center: Vector2i) -> Image:
	sun.position = Vector2(center) - Vector2(sun.tile_set.tile_size) / 2.0
	await process_frame
	await RenderingServer.frame_post_draw
	var at := Vector2i(view.get_canvas_transform() * Vector2(center))
	return view.get_texture().get_image().get_region(Rect2i(at - Vector2i(3, 3), Vector2i(6, 6)))


func _run() -> void:
	for mode in ["CGA_RGB", "CGA", "EGA", "EGA_Night", "8bit", "16bit", "neon", "glassgarden", "ember", "polar"]:
		var scene: Node = load("res://scenes/prototype/prototype_%s.tscn" % mode).instantiate()
		root.add_child(scene)
		var game: GameController = scene.get_node("GameController")
		var view: SubViewport = scene.get_node("GameViewportContainer/GameViewport")
		game.start_match(18)
		scene.process_mode = Node.PROCESS_MODE_DISABLED
		var sun := game._visuals._sun
		var building: Rect2i = game.building_generator.generated_buildings[2]
		for covered in [false, true]:
			var center := building.get_center()
			if not covered:
				center.y = 32
			if game._is_8bit:
				game._set_camera_target(center.x, center.y)
				game._camera.force_update_scroll()
			sun.show()
			var shown := await _sample(view, sun, center)
			sun.hide()
			var hidden := await _sample(view, sun, center)
			if (shown.get_data() == hidden.get_data()) != covered:
				push_error("%s unexpected visibility at %s, covered=%s" % [mode, center, covered])
				quit(1)
				return
		print(mode, " sky and building depth passed")
		scene.free()
	quit()
