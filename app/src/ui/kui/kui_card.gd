class_name KuiCard
extends PanelContainer
## Content card on the Ink panel colour (KAT-004 content group). `title` is
## shown in the display face; children go in the content area.

@export var title: String = "":
	set(value):
		title = value
		if is_node_ready():
			_title_label.text = value
			_title_label.visible = not value.is_empty()
			accessibility_name = value

var _title_label: Label
var content: VBoxContainer


func _ready() -> void:
	theme_type_variation = &"KuiCard"
	content = VBoxContainer.new()
	content.add_theme_constant_override(&"separation", Tokens.SPACE_3)
	_title_label = Label.new()
	_title_label.add_theme_font_size_override(&"font_size", Tokens.FONT_SIZE_SECTION)
	_title_label.add_theme_color_override(&"font_color", Tokens.COLOR_BRAND_PAPER)
	_title_label.text = title
	_title_label.visible = not title.is_empty()
	content.add_child(_title_label)
	add_child(content)
	accessibility_name = title
