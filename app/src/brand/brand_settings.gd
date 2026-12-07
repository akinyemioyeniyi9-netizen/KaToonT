class_name BrandSettings
extends RefCounted
## Process-wide brand preferences. PR-09 connects these to the system
## Reduce Motion, sound and haptics settings; until then they default to on.

enum Mode { CREATOR, EXPLORER, DIRECTOR }

static var reduced_motion: bool = false
static var mode: Mode = Mode.EXPLORER
static var dark_theme: bool = true


static func mode_colour() -> Color:
	match mode:
		Mode.CREATOR:
			return Tokens.COLOR_MODE_CREATOR
		Mode.DIRECTOR:
			return Tokens.COLOR_MODE_DIRECTOR
		_:
			return Tokens.COLOR_MODE_EXPLORER


static func min_touch() -> int:
	return Tokens.TOUCH_CREATOR_PRIMARY if mode == Mode.CREATOR else Tokens.TOUCH_MIN
