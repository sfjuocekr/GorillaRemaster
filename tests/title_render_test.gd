extends SceneTree

const Harness := preload("res://tests/render_harness.gd")


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1280,720)
	var output := OS.get_environment("TITLE_CAPTURE_DIR")
	var shell: Node = preload("res://shell/prototype_gorilla_game.tscn").instantiate()
	root.add_child(shell)
	var menu: Control = shell.get_node("MainMenu")
	menu.set_process(false)
	var frame := 0
	for index in range(5,10):
		menu.level.select(index)
		menu.level.item_selected.emit(index)
		menu._on_view_intro_pressed()
		menu._title.set_process(false)
		var duration: float = menu._city_intro.stream.get_length()
		var count := 1 if output.is_empty() else roundi(duration*24)
		for step in count:
			await Harness.frame(self, 0)
			var img := Harness.capture_root(self)
			assert(img.get_pixel(120,120) != img.get_pixel(960,600))
			if not output.is_empty():
				assert(img.save_jpg(output.path_join("%04d.jpg"%frame),.98)==OK)
			menu._process(duration/count)
			menu._title._process(duration/count)
			frame += 1
		menu._process(.01)
		assert(not menu._intro_panel.visible)
	shell.free()
	print("Five title cards rendered")
	quit()
