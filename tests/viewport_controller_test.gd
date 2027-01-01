extends GdUnitTestSuite


class ResizeCase:
	var size: Vector2i
	var factor: int

	func _init(p_size: Vector2i, p_factor: int) -> void:
		size = p_size
		factor = p_factor

var _window_size: Vector2i


func before_test() -> void:
	_window_size = get_tree().root.size


func after_test() -> void:
	get_tree().root.size = _window_size


func test_viewport_controller() -> void:
	for mode: String in ["CGA", "EGA"]:
		var prototype: Node = load(preload("res://tests/mode_paths.gd").scene(mode)).instantiate()
		get_tree().root.add_child(prototype)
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
		for sample: ResizeCase in [
			ResizeCase.new(Vector2i(native.x * 4, native.y * 3), 3),
			ResizeCase.new(Vector2i(native.x * 2, native.y * 2 - 1), 1),
			ResizeCase.new(Vector2i(native.x / 2, native.y * 2), 2),
			ResizeCase.new(Vector2i(native.x / 2, native.y / 2), 1),
		]:
			get_tree().root.size = sample.size
			await get_tree().process_frame
			var available: Vector2 = get_tree().root.get_visible_rect().size
			assert(background.position == get_tree().root.get_visible_rect().position)
			assert(background.size == available)
			var factor: int = sample.factor
			assert(container.scale == Vector2.ONE * factor)
			assert(container.position == ((available - Vector2(native) * factor) * 0.5).floor())
			assert(viewport.size == native)
		prototype.free()
