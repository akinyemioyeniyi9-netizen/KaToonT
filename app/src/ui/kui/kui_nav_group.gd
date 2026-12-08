class_name KuiNavGroup
extends KuiGlass
## KUI V2 navigation group on a glass panel: the studios' left tool rail
## (labelled, or icons only) and the phone tab bar. Exactly one item is
## selected; choosing one emits `picked`.

signal picked(id: StringName)
signal feedback(state: StringName)

var layout := KuiNavItem.Layout.ROW
var selected_id: StringName
var _box: BoxContainer
var _group := ButtonGroup.new()
var _items: Dictionary[StringName, KuiNavItem] = {}


## items: Array of [id, label, icon]. vertical: rail (true) or tab bar (false).
static func make(items: Array, vertical: bool, item_layout: KuiNavItem.Layout) -> KuiNavGroup:
	var g := KuiNavGroup.new()
	g.layout = item_layout
	g.padding = Tokens.SPACE_2
	g._box = VBoxContainer.new() if vertical else HBoxContainer.new()
	g._box.add_theme_constant_override(&"separation", Tokens.SPACE_1)
	g.add_child(g._box)
	for it: Array in items:
		g.add_item(StringName(it[0]), String(it[1]), StringName(it[2]))
	if not items.is_empty():
		g.select(StringName(items[0][0]))
	return g


func add_item(item_id: StringName, label_text: String, icon_name: StringName) -> KuiNavItem:
	var n := KuiNavItem.make(item_id, label_text, icon_name, layout)
	n.button_group = _group
	if _box is HBoxContainer:
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	n.pressed.connect(func() -> void: _on_pressed(item_id))
	n.feedback.connect(func(st: StringName) -> void: feedback.emit(st))
	_box.add_child(n)
	_items[item_id] = n
	return n


func _on_pressed(item_id: StringName) -> void:
	if item_id == selected_id:
		return
	selected_id = item_id
	picked.emit(item_id)


## Selects without emitting `picked` (restoring state).
func select(item_id: StringName) -> bool:
	if not _items.has(item_id):
		return false
	selected_id = item_id
	for k: StringName in _items:
		_items[k].set_selected(k == item_id)
	return true


func item(item_id: StringName) -> KuiNavItem:
	return _items.get(item_id)


func ids() -> Array[StringName]:
	var out: Array[StringName] = []
	out.assign(_items.keys())
	return out
