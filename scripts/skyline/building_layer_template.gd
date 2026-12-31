@tool
class_name SkylineBuildingLayerTemplate
extends Resource

## Fixed 8-bit facade dimensions and color-family atlas row.
@export var columns: int
@export var rows: int
@export var family_row: int
@export var fill_cells: PackedByteArray
@export var outline_cells: PackedByteArray
