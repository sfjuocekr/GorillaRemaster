extends GdUnitTestSuite

## Checks the per-player settings, and that gdUnit4 itself runs in this project.

const AIM := preload("res://core/config/aim_defaults.gd")


func test_new_player_starts_with_the_configured_aim() -> void:
	var aim := AIM.new()

	var player := PlayerState.new()

	assert_float(player.angle_degrees).is_equal(float(aim.aim_default))
	assert_float(player.velocity).is_equal(float(aim.velocity_default))


func test_reset_score_returns_the_score_to_zero() -> void:
	var player := PlayerState.new()
	player.score = 7

	player.reset_score()

	assert_int(player.score).is_equal(0)
