class_name ModePolicy
extends RefCounted
## What each mode shows (KAT-004 modes). A mode changes how much is visible and
## how big it is, never what is stored: hidden properties keep their values and
## return when the mode changes back (KAT-R10).

const FEATURES := {
	"labels": [BrandSettings.Mode.EXPLORER, BrandSettings.Mode.DIRECTOR],  # Creator: icons with two-word names
	"numeric_fields": [BrandSettings.Mode.DIRECTOR],
	"timeline": [BrandSettings.Mode.DIRECTOR],
	"advanced_colour": [BrandSettings.Mode.EXPLORER, BrandSettings.Mode.DIRECTOR],
}


static func shows(feature: String, mode: BrandSettings.Mode) -> bool:
	return FEATURES.has(feature) and mode in FEATURES[feature]


static func key(mode: BrandSettings.Mode) -> String:
	return ["creator", "explorer", "director"][mode]
