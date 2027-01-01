@tool
class_name FacadePainter
extends RefCounted

## Paints the wall fill and outline tiles of an 8-bit apartment facade.


## Shared by procedural generation and the fixed-layout baker.
static func populate_facade(fill: TileMapLayer, edge: TileMapLayer, columns: int, rows: int, family_row: int) -> void:
	for y: int in range(rows):
		for x: int in range(columns):
			fill.set_cell(Vector2i(x, y), 0, Vector2i(0, family_row))
			if y == 0:
				edge.set_cell(Vector2i(x, y), 0, Vector2i(5 if x == 0 else (6 if x == columns - 1 else 2), family_row))
			elif x == 0 or x == columns - 1:
				edge.set_cell(Vector2i(x, y), 0, Vector2i(3 if x == 0 else 4, family_row))
