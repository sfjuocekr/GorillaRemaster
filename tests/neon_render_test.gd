extends SceneTree

# Optional environment-only turntable. Supply an existing empty capture directory.
const SCENE := preload("res://scenes/prototype/modes/prototype_neon.tscn")
const FRAMES := 120


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1280,720)
	var scene := SCENE.instantiate()
	root.add_child(scene)
	var game: GameController = scene.get_node("GameController")
	game.start_match(18)
	var district := game.environment
	var neon := district.neon
	var viewport: SubViewport = scene.get_node("GameViewportContainer/GameViewport")
	var output := OS.get_environment("NEON_CAPTURE_DIR")
	var sheet := Image.create(2560,1440,false,Image.FORMAT_RGBA8)
	var colors: Array[Color] = []
	assert(district.season == 3)
	assert(neon.signs.tile_set.tile_size == Vector2i(16,16))
	assert(neon.cornice.tile_set.tile_size == Vector2i(8,8))
	var mask: ShaderMaterial = neon.cornice.material
	var crater: Vector2i = game.building_generator.generated_buildings[0].position + Vector2i(8, 8)
	game.building_generator.clear_radius(Vector2(crater), 4.0)
	assert(game._visuals._sun.region_rect.size == Vector2(32,32))
	await process_frame
	await RenderingServer.frame_post_draw
	if not output.is_empty():
		assert(root.get_texture().get_image().save_png(output.path_join("game.png")) == OK)
	# Suppress game actors in the art preview. Keep the actual tiled city and camera.
	game._visuals.hide()
	district.overlay.hide()
	game.set_process(false)
	district.set_process(false)
	for phase in 4:
		var event := InputEventAction.new()
		event.action = &"season"
		event.pressed = true
		district.handle(event)
		assert(district.season == phase)
		assert(district.rivals == null and district.get_node_or_null("RooftopRivals") == null)
		assert(neon.cornice.material == mask and neon.signs.material == mask and neon.planes[4].material == mask)
		assert(not game.building_generator.contains_solid_at(Vector2(crater)))
		assert(game.building_generator.destruction_image.get_pixelv(crater).a == 0.0)
		for layer in neon.planes:
			assert(layer.tile_set.tile_size == Vector2i(32,32))
			assert(layer.get_used_cells().size() > 0)
		for frame in (FRAMES if not output.is_empty() else 3):
			var t := float(frame)/(FRAMES-1 if not output.is_empty() else 2)
			var pan := .5 - .5*cos(PI*t)
			if phase%2: pan = 1.0-pan
			game._set_camera_target(lerpf(game._camera_half_view().x,1280-game._camera_half_view().x,pan))
			game._camera.force_update_scroll()
			district.update_camera_view()
			neon.advance(1.0/30, roundf(game._camera.position.x-game._camera_half_view().x),true,true)
			await process_frame
			await RenderingServer.frame_post_draw
			var img := viewport.get_texture().get_image()
			assert(img.get_size() == Vector2i(1280,720))
			for pos in [Vector2i(0,0),Vector2i(1279,0),Vector2i(0,710),Vector2i(1279,710)]:
				assert(img.get_pixelv(pos).a > .99, "%d %d %s" % [phase,frame,pos])
			if frame == 0:
				var color := img.get_pixel(10,12)
				assert(not colors.has(color))
				colors.append(color)
				sheet.blit_rect(img,Rect2i(0,0,1280,720),Vector2i(1280*(phase%2),720*(phase/2)))
			if not output.is_empty():
				assert(img.save_png(output.path_join("frame%04d.png" % (phase*FRAMES+frame))) == OK)
	if not output.is_empty():
		assert(sheet.save_png(output.path_join("neon-rain.png")) == OK)
	scene.free()
	print("Neon Rain tile sizes, four palettes and camera edges passed")
	quit()
