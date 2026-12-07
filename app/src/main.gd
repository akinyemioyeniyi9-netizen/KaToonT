extends Control
## Placeholder boot screen for the Phase 0 foundation.
## Replaced by the app shell in PR-11; kept deliberately tiny.


func _ready() -> void:
	var label := $Label as Label
	label.text = "KaToonT"
