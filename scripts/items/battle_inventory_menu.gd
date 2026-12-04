extends CanvasLayer

const MAX_QUANTITY: int = 2147483647

@onready var _toggle: Button = $ItemsButton
@onready var _panel: PanelContainer = $ItemsPanel
@onready var _title: Label = $ItemsPanel/Content/Title
@onready var _scroll: ScrollContainer = $ItemsPanel/Content/Scroll
@onready var _items: GridContainer = $ItemsPanel/Content/Scroll/Items
@onready var _empty: Label = $ItemsPanel/Content/Empty
@onready var _catalog_scroll: ScrollContainer = $ItemsPanel/Content/CatalogScroll
@onready var _catalog: VBoxContainer = $ItemsPanel/Content/CatalogScroll/Catalog
@onready var _add: Button = $ItemsPanel/Content/Actions/AddItemButton
@onready var _restart: Button = $ItemsPanel/Content/Actions/RestartButton
@onready var _close: Button = $ItemsPanel/Content/Actions/CloseButton

var _starting_loadout: Dictionary[StringName, int]
var _sandbox_loadout: Dictionary[StringName, int]
var _cards: Dictionary[StringName, PanelContainer]
var _catalog_buttons: Dictionary[StringName, Button]
var _owns_pause: bool = false


func _ready() -> void:
	_starting_loadout = GameState.get_battle_loadout()
	_sandbox_loadout = _starting_loadout.duplicate()
	_toggle.pressed.connect(_on_items_button_pressed)
	_close.pressed.connect(_on_close_button_pressed)
	_add.pressed.connect(_on_add_item_button_pressed)
	_restart.pressed.connect(_on_restart_button_pressed)

	var item_ids: Array[StringName] = _sandbox_loadout.keys()
	item_ids.sort()
	for item_id: StringName in item_ids:
		_add_card(item_id)

	for definition: ItemDefinition in ItemCatalog.DEFINITIONS:
		var button: Button = Button.new()
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.pressed.connect(_change_quantity.bind(definition.id, 1))
		_catalog.add_child(button)
		_catalog_buttons[definition.id] = button
		_update_catalog_button(definition.id)

	_show_catalog(false)


func _input(event: InputEvent) -> void:
	if _panel.visible and event.is_action_pressed("ui_cancel"):
		_set_open(false)
		get_viewport().set_input_as_handled()


func _exit_tree() -> void:
	if _owns_pause:
		get_tree().paused = false


func _on_items_button_pressed() -> void:
	_set_open(not _panel.visible)


func _on_close_button_pressed() -> void:
	_set_open(false)


func _on_add_item_button_pressed() -> void:
	_show_catalog(not _catalog_scroll.visible)


func _on_restart_button_pressed() -> void:
	_restart.grab_focus()
	if _sandbox_loadout == _starting_loadout:
		return
	_set_open(false)
	var result: Error = get_tree().reload_current_scene()
	if result != OK:
		push_error("Could not restart the battle: %s" % error_string(result))
		return
	GameState.set_sandbox_loadout(_sandbox_loadout)


func _set_open(open: bool) -> void:
	if open:
		_panel.show()
		_show_catalog(false)
		_owns_pause = not get_tree().paused
		get_tree().paused = true
		_close.grab_focus()
	else:
		_close.grab_focus()
		_panel.hide()
		if _owns_pause:
			get_tree().paused = false
			_owns_pause = false


func _show_catalog(show_catalog: bool) -> void:
	_catalog_scroll.visible = show_catalog
	_title.text = "Available items" if show_catalog else "Items"
	_add.text = "Back" if show_catalog else "Add item"
	_update_inventory_view()


func _update_inventory_view() -> void:
	var viewing_inventory: bool = not _catalog_scroll.visible
	_scroll.visible = viewing_inventory and not _sandbox_loadout.is_empty()
	_empty.visible = viewing_inventory and _sandbox_loadout.is_empty()
	_restart.visible = _sandbox_loadout != _starting_loadout


func _change_quantity(item_id: StringName, amount: int) -> void:
	_set_quantity(item_id, clampi(_sandbox_loadout.get(item_id, 0) + amount, 0, MAX_QUANTITY))


func _set_quantity(item_id: StringName, count: int) -> void:
	var previous: int = _sandbox_loadout.get(item_id, 0)
	if count == previous:
		return
	if count == 0:
		_sandbox_loadout.erase(item_id)
		var card: PanelContainer = _cards[item_id]
		_cards.erase(item_id)
		card.hide()
		card.queue_free()
	else:
		_sandbox_loadout[item_id] = count
		if previous == 0:
			_add_card(item_id)
		else:
			var field: LineEdit = _cards[item_id].get_node("Content/Quantity/Value")
			field.text = str(count)
	_update_catalog_button(item_id)
	_update_inventory_view()


func _update_catalog_button(item_id: StringName) -> void:
	var button: Button = _catalog_buttons.get(item_id)
	if button != null:
		var definition: ItemDefinition = ItemCatalog.get_definition(item_id)
		var count: int = _sandbox_loadout.get(item_id, 0)
		button.text = "%s  ·  %d owned" % [definition.display_name, count]
		button.disabled = count == MAX_QUANTITY


func _add_card(item_id: StringName) -> void:
	var card: PanelContainer = _create_item_card(item_id)
	_cards[item_id] = card
	_items.add_child(card)


func _create_item_card(item_id: StringName) -> PanelContainer:
	var definition: ItemDefinition = GameState.get_item_definition(item_id)
	var card: PanelContainer = PanelContainer.new()
	card.theme_type_variation = &"ItemCard"
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var content: VBoxContainer = VBoxContainer.new()
	content.name = "Content"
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

	if definition != null and not definition.description.is_empty():
		var description: Label = Label.new()
		description.text = definition.description
		description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		description.add_theme_font_size_override("font_size", 14)
		description.add_theme_color_override("font_color", Color("#ecd4bf"))
		content.add_child(description)

	content.add_child(_create_quantity_controls(item_id))
	return card

func _create_quantity_controls(item_id: StringName) -> HBoxContainer:
	var controls: HBoxContainer = HBoxContainer.new()
	controls.name = "Quantity"
	controls.add_theme_constant_override("separation", 4)

	var decrease: Button = Button.new()
	decrease.name = "Decrease"
	decrease.text = "−"
	decrease.custom_minimum_size.x = 32
	decrease.tooltip_text = "Remove one copy"
	decrease.pressed.connect(_change_quantity.bind(item_id, -1))
	controls.add_child(decrease)

	var field: LineEdit = LineEdit.new()
	field.name = "Value"
	field.text = str(_sandbox_loadout[item_id])
	field.alignment = HORIZONTAL_ALIGNMENT_CENTER
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	field.select_all_on_focus = true
	field.tooltip_text = "Item quantity"
	field.text_submitted.connect(_on_quantity_submitted.bind(field))
	field.focus_exited.connect(_commit_quantity.bind(item_id, field))
	controls.add_child(field)

	var increase: Button = Button.new()
	increase.name = "Increase"
	increase.text = "+"
	increase.custom_minimum_size.x = 32
	increase.tooltip_text = "Add one copy"
	increase.pressed.connect(_change_quantity.bind(item_id, 1))
	controls.add_child(increase)

	return controls


func _on_quantity_submitted(_text: String, field: LineEdit) -> void:
	field.release_focus()


func _commit_quantity(item_id: StringName, field: LineEdit) -> void:
	var text: String = field.text.strip_edges()
	if text.is_valid_int():
		var count: float = text.to_float()
		if count >= 0 and count <= MAX_QUANTITY:
			_set_quantity(item_id, int(count))
	field.text = str(_sandbox_loadout.get(item_id, 0))
