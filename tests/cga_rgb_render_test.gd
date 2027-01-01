extends SceneTree

const EGA := ["000000", "0000aa", "00aa00", "00aaaa", "aa0000", "aa00aa", "aa5500", "aaaaaa", "555555", "5555ff", "55ff55", "55ffff", "ff5555", "ff55ff", "ffff55", "ffffff"]
const NIGHT := ["000000", "00aaaa", "aa0000", "aa5500", "aaaaaa", "555555", "ffff55", "ffffff"]


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	for index in [0,3]:
		if not await _check(index):
			quit(1)
			return
	print("CGA and EGA Day and Night palette checks passed")
	quit()


func _check(index: int) -> bool:
	root.size = Vector2i(960,600) if index == 0 else Vector2i(1280,700)
	var shell := preload("res://shell/prototype_gorilla_game.tscn").instantiate()
	root.add_child(shell)
	var menu: Control = shell.get_node("MainMenu")
	assert(menu.level.get_item_text(index) == ("CGA · Day" if index == 0 else "EGA · Night"))
	menu.level.select(index)
	menu.level.item_selected.emit(index)
	menu._on_view_intro_pressed()
	await process_frame
	await RenderingServer.frame_post_draw
	var intro := root.get_texture().get_image()
	var intro_colors := _colors(intro)
	assert(intro_colors.has("55ffff" if index == 0 else "ffffff"))
	if index == 3:
		assert(intro_colors.has("aa5500") and not intro_colors.has("ffaa55"))
	if index == 0:
		assert(intro_colors.has("ffffff"))
		for color in intro_colors:
			assert(color in ["000000", "55ffff", "ff55ff", "ffffff"])
	menu._process(60)
	menu.level.select(1 if index == 0 else 2)
	menu._on_view_intro_pressed()
	if index == 0:
		await process_frame
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().get_pixel(0, 0) == Color.BLACK)
		var night_intro := _colors(root.get_texture().get_image())
		assert(night_intro.has("00aa00"))
		for color in night_intro:
			assert(color in ["000000", "00aa00", "aa0000", "aa5500"])
	else:
		assert(menu._intro_sprites[0].frame_coords.y == 0)
	var variant: Node = menu._levels[index].instantiate_match()
	var original: Node = menu._levels[menu.level.selected].instantiate_match()
	shell.free()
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
	if index == 0:
		assert(colors.size() == 5)
		for ink in ["000000","55ffff","ff55ff","ffffff","ffff55"]:
			assert(colors.has(ink))
		await _check_classic_ui(game, ["000000","55ffff","ff55ff","ffffff","ffff55"])
	else:
		for ink in colors:
			assert(ink in NIGHT)
		assert(image.get_pixel(100, 160) == Color.BLACK)
		assert(_has_black_windows(game, image, 2))
		for ink in ["000000", "00aaaa", "555555", "aa5500", "aaaaaa"]:
			assert(colors.has(ink))
		await _check_classic_ui(game, NIGHT)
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
	if index == 0:
		var viewport: SubViewport = original.get_node("GameViewportContainer/GameViewport")
		var sky := viewport.get_texture().get_image()
		var frame := root.get_texture().get_image()
		for x in [5, 80, 240, 315]:
			assert(sky.get_pixel(x, 32).a == 0.0)
			assert(frame.get_pixel(x * 3, 96) == Color.BLACK)
		assert(_has_black_windows(base, frame, 3))
		var night := _colors(frame)
		print(night.keys().slice(0,12))
		assert(night.size() == 5)
		for ink in ["000000","00aa00","aa0000","aa5500","ffffff"]:
			assert(night.has(ink))
		await _check_classic_ui(base, ["000000","00aa00","aa0000","aa5500","ffffff"])
	else:
		var day_frame := root.get_texture().get_image()
		var day := _colors(day_frame)
		var cyan_count := 0
		for y in day_frame.get_height():
			for x in day_frame.get_width():
				var source := day_frame.get_pixel(x, y)
				if source == Color(EGA[3]) or source == Color(EGA[11]):
					assert(image.get_pixel(x, y) == Color(EGA[3]))
					cyan_count += 1
		assert(cyan_count > 0)
		print("Cyan pixels checked: ", cyan_count)
		assert(day.has("ffff55") and day.has("aaaaaa") and day.has("ffaa55"))
	original.free()
	return true


func _check_classic_ui(game: GameController, palette: Array) -> void:
	game.set_process(false)
	game._round.start_victory_dance(0)
	game._visuals.start_hit_burst(Vector2(160, 100))
	game._update_hud()
	await process_frame
	await RenderingServer.frame_post_draw
	_assert_palette(root.get_texture().get_image(), palette)
	game.phase = GameController.Phase.MATCH_OVER
	game._visuals.update_hit_burst(1.0)
	game._update_hud()
	await process_frame
	await RenderingServer.frame_post_draw
	_assert_palette(root.get_texture().get_image(), palette)
	game.confirmation = GameController.Confirmation.RESTART
	game._update_hud()
	await process_frame
	await RenderingServer.frame_post_draw
	_assert_palette(root.get_texture().get_image(), palette)


func _assert_palette(image: Image, palette: Array) -> void:
	for ink in _colors(image):
		assert(ink in palette, "Off-palette color: %s" % ink)



func _colors(image: Image) -> Dictionary:
	var colors := {}
	for y in image.get_height():
		for x in image.get_width():
			colors[image.get_pixel(x,y).to_html(false)] = true
	return colors

func _has_black_windows(game: GameController, frame: Image, scale_factor: int) -> bool:
	var checked := 0
	for layer: TileMapLayer in game.building_generator.windows.get_children():
		var atlas_row := (game.building_generator as ClassicSkyline).tile_row
		for cell in layer.get_used_cells_by_id(0, Vector2i(3, atlas_row)):
			var point := Vector2i(layer.position) + cell * layer.tile_set.tile_size + Vector2i.ONE
			# Stay clear of HUD text and the bottom wind indicator.
			var pixel := point * scale_factor
			if pixel.y < 120 or pixel.y >= frame.get_height() - 55 or pixel.x >= frame.get_width():
				continue
			if frame.get_pixelv(pixel) != Color.BLACK:
				push_error("Unlit window at %s is %s" % [pixel, frame.get_pixelv(pixel)])
				return false
			checked += 1
	print("Black unlit windows checked: ", checked)
	return checked > 0
