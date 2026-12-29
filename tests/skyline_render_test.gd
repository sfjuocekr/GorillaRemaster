extends SceneTree

# Requires a rendering display: run with xvfb-run on machines without a desktop.
func _initialize() -> void:
	call_deferred("_run")


func _frame(viewport: SubViewport) -> Image:
	await process_frame
	await RenderingServer.frame_post_draw
	return viewport.get_texture().get_image()


func _check_explosion(mode: int) -> void:
	var viewport: SubViewport = SubViewport.new()
	viewport.size = Vector2i(64, 64)
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var radius: int = 4 if mode == 0 else 7
	var effect: ColorRect = ColorRect.new()
	effect.position = Vector2(32 - radius, 32 - radius)
	effect.size = Vector2.ONE * (radius * 2 + 1)
	effect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = load("res://shaders/impact_explosion.gdshader")
	material.set_shader_parameter("radius", float(radius))
	material.set_shader_parameter("increment", 0.41 if mode == 0 else 0.5)
	material.set_shader_parameter("aspect", 5.0 / 6.0 if mode == 0 else 35.0 / 48.0)
	material.set_shader_parameter("explosion_color", Color8(170, 85, 0) if mode == 0 else Color8(255, 0, 85))
	material.set_shader_parameter("background_color", Color.BLACK if mode == 0 else Color8(0, 0, 170))
	effect.material = material
	viewport.add_child(effect)
	var initial: Image = await _frame(viewport)
	var expected: Color = Color8(170, 85, 0) if mode == 0 else Color8(255, 0, 85)
	assert(initial.get_pixel(32, 32).is_equal_approx(expected))
	assert(initial.get_pixel(32 + radius, 32).is_equal_approx(expected))
	assert(initial.get_pixel(33 + radius, 32).a == 0.0)
	material.set_shader_parameter("erased_steps", 1)
	var erased: Image = await _frame(viewport)
	var background: Color = Color.BLACK if mode == 0 else Color8(0, 0, 170)
	assert(erased.get_pixel(32 + radius, 32).is_equal_approx(background))
	assert(erased.get_pixel(32, 32).is_equal_approx(expected))
	effect.hide()
	var hidden: Image = await _frame(viewport)
	assert(hidden.get_pixel(32, 32).a == 0.0)
	viewport.queue_free()
	await process_frame


func _run() -> void:
	for mode: int in [0, 1]:
		await _check_explosion(mode)
		var viewport: SubViewport = SubViewport.new()
		viewport.size = Vector2i(320, 200) if mode == 0 else Vector2i(640, 350)
		viewport.transparent_bg = true
		viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(viewport)
		var scene_path: String = "res://scenes/skyline/skyline-cga.tscn" if mode == 0 else "res://scenes/skyline/skyline-ega.tscn"
		var scene: Node2D = (load(scene_path) as PackedScene).instantiate()
		viewport.add_child(scene)
		var generator: BuildingSkylineGenerator = BuildingSkylineGenerator.new()
		scene.add_child(generator)
		generator.source_mode = mode
		generator.building_fills = scene.get_node("BuildingFills")
		generator.outlines = scene.get_node("Outlines")
		generator.windows = scene.get_node("Windows")
		var radius: float = 5.25 if mode == 0 else 10.5
		for target: TileMapLayer in [generator.building_fills, generator.outlines, generator.windows]:
			generator.building_fills.visible = target == generator.building_fills
			generator.outlines.visible = target == generator.outlines
			generator.windows.visible = target == generator.windows
			generator.regenerate()
			var original: Image = await _frame(viewport)
			# Pick a visible pixel in a generated layer, away from viewport edges.
			var center_pixel: Vector2i = Vector2i(-1, -1)
			for y: int in range(20, viewport.size.y - 20):
				for x: int in range(20, viewport.size.x - 20):
					if original.get_pixel(x, y).a > 0.5:
						center_pixel = Vector2i(x, y)
						break
				if center_pixel.x >= 0:
					break
			assert(center_pixel.x >= 0, "Layer must have a visible test pixel")
			for direction: int in [-1, 1]:
				# A single occupied contact pixel makes direction-independent contact explicit.
				generator.destruction_image.fill(Color(0, 0, 0, 1))
				generator.destruction_image.set_pixelv(center_pixel, Color(1, 0, 0, 1))
				generator.destruction_texture.update(generator.destruction_image)
				var before_mask: Image = generator.destruction_image.duplicate()
				var before: Image = await _frame(viewport)
				var contact: Vector2 = Vector2(center_pixel) + Vector2(0.5, 0.5)
				var impact: Variant = generator.first_solid_on_segment(contact - Vector2(direction * 4, 0), contact + Vector2(direction * 4, 0))
				assert(impact == contact)
				generator.clear_radius(impact, radius)
				var after: Image = await _frame(viewport)
				var changed: int = 0
				for y: int in range(viewport.size.y):
					for x: int in range(viewport.size.x):
						var pixel: Vector2i = Vector2i(x, y)
						var inside: bool = Vector2(pixel - center_pixel).length_squared() <= radius * radius
						var expected_mask: Color = Color(0, 0, 0, 0) if inside else before_mask.get_pixelv(pixel)
						assert(generator.destruction_image.get_pixelv(pixel) == expected_mask)
						var before_color: Color = before.get_pixelv(pixel)
						var after_color: Color = after.get_pixelv(pixel)
						if inside and before_color.a > 0.0:
							assert(after_color.a == 0.0, "Visible crater pixel must be removed")
							changed += 1
						else:
							assert(after_color == before_color, "Pixels outside the crater must be retained")
				assert(changed > 0, "Test must exercise visible layer pixels")
		viewport.queue_free()
		await process_frame
	print("Impact shader and skyline crater render checks passed for CGA and EGA, all layers, and both directions.")
	quit()
