extends GdUnitTestSuite

const Harness := preload("res://tests/render_harness.gd")
const ModePaths := preload("res://tests/mode_paths.gd")

var _window_size: Vector2i


func before_test() -> void:
	_window_size = get_tree().root.size


func after_test() -> void:
	get_tree().root.size = _window_size


func test_city_render(do_skip := DisplayServer.get_name() == "headless", skip_reason := "Needs a display") -> void:
	get_tree().root.size = Vector2i(1280,720)
	var output := OS.get_environment("CITY_CAPTURE_DIR")
	var sheet := Image.create(1280,1080,false,Image.FORMAT_RGBA8)
	for i in 3:
		var slug: String = ModePaths.CITY_SLUGS[i]
		var scene: Node = load(ModePaths.scene(slug)).instantiate()
		get_tree().root.add_child(scene)
		var game: GameController = scene.get_node("GameController")
		var viewport: SubViewport = scene.get_node("GameViewportContainer/GameViewport")
		game.start_match(18)
		var district = game.environment
		var city = district.scenery
		var mask: ShaderMaterial = city.cornice.material
		var crater: Vector2i = game.building_generator.generated_buildings[0].position + Vector2i(8, 8)
		game.building_generator.clear_radius(Vector2(crater), 4.0)
		await Harness.frame(get_tree(), 2)
		if not output.is_empty():
			if not _check(Harness.save_png(Harness.capture_root(get_tree()), output.path_join(slug+"-game.png")), "Could not save %s game png" % slug):
				return
		var seen := []
		for phase in 4:
			district.season = phase
			district.load_environment()
			if not _check(district.get_node_or_null("RooftopRivals") == null, "%s phase %d still has RooftopRivals" % [slug, phase]):
				return
			if not _check(city.cornice.material == mask and city.planes[4].material == mask, "%s phase %d changed the cornice mask" % [slug, phase]):
				return
			if not _check(game.building_generator.destruction_image.get_pixelv(crater).a == 0.0, "%s phase %d crater is not transparent" % [slug, phase]):
				return
			for side in [0,1280]:
				# Keep the sky sample in the sky with the bottom-biased camera.
				game._set_camera_target(side, 0)
				game._camera.force_update_scroll()
				await Harness.frame(get_tree(), 2)
				var img := Harness.capture_viewport(viewport)
				for x in [0,1279]:
					if not _check(img.get_pixel(x,8).a>.99, "%s phase %d side %d: top edge not opaque at x=%d" % [slug, phase, side, x]):
						return
					if not _check(img.get_pixel(x,684).a>.99, "%s phase %d side %d: bottom edge not opaque at x=%d" % [slug, phase, side, x]):
						return
				if side == 0:
					var sky := img.get_pixel(7,7)
					if not _check(not seen.has(sky), "%s phase %d repeats a sky color" % [slug, phase]):
						return
					seen.append(sky)
					img.resize(320,180,Image.INTERPOLATE_LANCZOS)
					sheet.blit_rect(img,Rect2i(0,0,320,180),Vector2i(phase*320,i*360))
				elif not output.is_empty():
					img.save_png(output.path_join("%s-%d.png"%[slug,phase]))
				if side==1280:
					img.resize(320,180,Image.INTERPOLATE_LANCZOS)
					sheet.blit_rect(img,Rect2i(0,0,320,180),Vector2i(phase*320,i*360+180))
		scene.free()
	if not output.is_empty():
		Harness.save_png(sheet, output.path_join("twelve.png"))


## Returns ok. On failure, records the message and quits with exit code 1.
func _check(ok: bool, msg: String) -> bool:
	if not Harness.require(ok, msg):
		fail(msg)
	return ok
