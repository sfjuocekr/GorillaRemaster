extends RefCounted

const MATERIAL_TEMPLATE: ShaderMaterial = preload("res://core/skyline/destruction/facade_cutout.tres")

# Red is terrain occupancy; alpha is visibility. Each world owns its image and texture.
var destruction_image: Image
var destruction_texture: ImageTexture


func create_material(transform_to_source: Transform2D) -> ShaderMaterial:
	var result: ShaderMaterial = MATERIAL_TEMPLATE.duplicate() as ShaderMaterial
	result.set_shader_parameter("destruction_mask", destruction_texture)
	result.set_shader_parameter("mask_size", Vector2(destruction_image.get_size()))
	result.set_shader_parameter("source_origin", transform_to_source.origin)
	result.set_shader_parameter("source_axis_x", transform_to_source.x)
	result.set_shader_parameter("source_axis_y", transform_to_source.y)
	return result


## Sample source-space fill occupancy from the current destruction image.
func contains_solid_at(point: Vector2) -> bool:
	if destruction_image == null:
		return false
	var pixel: Vector2i = Vector2i(floori(point.x), floori(point.y))
	if not Rect2i(Vector2i.ZERO, destruction_image.get_size()).has_point(pixel):
		return false
	return destruction_image.get_pixelv(pixel).r > 0.5


## Return the center of the first occupied pixel crossed by a source-space segment.
func first_solid_on_segment(start: Vector2, end: Vector2) -> Variant:
	var pixel: Vector2i = Vector2i(floori(start.x), floori(start.y))
	var direction: Vector2 = end - start
	var step: Vector2i = Vector2i(signi(int(signf(direction.x))), signi(int(signf(direction.y))))
	var next_x: float = INF
	var next_y: float = INF
	var delta_x: float = INF
	var delta_y: float = INF
	if step.x != 0:
		next_x = (float(pixel.x + (1 if step.x > 0 else 0)) - start.x) / direction.x
		delta_x = absf(1.0 / direction.x)
	if step.y != 0:
		next_y = (float(pixel.y + (1 if step.y > 0 else 0)) - start.y) / direction.y
		delta_y = absf(1.0 / direction.y)
	while true:
		var center: Vector2 = Vector2(pixel) + Vector2(0.5, 0.5)
		if contains_solid_at(center):
			return center
		if minf(next_x, next_y) >= 1.0:
			# At the endpoint, use floor() ownership instead of stepping past a
			# boundary when travelling in a negative direction.
			var end_pixel: Vector2i = Vector2i(floori(end.x), floori(end.y))
			var end_center: Vector2 = Vector2(end_pixel) + Vector2(0.5, 0.5)
			return end_center as Variant if contains_solid_at(end_center) else null
		if next_x < next_y:
			pixel.x += step.x
			next_x += delta_x
		elif next_y < next_x:
			pixel.y += step.y
			next_y += delta_y
		else:
			pixel += step
			next_x += delta_x
			next_y += delta_y
	return null


## Erase source pixels whose centers lie within the impact circle.
func clear_radius(center: Vector2, radius: float) -> void:
	if destruction_image == null or radius < 0.0:
		return
	var size: Vector2i = destruction_image.get_size()
	var left: int = maxi(0, ceili(center.x - radius - 0.5))
	var right: int = mini(size.x - 1, floori(center.x + radius - 0.5))
	var top: int = maxi(0, ceili(center.y - radius - 0.5))
	var bottom: int = mini(size.y - 1, floori(center.y + radius - 0.5))
	for y: int in range(top, bottom + 1):
		for x: int in range(left, right + 1):
			if (Vector2(x, y) + Vector2(0.5, 0.5)).distance_squared_to(center) <= radius * radius:
				destruction_image.set_pixel(x, y, Color(0, 0, 0, 0))
	destruction_texture.update(destruction_image)
