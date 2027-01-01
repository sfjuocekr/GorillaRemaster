@tool
class_name BuildingStyle
extends Resource

@export var apartments: ApartmentPatterns
## Optional baked fill and outline layers for fixed dimensions; windows remain independent.
@export var layer_templates: Array[BuildingLayerTemplate] = []

func find_template(columns: int, rows: int, family_row: int) -> BuildingLayerTemplate:
	for template: BuildingLayerTemplate in layer_templates:
		if template != null and template.columns == columns and template.rows == rows and template.family_row == family_row:
			return template
	return null
