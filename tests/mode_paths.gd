extends RefCounted

## Launch scene for each mode, keyed by the short names the tests use.
const SCENES := {
	"CGA": "res://modes/classic/cga/night/prototype_CGA_night.tscn",
	"CGA_Day": "res://modes/classic/cga/prototype_CGA.tscn",
	"EGA": "res://modes/classic/ega/prototype_EGA.tscn",
	"EGA_Night": "res://modes/classic/ega/night/prototype_EGA_night.tscn",
	"8bit": "res://modes/8bit/prototype_8bit.tscn",
	"16bit": "res://modes/16bit/rooftop_rivals/prototype_16bit.tscn",
	"neon": "res://modes/16bit/neon_rain/prototype_neon.tscn",
	"glassgarden": "res://modes/16bit/glassgarden/prototype_glassgarden.tscn",
	"ember": "res://modes/16bit/ember_steps/prototype_ember.tscn",
	"polar": "res://modes/16bit/polar_harbor/prototype_polar.tscn",
}

## The city-district modes that share the city render checks, in sheet order.
const CITY_SLUGS := ["glassgarden", "ember", "polar"]


static func scene(mode: String) -> String:
	return SCENES[mode.trim_prefix("prototype_")]
