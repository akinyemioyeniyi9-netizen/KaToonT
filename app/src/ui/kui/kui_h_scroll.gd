class_name KuiHScroll
extends ScrollContainer
## A row that swipes sideways with no visible scrollbar (carousels, chip rows,
## the colour strip). Its height is its content's height. Keyboard and screen
## reader focus still scroll the focused control into view.


func _init() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	follow_focus = true
	size_flags_horizontal = Control.SIZE_EXPAND_FILL


## The row of controls inside, spaced like the rest of the touch UI.
func row(separation: int = Tokens.TOUCH_GAP) -> HBoxContainer:
	var box := HBoxContainer.new()
	box.add_theme_constant_override(&"separation", separation)
	add_child(box)
	return box
