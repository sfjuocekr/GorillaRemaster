extends GdUnitTestSuite

## The boxes behind the match text use the background color of the mode.

const ModePaths := preload("res://tests/mode_paths.gd")


func test_boxes_use_the_mode_background(mode: String, color: String, test_parameters := [
	["CGA_Day", "000000"], ["CGA", "000000"], ["EGA", "0000aa"], ["EGA_Night", "000000"],
	["8bit", "080e30"], ["16bit", "241e43"], ["neon", "241e43"],
	["glassgarden", "241e43"], ["ember", "241e43"], ["polar", "241e43"],
]) -> void:
	var interface := _interface(mode)
	assert_str(interface._confirmation_panel.color.to_html()).is_equal(color + "ff")
	for label: Label in interface.get_node("WindowHUD").find_children("*", "Label", false, false):
		var box := label.get_theme_stylebox("normal") as StyleBoxFlat
		assert_str(box.bg_color.to_html()).override_failure_message(str(label.name)).is_equal(color + "ff")


func test_boxes_follow_a_changed_background() -> void:
	var interface := _interface("EGA")
	var other := _interface("CGA")
	interface.get_node("../../ViewportController").set_background_color(Color.RED)
	assert_that(interface.text_background.bg_color).is_equal(Color.RED)
	assert_that(interface._confirmation_panel.color).is_equal(Color.RED)
	assert_that(other.text_background.bg_color).is_equal(Color.BLACK)


func _interface(mode: String) -> InterfaceController:
	var scene: Node = auto_free(load(ModePaths.scene(mode)).instantiate())
	get_tree().root.add_child(scene)
	return scene.get_node("GameController/InterfaceController")
