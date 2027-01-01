extends GdUnitTestSuite

# Optional environment-only turntable. Supply an existing empty capture directory.
const Harness := preload("res://tests/render_harness.gd")
const ModePaths := preload("res://tests/mode_paths.gd")
const FRAMES := 120

var _window_size: Vector2i


func before_test() -> void:
	_window_size = get_tree().root.size


func after_test() -> void:
	get_tree().root.size = _window_size


func test_neon_render(do_skip := DisplayServer.get_name() == "headless", skip_reason := "Needs a display") -> void:
	get_tree().root.size = Vector2i(1280,720)
	var scene: Node = load(ModePaths.scene("neon")).instantiate()
	get_tree().root.add_child(scene)
	var game: GameController = scene.get_node("GameController")
	game.start_match(18)
	var district = game.environment
	var neon = district.scenery
	var viewport: SubViewport = scene.get_node("GameViewportContainer/GameViewport")
	var output := OS.get_environment("NEON_CAPTURE_DIR")
	var sheet := Image.create(2560,1440,false,Image.FORMAT_RGBA8)
	var colors: Array[Color] = []
	if not _check(district.season == 3, "Neon must start in season 3"):
		return
	if not _check(neon.signs.tile_set.tile_size == Vector2i(16,16), "Neon signs tile size must be 16"):
		return
	if not _check(neon.cornice.tile_set.tile_size == Vector2i(8,8), "Neon cornice tile size must be 8"):
		return
	var mask: ShaderMaterial = neon.cornice.material
	var crater: Vector2i = game.building_generator.generated_buildings[0].position + Vector2i(8, 8)
	game.building_generator.clear_radius(Vector2(crater), 4.0)
	if not _check(game._visuals._sun.region_rect.size == Vector2(32,32), "Sun region must be 32x32"):
		return
	await Harness.frame(get_tree(), 1)
	if not output.is_empty():
		if not _check(Harness.save_png(Harness.capture_root(get_tree()), output.path_join("game.png")), "Could not save game.png"):
			return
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
		if not _check(district.season == phase, "Season did not advance to %d" % phase):
			return
		if not _check(district.get_node_or_null("RooftopRivals") == null, "RooftopRivals present in phase %d" % phase):
			return
		if not _check(neon.cornice.material == mask and neon.signs.material == mask and neon.planes[4].material == mask, "Neon material mask changed in phase %d" % phase):
			return
		if not _check(not game.building_generator.contains_solid_at(Vector2(crater)), "Crater still solid in phase %d" % phase):
			return
		if not _check(game.building_generator.destruction_image.get_pixelv(crater).a == 0.0, "Crater not transparent in phase %d" % phase):
			return
		for layer in neon.planes:
			if not _check(layer.tile_set.tile_size == Vector2i(32,32), "Neon plane tile size must be 32 in phase %d" % phase):
				return
			if not _check(layer.get_used_cells().size() > 0, "Neon plane empty in phase %d" % phase):
				return
		for frame in (FRAMES if not output.is_empty() else 3):
			var t := float(frame)/(FRAMES-1 if not output.is_empty() else 2)
			var pan := .5 - .5*cos(PI*t)
			if phase%2: pan = 1.0-pan
			game._set_camera_target(lerpf(game._camera_half_view().x,1280-game._camera_half_view().x,pan))
			game._camera.force_update_scroll()
			district.update_camera_view()
			neon.advance(1.0/30, roundf(game._camera.position.x-game._camera_half_view().x),true,true)
			await Harness.frame(get_tree(), 1)
			var img := Harness.capture_viewport(viewport)
			if not _check(img.get_size() == Vector2i(1280,720), "Viewport capture has the wrong size"):
				return
			for pos in [Vector2i(0,0),Vector2i(1279,0),Vector2i(0,710),Vector2i(1279,710)]:
				if not _check(img.get_pixelv(pos).a > .99, "%d %d %s" % [phase,frame,pos]):
					return
			if frame == 0:
				var color := img.get_pixel(10,12)
				if not _check(not colors.has(color), "Palette %d repeats a sky color" % phase):
					return
				colors.append(color)
				sheet.blit_rect(img,Rect2i(0,0,1280,720),Vector2i(1280*(phase%2),720*(phase/2)))
			if not output.is_empty():
				if not _check(Harness.save_png(img, output.path_join("frame%04d.png" % (phase*FRAMES+frame))), "Could not save frame %d" % (phase*FRAMES+frame)):
					return
	if not output.is_empty():
		if not _check(Harness.save_png(sheet, output.path_join("neon-rain.png")), "Could not save neon-rain.png"):
			return
	scene.free()


## Returns ok. On failure, records the message and quits with exit code 1.
func _check(ok: bool, msg: String) -> bool:
	if not Harness.require(ok, msg):
		fail(msg)
	return ok
