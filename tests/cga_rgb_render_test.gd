extends SceneTree


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	for index in [0,3]:
		await _check(index)
	print("Day and EGA CGA palette checks passed")
	quit()


func _check(index: int) -> void:
	root.size = Vector2i(960,600) if index == 0 else Vector2i(1280,700)
	var menu: Control = preload("res://scenes/prototype/prototype_main_menu.tscn").instantiate()
	root.add_child(menu)
	assert(menu.level.get_item_text(index) == ("CGA · Day" if index == 0 else "EGA · CGA Palette"))
	menu.level.select(index)
	menu.level.item_selected.emit(index)
	menu._on_view_intro_pressed()
	await process_frame
	await RenderingServer.frame_post_draw
	var intro := root.get_texture().get_image()
	assert(_colors(intro).has("55ffff" if index == 0 else "ffffff"))
	menu._process(60)
	menu.level.select(1 if index == 0 else 2)
	menu._on_view_intro_pressed()
	assert(not menu._rgb_filter.visible)
	var variant: Node = menu._levels[index].scene.instantiate()
	var original: Node = menu._levels[menu.level.selected].scene.instantiate()
	menu.free()
	root.add_child(variant)
	var game: GameController = variant.get_node("GameController")
	game.start_match(12345)
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var output := OS.get_environment("CGA_CAPTURE")
	if not output.is_empty():
		image.save_png(output if index == 0 else output.get_basename()+"-ega.png")
	var colors := _colors(image)
	print(colors.keys().slice(0,12))
	assert(colors.size() == 4)
	for ink in ["000000","55ffff","ff55ff","ffffff"]:
		assert(colors.has(ink))
	var geometry := game.building_generator.generated_buildings.duplicate()
	variant.free()
	root.add_child(original)
	var base: GameController = original.get_node("GameController")
	base.start_match(12345)
	assert(base.building_generator.generated_buildings == geometry)
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	if not output.is_empty():
		var suffix := "-night.png" if index == 0 else "-original.png"
		root.get_texture().get_image().save_png(output.get_basename()+suffix)
	original.free()



func _colors(image: Image) -> Dictionary:
	var colors := {}
	for y in image.get_height():
		for x in image.get_width():
			colors[image.get_pixel(x,y).to_html(false)] = true
	return colors
