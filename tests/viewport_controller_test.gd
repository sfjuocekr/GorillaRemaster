extends SceneTree


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	for mode: String in ["CGA", "EGA"]:
		var prototype: Node = load("res://scenes/prototype/prototype_%s.tscn" % mode).instantiate()
		root.add_child(prototype)
		var background: ColorRect = prototype.get_node("Background")
		var container: SubViewportContainer = prototype.get_node("GameViewportContainer")
		var viewport: SubViewport = container.get_node("GameViewport")
		var controller: Node = prototype.get_node("ViewportController")
		var native: Vector2i = Vector2i(320, 200) if mode == "CGA" else Vector2i(640, 350)
		assert(viewport.size == native)
		var expected_color: Color = Color.BLACK if mode == "CGA" else Color8(0, 0, 170)
		assert(background.color.is_equal_approx(expected_color))
		assert(viewport.transparent_bg)
		assert(not viewport.get_node("GameWorld/RuntimeGameVisuals").has_node("EgaBackground"))
		assert(background.mouse_filter == Control.MOUSE_FILTER_IGNORE)
		assert(background.get_index() < container.get_index())
		assert(prototype.get_node("GameController").get_parent() == prototype)
		assert(controller.get_parent() == prototype)
		assert(not viewport.get_node("GameWorld").has_node("GameController"))
		for sample: Array in [
			[Vector2i(native.x * 4, native.y * 3), 3],
			[Vector2i(native.x * 2, native.y * 2 - 1), 1],
			[Vector2i(native.x / 2, native.y * 2), 2],
			[Vector2i(native.x / 2, native.y / 2), 1],
		]:
			root.size = sample[0]
			await process_frame
			var available: Vector2 = root.get_visible_rect().size
			assert(background.position == root.get_visible_rect().position)
			assert(background.size == available)
			var factor: int = sample[1]
			assert(container.scale == Vector2.ONE * factor)
			assert(container.position == ((available - Vector2(native) * factor) * 0.5).floor())
			assert(viewport.size == native)
		prototype.free()
	print("Viewport resize checks passed")
	quit()
