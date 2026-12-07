extends Control
## Boot screen. Phase 0 shows the PR-05 Kato assembly proof under the
## wordmark; replaced by the app shell in PR-11. The animated launch
## identity (LaunchScreen) plays over it on start.

## Set false to skip the launch identity (tests and tools).
@export var play_launch_identity := true


func _ready() -> void:
	var label := $Label as Label
	label.text = "KaToonT"
	var proof := AssemblyProof.new()
	proof.name = "AssemblyProof"
	add_child(proof)
	move_child(proof, 0)
	label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	label.offset_top = Tokens.SPACE_4
	label.add_theme_font_size_override(&"font_size", Tokens.FONT_SIZE_SECTION)
	label.add_theme_color_override(&"font_color", Tokens.COLOR_BRAND_PAPER)
	if BrandFonts.display() != null:
		label.add_theme_font_override(&"font", BrandFonts.display())
	if play_launch_identity:
		var launch := LaunchScreen.new()
		launch.name = "LaunchScreen"
		add_child(launch)
