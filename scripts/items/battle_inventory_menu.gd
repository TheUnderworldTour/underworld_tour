extends CanvasLayer

@onready var _toggle: Button = $ItemsButton
@onready var _panel: PanelContainer = $ItemsPanel
@onready var _scroll: ScrollContainer = $ItemsPanel/Content/Scroll
@onready var _items: GridContainer = $ItemsPanel/Content/Scroll/Items
@onready var _empty: Label = $ItemsPanel/Content/Empty
@onready var _close: Button = $ItemsPanel/Content/Actions/CloseButton
@onready var _demo: Button = $ItemsPanel/Content/Actions/DemoItemsButton

var _owns_pause: bool = false


func _ready() -> void:
	_toggle.pressed.connect(_on_items_button_pressed)
	_close.pressed.connect(_on_close_button_pressed)
	_demo.pressed.connect(_on_demo_items_button_pressed)
	GameState.inventory_changed.connect(_on_game_state_inventory_changed)
	_refresh_items()


func _input(event: InputEvent) -> void:
	if _panel.visible and event.is_action_pressed("ui_cancel"):
		_set_open(false)
		get_viewport().set_input_as_handled()


func _exit_tree() -> void:
	if _owns_pause:
		get_tree().paused = false


func _on_items_button_pressed() -> void:
	_set_open(not _panel.visible)


func _on_demo_items_button_pressed() -> void:
	if not GameState.equip_demo_items():
		_demo.text = "Could not save demo items"
		return
	_set_open(false)
	var result: Error = get_tree().reload_current_scene()
	if result != OK:
		push_error("Could not restart the battle.")


func _on_close_button_pressed() -> void:
	_set_open(false)


func _on_game_state_inventory_changed() -> void:
	_refresh_items()


func _set_open(open: bool) -> void:
	_panel.visible = open
	if open:
		_refresh_items()
		_scroll.scroll_vertical = 0
		_owns_pause = not get_tree().paused
		get_tree().paused = true
		_close.grab_focus()
	elif _owns_pause:
		get_tree().paused = false
		_owns_pause = false


func _refresh_items() -> void:
	for child: Node in _items.get_children():
		_items.remove_child(child)
		child.queue_free()
	var inventory: Dictionary[StringName, int] = GameState.get_battle_loadout()
	_empty.visible = inventory.is_empty()
	_scroll.visible = not inventory.is_empty()
	var item_ids: Array[StringName] = inventory.keys()
	item_ids.sort()
	for item_id: StringName in item_ids:
		_items.add_child(_create_item_card(item_id, inventory[item_id]))


func _create_item_card(item_id: StringName, count: int) -> PanelContainer:
	var definition: ItemDefinition = GameState.get_item_definition(item_id)
	var card: PanelContainer = PanelContainer.new()
	card.theme_type_variation = &"ItemCard"
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var content: VBoxContainer = VBoxContainer.new()
	content.add_theme_constant_override("separation", 6)
	card.add_child(content)

	var header: HBoxContainer = HBoxContainer.new()
	header.add_theme_constant_override("separation", 6)
	content.add_child(header)

	if definition != null and definition.icon != null:
		var icon: TextureRect = TextureRect.new()
		icon.texture = definition.icon
		icon.custom_minimum_size = Vector2(28, 28)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		header.add_child(icon)

	var item_name: Label = Label.new()
	item_name.text = definition.display_name if definition != null else String(item_id)
	item_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	item_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	item_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	header.add_child(item_name)

	var quantity: Label = Label.new()
	quantity.text = "×%d" % count
	quantity.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	quantity.add_theme_font_size_override("font_size", 14)
	header.add_child(quantity)

	if definition != null and not definition.description.is_empty():
		var description: Label = Label.new()
		description.text = definition.description
		description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		description.add_theme_font_size_override("font_size", 14)
		description.add_theme_color_override("font_color", Color("#ecd4bf"))
		content.add_child(description)

	return card
