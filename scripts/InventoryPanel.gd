extends Control

# Margin kept between the popped-up card and the edge of the screen.
const CARD_MARGIN := 16.0

@onready var narra_button = $"Inventory__frame/narra-button"
@onready var narra_quantity = $"Inventory__frame/narra-button/narra-quantity"
@onready var tropical_button = $"Inventory__frame/tropicalAlmond-button"
@onready var tropical_quantity = $"Inventory__frame/tropicalAlmond-button/tropicalAlmond-quantity"
@onready var apple_button = $"Inventory__frame/Apple-button"
@onready var apple_quantity = $"Inventory__frame/Apple-button/apple-quantity"
@onready var exit_button = $"Inventory__frame/exit-button"

var _overlay: Control
var _cards: Array[TextureRect] = []

func _ready() -> void:
	visible = false

	narra_button.pressed.connect(_on_seed_pressed.bind("narra_seed"))
	tropical_button.pressed.connect(_on_seed_pressed.bind("tropical_almond_seed"))
	apple_button.pressed.connect(_on_seed_pressed.bind("apple_seed"))
	exit_button.pressed.connect(close_inventory)

	_build_overlay()
	_setup_description_button("NarraDescription_Button")
	_setup_description_button("TropicalAlmondDescription_Button")
	_setup_description_button("AppleDescription_Button")

func open_inventory() -> void:
	_refresh_quantities()
	visible = true

func close_inventory() -> void:
	close_description()
	visible = false

# --- Description cards ------------------------------------------------------

# A full-screen layer that holds the cards. It is the last child of this node so
# it draws above the inventory, and MOUSE_FILTER_STOP means that while a card is
# up the seed buttons underneath cannot be pressed by accident.
func _build_overlay() -> void:
	_overlay = Control.new()
	_overlay.name = "DescriptionOverlay"
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_overlay.visible = false
	add_child(_overlay)

	var dim := ColorRect.new()
	dim.name = "Dim"
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(dim)

	_overlay.gui_input.connect(_on_overlay_input)

# Takes the TextureRect that is already sitting inside the description button,
# moves it onto the overlay, and makes it fill the screen by aspect so it is
# centred at any resolution. The button then just shows and hides it.
func _setup_description_button(node_name: String) -> void:
	var button := get_node_or_null(NodePath(node_name)) as Button
	if button == null:
		push_warning("InventoryPanel: no node named '%s'." % node_name)
		return

	var card: TextureRect = null
	for child in button.get_children():
		if child is TextureRect:
			card = child as TextureRect
			break

	if card == null:
		push_warning("InventoryPanel: '%s' has no TextureRect child to pop up." % node_name)
		return

	if card.texture == null:
		push_warning("InventoryPanel: the TextureRect under '%s' has no texture assigned." % node_name)

	button.remove_child(card)
	_overlay.add_child(card)

	# Undo the tiny scale and hand-placed offsets it had inside the 8x8 button.
	card.scale = Vector2.ONE
	card.rotation = 0.0
	card.pivot_offset = Vector2.ZERO
	card.set_anchors_preset(Control.PRESET_FULL_RECT)
	card.offset_left = CARD_MARGIN
	card.offset_top = CARD_MARGIN
	card.offset_right = -CARD_MARGIN
	card.offset_bottom = -CARD_MARGIN - 28.0
	card.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	card.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.visible = false
	_cards.append(card)

	# Without this the default grey Button box shows through the hotspot.
	var empty := StyleBoxEmpty.new()
	button.add_theme_stylebox_override("normal", empty)
	button.add_theme_stylebox_override("hover", empty)
	button.add_theme_stylebox_override("pressed", empty)
	button.add_theme_stylebox_override("focus", empty)

	button.pressed.connect(show_description.bind(card))

func show_description(card: TextureRect) -> void:
	if _overlay == null or card == null:
		return
	for c in _cards:
		c.visible = (c == card)
	_overlay.visible = true
	_overlay.move_to_front()

func close_description() -> void:
	if _overlay != null:
		_overlay.visible = false

func _on_overlay_input(event: InputEvent) -> void:
	var tapped := false
	if event is InputEventMouseButton and event.pressed:
		tapped = true
	elif event is InputEventScreenTouch and event.pressed:
		tapped = true
	if tapped:
		close_description()
		_overlay.accept_event()

func _unhandled_input(event: InputEvent) -> void:
	if _overlay != null and _overlay.visible and event.is_action_pressed("ui_cancel"):
		close_description()
		get_viewport().set_input_as_handled()

# --- Seeds ------------------------------------------------------------------

func _refresh_quantities() -> void:
	var players = get_tree().get_nodes_in_group("player")
	if players.is_empty():
		return
	var player = players[0]
	narra_quantity.text = str(int(player.seeds.get("narra_seed", 0)))
	tropical_quantity.text = str(int(player.seeds.get("tropical_almond_seed", 0)))
	apple_quantity.text = str(int(player.seeds.get("apple_seed", 0)))

func _on_seed_pressed(seed_type_key: String) -> void:
	var players = get_tree().get_nodes_in_group("player")
	if players.is_empty():
		return
	var player = players[0]
	if int(player.seeds.get(seed_type_key, 0)) <= 0:
		print("You don't own any ", seed_type_key, " yet — visit the Seed Shop!")
		return
	player.select_seed(seed_type_key)
	close_inventory()
