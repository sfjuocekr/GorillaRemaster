extends SceneTree

# Requires a rendering display. Set RIVALS_CAPTURE_DIR to an existing directory
# to keep a native-resolution contact sheet of all four playable districts.
func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var scene := preload("res://scenes/prototype/prototype_16bit.tscn").instantiate()
	root.size = Vector2i(1280,720)
	root.add_child(scene)
	var game: GameController = scene.get_node("GameController")
	var viewport: SubViewport = scene.get_node("GameViewportContainer/GameViewport")
	var district := game.district
	var sheet := Image.create(2560,1440,false,Image.FORMAT_RGBA8)
	game.start_match(18)
	district.particles = false
	district.clock = 12.0
	var colors: Array[Color] = []
	for i in 4:
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		var frame := viewport.get_texture().get_image()
		assert(frame.get_size() == Vector2i(1280,720))
		assert(not colors.has(frame.get_pixel(10,12)))
		colors.append(frame.get_pixel(10,12))
		assert(district.pennants.size() == 2)
		assert(district.info.get_global_rect().get_center().x == root.size.x * .5)
		sheet.blit_rect(frame,Rect2i(0,0,1280,720),Vector2i(i%2*1280,720 if i>=2 else 0))
		district.handle(KEY_S)
	var out := OS.get_environment("RIVALS_CAPTURE_DIR")
	if not out.is_empty():
		assert(sheet.save_png(out.path_join("districts.png")) == OK)
	var city := game.building_generator
	var pixel := Vector2i(game.gorilla_positions[0]) + Vector2i(0,42)
	var view_pixel := Vector2i((Vector2(pixel) - game._camera.position) * district.ZOOM) + Vector2i(640,360)
	await RenderingServer.frame_post_draw
	var before := viewport.get_texture().get_image().get_pixelv(view_pixel)
	city.clear_radius(pixel,12.0)
	await RenderingServer.frame_post_draw
	assert(not city.contains_solid_at(pixel))
	assert(before != viewport.get_texture().get_image().get_pixelv(view_pixel))
	scene.free()
	print("Rendered four 16-bit districts and verified crater transparency")
	quit()
