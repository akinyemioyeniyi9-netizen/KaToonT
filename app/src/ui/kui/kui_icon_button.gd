class_name KuiIconButton
extends KuiButton
## Icon-only button. An accessible name is mandatory (KAT-004 iconography);
## `accessible_label` is the text read by VoiceOver and TalkBack and shown as
## the tooltip. Without one the button reports itself as invalid.

@export var accessible_label: String = "":
	set(value):
		accessible_label = value
		tooltip_text = value
		accessibility_name = value


func _ready() -> void:
	super._ready()
	icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	expand_icon = false
	custom_minimum_size = Vector2(BrandSettings.min_touch(), BrandSettings.min_touch())


func has_accessible_name() -> bool:
	return not accessible_label.strip_edges().is_empty()
