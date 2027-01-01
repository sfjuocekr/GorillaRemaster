extends SceneTree

const City := preload("res://modes/16bit/shared/living_city/living_city.gd")


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1280,720)
	var output := OS.get_environment("CITY_CAPTURE_DIR")
	var sheet := Image.create(1280,1080,false,Image.FORMAT_RGBA8)
	for i in 3:
		var scene: Node = load(preload("res://tests/mode_paths.gd").scene(City.SLUGS[i])).instantiate()
		root.add_child(scene)
		var game: GameController = scene.get_node("GameController")
		var viewport: SubViewport = scene.get_node("GameViewportContainer/GameViewport")
		game.start_match(18)
		var district := game.environment
		var city := district.living
		var mask: ShaderMaterial = city.cornice.material
		var crater: Vector2i = game.building_generator.generated_buildings[0].position + Vector2i(8, 8)
		game.building_generator.clear_radius(Vector2(crater), 4.0)
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		if not output.is_empty():
			assert(root.get_texture().get_image().save_png(output.path_join(City.SLUGS[i]+"-game.png"))==OK)
		var seen := []
		for phase in 4:
			district.season = phase
			district.load_environment()
			assert(district.rivals == null and district.get_node_or_null("RooftopRivals") == null)
			assert(city.cornice.material == mask and city.signs.material == mask and city.planes[4].material == mask)
			assert(game.building_generator.destruction_image.get_pixelv(crater).a == 0.0)
			for side in [0,1280]:
				# Keep the sky sample in the sky with the bottom-biased camera.
				game._set_camera_target(side, 0)
				game._camera.force_update_scroll()
				await process_frame
				await process_frame
				await RenderingServer.frame_post_draw
				var img := viewport.get_texture().get_image()
				for x in [0,1279]:
					assert(img.get_pixel(x,8).a>.99)
					assert(img.get_pixel(x,684).a>.99)
				if side == 0:
					var sky := img.get_pixel(7,7)
					assert(not seen.has(sky))
					seen.append(sky)
					img.resize(320,180,Image.INTERPOLATE_LANCZOS)
					sheet.blit_rect(img,Rect2i(0,0,320,180),Vector2i(phase*320,i*360))
				elif not output.is_empty():
					img.save_png(output.path_join("%s-%d.png"%[City.SLUGS[i],phase]))
				if side==1280:
					img.resize(320,180,Image.INTERPOLATE_LANCZOS)
					sheet.blit_rect(img,Rect2i(0,0,320,180),Vector2i(phase*320,i*360+180))
		scene.free()
	if not output.is_empty(): sheet.save_png(output.path_join("twelve.png"))
	print("All 12 district lighting states and both camera limits passed")
	quit()
