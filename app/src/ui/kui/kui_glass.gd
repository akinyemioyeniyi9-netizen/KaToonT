class_name KuiGlass
extends Container
## KUI V2 frosted-glass panel (Sponsor-led Studios V2 / Creative Hub V2
## direction). The 3D scene behind it shows through blurred and tinted violet.
## Children are laid out inside `padding`. Reduce Transparency (or a low
## quality tier) swaps the blur for a solid panel of the same colour.

const SHADER := preload("res://src/ui/kui/kui_glass.gdshader")
const TINT_ALPHA := 0.78

## Blur mip level for the whole app; quality tiers lower it on slower phones.
static var blur_level := 3.5
## Accessibility and low tier: draw solid panels with no screen read-back.
static var solid := false

@export var radius := float(Tokens.RADIUS_PANEL)
@export var padding := float(Tokens.SPACE_4)

var _copy: BackBufferCopy
var _face: ColorRect


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_copy = BackBufferCopy.new()
	_copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	add_child(_copy, false, Node.INTERNAL_MODE_FRONT)
	_face = ColorRect.new()
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_face, false, Node.INTERNAL_MODE_FRONT)
	_apply()


func _notification(what: int) -> void:
	if what == NOTIFICATION_SORT_CHILDREN:
		_face.position = Vector2.ZERO
		_face.size = size
		var inner := Rect2(Vector2(padding, padding), size - Vector2(padding, padding) * 2.0)
		for c in get_children():
			if c is Control and (c as Control).visible:
				fit_child_in_rect(c as Control, inner)
		_apply()


func _get_minimum_size() -> Vector2:
	var m := Vector2.ZERO
	for c in get_children():
		if c is Control and (c as Control).visible:
			m = m.max((c as Control).get_combined_minimum_size())
	return m + Vector2(padding, padding) * 2.0


func _apply() -> void:
	_copy.visible = not solid
	_face.visible = not solid
	queue_redraw()
	if solid:
		return
	var m := _face.material as ShaderMaterial
	if m == null:
		m = ShaderMaterial.new()
		m.shader = SHADER
		_face.material = m
	m.set_shader_parameter(&"size", size)
	m.set_shader_parameter(&"radius", radius)
	m.set_shader_parameter(&"tint", KuiTheme.fade(Tokens.COLOR_STUDIO_GLASS, TINT_ALPHA))
	m.set_shader_parameter(&"edge", KuiTheme.fade(Tokens.COLOR_STUDIO_GLASS_EDGE, 0.3))
	m.set_shader_parameter(&"blur", blur_level)


func _draw() -> void:
	if solid:
		draw_style_box(KuiTheme.box(Tokens.COLOR_STUDIO_GLASS, int(radius), KuiTheme.fade(Tokens.COLOR_STUDIO_GLASS_EDGE, 0.3), 1), Rect2(Vector2.ZERO, size))


## The panel face, for tests.
func face() -> ColorRect:
	return _face
