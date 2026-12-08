class_name KuiLineIcon
extends Control
## KUI V2 line icons, drawn in code so they stay crisp at any size and take
## their colour from tokens. Shapes follow the Sponsor's Studios V2 and
## Creative Hub V2 concept images: rounded 2 px strokes, simple silhouettes.
## Decorative only: the button that holds an icon carries the spoken name.

const NAMES: Array[StringName] = [
	&"back", &"undo", &"redo", &"check", &"select", &"move", &"rotate", &"scale",
	&"frame", &"cube", &"shape", &"material", &"layers", &"group", &"gear", &"grid",
	&"align", &"mirror", &"trash", &"play", &"person", &"face", &"hair", &"shirt",
	&"style", &"sparkle", &"snap", &"home", &"folder", &"people", &"star", &"expand",
	&"sprout", &"compass", &"clapper", &"mic", &"run", &"tree", &"blocks",
]

@export var icon: StringName = &"cube":
	set(v):
		icon = v
		queue_redraw()
@export var colour: Color = Tokens.COLOR_LOGO_PEARL:
	set(v):
		colour = v
		queue_redraw()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(24, 24)


static func make(name: StringName, px: float, tint: Color = Tokens.COLOR_LOGO_PEARL) -> KuiLineIcon:
	var i := KuiLineIcon.new()
	i.icon = name
	i.colour = tint
	i.custom_minimum_size = Vector2(px, px)
	i.size = Vector2(px, px)
	return i


func _p(pts: Array) -> PackedVector2Array:
	var s := minf(size.x, size.y)
	var o := (size - Vector2(s, s)) / 2.0
	var a := PackedVector2Array()
	for q: Vector2 in pts:
		a.append(o + q * s)
	return a


func _line(pts: Array, w: float) -> void:
	draw_polyline(_p(pts), colour, w, true)


func _arc(centre: Vector2, r: float, a0: float, a1: float, w: float) -> void:
	var s := minf(size.x, size.y)
	var o := (size - Vector2(s, s)) / 2.0
	draw_arc(o + centre * s, r * s, a0, a1, 24, colour, w, true)


func _fill(pts: Array) -> void:
	draw_colored_polygon(_p(pts), colour)


func _draw() -> void:
	var s := minf(size.x, size.y)
	var w := maxf(1.5, s / 12.0)
	var c := Vector2(0.5, 0.5)
	match icon:
		&"back":
			_line([Vector2(0.6, 0.2), Vector2(0.3, 0.5), Vector2(0.6, 0.8)], w)
		&"undo", &"redo":
			var f := 1.0 if icon == &"undo" else -1.0
			_arc(Vector2(0.5, 0.56), 0.28, PI if f > 0 else 0.0, TAU if f > 0 else -PI, w)
			var t := Vector2(0.5 - f * 0.28, 0.56)
			_line([t + Vector2(-f * 0.13, -0.12), t, t + Vector2(f * 0.12, -0.13)], w)
		&"check":
			_line([Vector2(0.18, 0.52), Vector2(0.42, 0.75), Vector2(0.84, 0.28)], w * 1.2)
		&"select":
			_fill([Vector2(0.25, 0.12), Vector2(0.78, 0.55), Vector2(0.52, 0.58), Vector2(0.66, 0.88), Vector2(0.55, 0.92), Vector2(0.42, 0.62), Vector2(0.25, 0.8)])
		&"move":
			for d: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
				var e := c + d * 0.42
				_line([c, e], w)
				var n := Vector2(-d.y, d.x)
				_line([e - d * 0.13 + n * 0.11, e, e - d * 0.13 - n * 0.11], w)
		&"rotate":
			_arc(c, 0.34, -PI * 0.2, PI * 1.45, w)
			var t := c + Vector2(cos(-PI * 0.2), sin(-PI * 0.2)) * 0.34
			_line([t + Vector2(-0.16, -0.03), t, t + Vector2(0.03, -0.17)], w)
		&"scale":
			_line([c - Vector2(0.32, 0.32), c + Vector2(0.32, 0.32)], w)
			_line([c - Vector2(-0.32, 0.32), c + Vector2(-0.32, 0.32)], w)
			for k: Vector2 in [Vector2(1, 1), Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1)]:
				var e := c + k * 0.32
				_line([e - Vector2(k.x * 0.16, 0), e, e - Vector2(0, k.y * 0.16)], w)
		&"frame", &"expand":
			var r := 0.36 if icon == &"frame" else 0.3
			for k: Vector2 in [Vector2(1, 1), Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1)]:
				var e := c + k * r
				_line([e - Vector2(k.x * 0.2, 0), e, e - Vector2(0, k.y * 0.2)], w)
		&"cube":
			_line([Vector2(0.5, 0.12), Vector2(0.86, 0.3), Vector2(0.5, 0.48), Vector2(0.14, 0.3), Vector2(0.5, 0.12)], w)
			_line([Vector2(0.14, 0.3), Vector2(0.14, 0.72), Vector2(0.5, 0.9), Vector2(0.86, 0.72), Vector2(0.86, 0.3)], w)
			_line([Vector2(0.5, 0.48), Vector2(0.5, 0.9)], w)
		&"group":
			for o: Vector2 in [Vector2(0.0, 0.12), Vector2(-0.2, -0.16), Vector2(0.2, -0.16)]:
				_line([Vector2(0.5, 0.32) + o, Vector2(0.7, 0.42) + o, Vector2(0.5, 0.52) + o, Vector2(0.3, 0.42) + o, Vector2(0.5, 0.32) + o], w * 0.9)
				_line([Vector2(0.3, 0.42) + o, Vector2(0.3, 0.62) + o, Vector2(0.5, 0.72) + o, Vector2(0.7, 0.62) + o, Vector2(0.7, 0.42) + o], w * 0.9)
		&"layers":
			for y: float in [0.0, 0.18, 0.36]:
				_line([Vector2(0.5, 0.18 + y), Vector2(0.88, 0.34 + y), Vector2(0.5, 0.5 + y), Vector2(0.12, 0.34 + y), Vector2(0.5, 0.18 + y)], w)
		&"shape":
			_line([Vector2(0.5, 0.14), Vector2(0.88, 0.82), Vector2(0.12, 0.82), Vector2(0.5, 0.14)], w)
		&"material":
			_arc(c, 0.38, 0, TAU, w)
			_arc(c + Vector2(0.12, -0.12), 0.38, PI * 0.5, PI * 1.05, w * 0.8)
		&"gear":
			_arc(c, 0.16, 0, TAU, w)
			_arc(c, 0.32, 0, TAU, w)
			for i in 8:
				var a := i * TAU / 8.0
				_line([c + Vector2(cos(a), sin(a)) * 0.32, c + Vector2(cos(a), sin(a)) * 0.45], w * 1.4)
		&"grid":
			for i in 4:
				var x := 0.14 + i * 0.24
				_line([Vector2(x, 0.14), Vector2(x, 0.86)], w * 0.8)
				_line([Vector2(0.14, x), Vector2(0.86, x)], w * 0.8)
		&"align":
			_line([Vector2(0.5, 0.08), Vector2(0.5, 0.92)], w)
			_line([Vector2(0.36, 0.22), Vector2(0.5, 0.08), Vector2(0.64, 0.22)], w)
			_line([Vector2(0.36, 0.78), Vector2(0.5, 0.92), Vector2(0.64, 0.78)], w)
			_line([Vector2(0.2, 0.5), Vector2(0.8, 0.5)], w)
		&"mirror":
			_line([Vector2(0.5, 0.08), Vector2(0.5, 0.92)], w * 0.8)
			_line([Vector2(0.4, 0.25), Vector2(0.12, 0.75), Vector2(0.4, 0.75), Vector2(0.4, 0.25)], w)
			_line([Vector2(0.6, 0.25), Vector2(0.88, 0.75), Vector2(0.6, 0.75), Vector2(0.6, 0.25)], w)
		&"trash":
			_line([Vector2(0.16, 0.26), Vector2(0.84, 0.26)], w)
			_line([Vector2(0.38, 0.26), Vector2(0.4, 0.12), Vector2(0.6, 0.12), Vector2(0.62, 0.26)], w)
			_line([Vector2(0.24, 0.26), Vector2(0.3, 0.9), Vector2(0.7, 0.9), Vector2(0.76, 0.26)], w)
		&"play":
			_fill([Vector2(0.3, 0.16), Vector2(0.84, 0.5), Vector2(0.3, 0.84)])
		&"person":
			_arc(Vector2(0.5, 0.3), 0.17, 0, TAU, w)
			_arc(Vector2(0.5, 0.95), 0.34, PI, TAU, w)
		&"people":
			_arc(Vector2(0.38, 0.32), 0.15, 0, TAU, w)
			_arc(Vector2(0.38, 0.92), 0.3, PI, TAU, w)
			_arc(Vector2(0.7, 0.36), 0.12, -PI * 0.6, PI * 0.9, w)
			_arc(Vector2(0.72, 0.9), 0.22, PI * 1.35, TAU, w)
		&"face":
			_arc(c, 0.4, 0, TAU, w)
			draw_circle(_p([Vector2(0.36, 0.42)])[0], s * 0.05, colour)
			draw_circle(_p([Vector2(0.64, 0.42)])[0], s * 0.05, colour)
			_arc(Vector2(0.5, 0.54), 0.18, PI * 0.15, PI * 0.85, w)
		&"hair":
			_arc(Vector2(0.5, 0.62), 0.36, PI, TAU, w)
			_line([Vector2(0.14, 0.62), Vector2(0.14, 0.86)], w)
			_line([Vector2(0.86, 0.62), Vector2(0.86, 0.86)], w)
			_line([Vector2(0.3, 0.36), Vector2(0.46, 0.5), Vector2(0.62, 0.32)], w)
		&"shirt":
			_line([Vector2(0.35, 0.14), Vector2(0.1, 0.3), Vector2(0.2, 0.48), Vector2(0.28, 0.42), Vector2(0.28, 0.88), Vector2(0.72, 0.88), Vector2(0.72, 0.42), Vector2(0.8, 0.48), Vector2(0.9, 0.3), Vector2(0.65, 0.14), Vector2(0.5, 0.24), Vector2(0.35, 0.14)], w)
		&"style", &"sparkle":
			_fill([Vector2(0.5, 0.08), Vector2(0.6, 0.4), Vector2(0.92, 0.5), Vector2(0.6, 0.6), Vector2(0.5, 0.92), Vector2(0.4, 0.6), Vector2(0.08, 0.5), Vector2(0.4, 0.4)])
			if icon == &"style":
				_fill([Vector2(0.8, 0.08), Vector2(0.84, 0.18), Vector2(0.94, 0.22), Vector2(0.84, 0.26), Vector2(0.8, 0.36), Vector2(0.76, 0.26), Vector2(0.66, 0.22), Vector2(0.76, 0.18)])
		&"snap":
			_arc(Vector2(0.5, 0.45), 0.28, PI, TAU, w * 1.4)
			_line([Vector2(0.22, 0.45), Vector2(0.22, 0.8)], w * 1.4)
			_line([Vector2(0.78, 0.45), Vector2(0.78, 0.8)], w * 1.4)
		&"home":
			_line([Vector2(0.12, 0.48), Vector2(0.5, 0.14), Vector2(0.88, 0.48)], w)
			_line([Vector2(0.22, 0.4), Vector2(0.22, 0.86), Vector2(0.78, 0.86), Vector2(0.78, 0.4)], w)
			_line([Vector2(0.42, 0.86), Vector2(0.42, 0.62), Vector2(0.58, 0.62), Vector2(0.58, 0.86)], w)
		&"folder":
			_line([Vector2(0.1, 0.24), Vector2(0.38, 0.24), Vector2(0.46, 0.34), Vector2(0.9, 0.34), Vector2(0.9, 0.82), Vector2(0.1, 0.82), Vector2(0.1, 0.24)], w)
			_line([Vector2(0.1, 0.44), Vector2(0.9, 0.44)], w)
		&"star":
			var pts: Array = []
			for i in 11:
				var a := -PI / 2.0 + i * PI / 5.0
				var r := 0.42 if i % 2 == 0 else 0.18
				pts.append(c + Vector2(cos(a), sin(a)) * r)
			_line(pts, w)
		&"sprout":
			_line([Vector2(0.5, 0.9), Vector2(0.5, 0.45)], w)
			_fill([Vector2(0.5, 0.5), Vector2(0.3, 0.42), Vector2(0.16, 0.24), Vector2(0.36, 0.26), Vector2(0.5, 0.42)])
			_fill([Vector2(0.5, 0.42), Vector2(0.64, 0.2), Vector2(0.88, 0.14), Vector2(0.8, 0.34), Vector2(0.5, 0.5)])
		&"compass":
			_arc(c, 0.4, 0, TAU, w)
			_fill([Vector2(0.64, 0.3), Vector2(0.56, 0.56), Vector2(0.44, 0.44)])
			_line([Vector2(0.64, 0.3), Vector2(0.56, 0.56), Vector2(0.36, 0.7), Vector2(0.44, 0.44), Vector2(0.64, 0.3)], w * 0.8)
		&"clapper":
			_line([Vector2(0.12, 0.42), Vector2(0.88, 0.42), Vector2(0.88, 0.86), Vector2(0.12, 0.86), Vector2(0.12, 0.42)], w)
			_line([Vector2(0.12, 0.42), Vector2(0.84, 0.2)], w)
			_line([Vector2(0.12, 0.42), Vector2(0.1, 0.3), Vector2(0.82, 0.08), Vector2(0.84, 0.2)], w)
			_fill([Vector2(0.44, 0.54), Vector2(0.62, 0.64), Vector2(0.44, 0.74)])
		&"mic":
			_line([Vector2(0.38, 0.2), Vector2(0.38, 0.5)], w)
			_line([Vector2(0.62, 0.2), Vector2(0.62, 0.5)], w)
			_arc(Vector2(0.5, 0.2), 0.12, PI, TAU, w)
			_arc(Vector2(0.5, 0.5), 0.12, 0, PI, w)
			_arc(Vector2(0.5, 0.5), 0.24, 0, PI, w)
			_line([Vector2(0.5, 0.74), Vector2(0.5, 0.9)], w)
			_line([Vector2(0.34, 0.9), Vector2(0.66, 0.9)], w)
		&"run":
			_arc(Vector2(0.62, 0.16), 0.09, 0, TAU, w)
			_line([Vector2(0.56, 0.3), Vector2(0.46, 0.58), Vector2(0.62, 0.72), Vector2(0.58, 0.92)], w * 1.2)
			_line([Vector2(0.46, 0.58), Vector2(0.3, 0.74), Vector2(0.14, 0.72)], w * 1.2)
			_line([Vector2(0.3, 0.42), Vector2(0.52, 0.34), Vector2(0.66, 0.48), Vector2(0.82, 0.46)], w * 1.2)
		&"tree":
			_arc(Vector2(0.5, 0.38), 0.26, 0, TAU, w)
			_line([Vector2(0.5, 0.64), Vector2(0.5, 0.9)], w * 1.3)
			_line([Vector2(0.24, 0.9), Vector2(0.76, 0.9)], w)
		&"blocks":
			_line([Vector2(0.1, 0.56), Vector2(0.46, 0.56), Vector2(0.46, 0.88), Vector2(0.1, 0.88), Vector2(0.1, 0.56)], w)
			_line([Vector2(0.54, 0.56), Vector2(0.9, 0.56), Vector2(0.9, 0.88), Vector2(0.54, 0.88), Vector2(0.54, 0.56)], w)
			_line([Vector2(0.32, 0.2), Vector2(0.68, 0.2), Vector2(0.68, 0.52), Vector2(0.32, 0.52), Vector2(0.32, 0.2)], w)
			for k: Vector2 in [Vector2(0.2, 0.52), Vector2(0.36, 0.52), Vector2(0.64, 0.52), Vector2(0.8, 0.52), Vector2(0.42, 0.16), Vector2(0.58, 0.16)]:
				_line([k - Vector2(0.04, 0), k + Vector2(0.04, 0)], w * 1.6)
