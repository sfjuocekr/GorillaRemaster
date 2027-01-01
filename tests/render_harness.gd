extends RefCounted
## Shared helpers for the render tests. Load with preload(), not class_name.

## The EGA reference swatch: 16 colours in a 4x4 grid of 16-pixel cells, in EGA index order.
const EGA_SWATCH_PATH := "res://modes/classic/palettes/ega-color-sprites.png"
## EGA indices used by the classic night scenes (black, dark cyan, dark red, brown, light grey, dark grey, yellow, white).
const NIGHT_INDICES := [0, 3, 4, 6, 7, 8, 14, 15]


## Awaits `frames` process frames, then one frame_post_draw.
static func frame(tree: SceneTree, frames: int) -> void:
	for _i in frames:
		await tree.process_frame
	await RenderingServer.frame_post_draw


## Captures the root window (the whole display).
static func capture_root(tree: SceneTree) -> Image:
	return tree.root.get_texture().get_image()


## Captures the texture of one SubViewport.
static func capture_viewport(viewport: SubViewport) -> Image:
	return viewport.get_texture().get_image()


## Counts pixels per Color.to_html(false) value.
static func census(img: Image) -> Dictionary:
	var colors := {}
	for y in img.get_height():
		for x in img.get_width():
			var key := img.get_pixel(x, y).to_html(false)
			colors[key] = colors.get(key, 0) + 1
	return colors


## Reports a failed condition. Returns cond so callers can branch on it.
static func require(cond: bool, msg: String) -> bool:
	if not cond:
		push_error(msg)
		return false
	return true


## Prints msg and quits with exit code 0 when ok, 1 otherwise.
static func finish(tree: SceneTree, ok: bool, msg: String) -> void:
	print(msg)
	tree.quit(0 if ok else 1)


static func save_png(img: Image, path: String) -> bool:
	return img.save_png(path) == OK


## Returns {"ega": Array, "night": Array} of hex strings, read from the EGA swatch.
## The night colours are picked from the EGA list by NIGHT_INDICES, so no colour is hard-coded.
static func load_palettes() -> Dictionary:
	var swatch := (load(EGA_SWATCH_PATH) as Texture2D).get_image()
	var ega: Array = []
	for index in 16:
		ega.append(swatch.get_pixel((index % 4) * 16 + 8, (index / 4) * 16 + 8).to_html(false))
	var night: Array = []
	for index: int in NIGHT_INDICES:
		night.append(ega[index])
	return {"ega": ega, "night": night}
