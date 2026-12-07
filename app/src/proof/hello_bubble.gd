class_name HelloBubble
extends PanelContainer
## Kato's small "Hi!" speech bubble. Eases in with a soft spring pop above his
## head as he speaks, holds, then eases out. Quiet twin (reduced motion): it
## only fades. A screen reader hears "Kato says hi!" from the proof's status
## line (one announcement, not two); the bubble itself is named the same so
## it reads correctly if focused while visible.

const TEXT := "Hi!"
const SPOKEN := "Kato says hi!"
const IN_SECONDS := 0.18
const HOLD_SECONDS := 1.05
const OUT_SECONDS := 0.24
const TAIL := Vector2(14, 10)  ## the little pointer under the bubble, in px

## Where the tail's tip should point, in the parent's coordinates.
var anchor := Vector2.ZERO
var showing := false

var _label: Label
var _pop: Spring = Spring.from_token(&"spring.bounce", 1.0)
var _t := -1.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := KuiTheme.box(Tokens.COLOR_BRAND_PAPER, Tokens.RADIUS_CAPSULE)
	sb.content_margin_left = Tokens.SPACE_4
	sb.content_margin_right = Tokens.SPACE_4
	sb.content_margin_top = Tokens.SPACE_2
	sb.content_margin_bottom = Tokens.SPACE_2
	var shade := Tokens.COLOR_BRAND_INK
	shade.a = 0.35
	sb.shadow_color = shade
	sb.shadow_size = 8
	sb.shadow_offset = Vector2(0, 3)
	add_theme_stylebox_override(&"panel", sb)
	_label = Label.new()
	_label.text = TEXT
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_color_override(&"font_color", Tokens.COLOR_BRAND_INK)
	_label.add_theme_font_size_override(&"font_size", Tokens.FONT_SIZE_TITLE)
	if BrandFonts.display() != null:
		_label.add_theme_font_override(&"font", BrandFonts.display())
	add_child(_label)
	accessibility_name = SPOKEN
	visible = false
	modulate.a = 0.0
	set_process(false)


func show_hi(at: Vector2) -> void:
	anchor = at
	showing = true
	visible = true
	_t = 0.0
	if BrandSettings.reduced_motion:
		_pop.snap_to(1.0)
	else:
		_pop.snap_to(0.6)
		_pop.target = 1.0
	_place()
	set_process(true)


func _place() -> void:
	reset_size()
	pivot_offset = Vector2(size.x / 2.0, size.y + TAIL.y)
	position = anchor - Vector2(size.x / 2.0, size.y + TAIL.y)
	scale = Vector2.ONE * _pop.position


func _process(delta: float) -> void:
	_t += delta
	_pop.step(delta)
	var a := 1.0
	if _t < IN_SECONDS:
		a = _ease(_t / IN_SECONDS)
	elif _t > IN_SECONDS + HOLD_SECONDS:
		var u := (_t - IN_SECONDS - HOLD_SECONDS) / OUT_SECONDS
		a = 1.0 - _ease(u)
		if not BrandSettings.reduced_motion:
			_pop.target = 0.9
		if u >= 1.0:
			_finish()
			return
	modulate.a = a
	_place()
	queue_redraw()


func _finish() -> void:
	showing = false
	visible = false
	modulate.a = 0.0
	scale = Vector2.ONE
	_t = -1.0
	set_process(false)


static func _ease(u: float) -> float:
	u = clampf(u, 0.0, 1.0)
	return u * u * (3.0 - 2.0 * u)


func _draw() -> void:
	# The tail: a small rounded-off triangle pointing at Kato.
	var cx := size.x / 2.0
	var pts := PackedVector2Array([
		Vector2(cx - TAIL.x / 2.0, size.y - 1.0),
		Vector2(cx + TAIL.x / 2.0, size.y - 1.0),
		Vector2(cx + 1.0, size.y + TAIL.y),
		Vector2(cx - 1.0, size.y + TAIL.y),
	])
	draw_colored_polygon(pts, Tokens.COLOR_BRAND_PAPER)
