@tool
class_name BuildingStyle
extends Resource

@export var apartments: SkylineApartmentPatterns
## Optional baked fill and outline layers for fixed dimensions; windows remain independent.
@export var layer_templates: Array[SkylineBuildingLayerTemplate] = []

func find_template(columns: int, rows: int, family_row: int) -> SkylineBuildingLayerTemplate:
	for template: SkylineBuildingLayerTemplate in layer_templates:
		if template != null and template.columns == columns and template.rows == rows and template.family_row == family_row:
			return template
	return null
