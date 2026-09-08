extends Control

@onready var narra_button = $"Inventory__frame/narra-button"
@onready var narra_quantity = $"Inventory__frame/narra-button/narra-quantity"
@onready var tropical_button = $"Inventory__frame/tropicalAlmond-button"
@onready var tropical_quantity = $"Inventory__frame/tropicalAlmond-button/tropicalAlmond-quantity"
@onready var apple_button = $"Inventory__frame/Apple-button"
@onready var apple_quantity = $"Inventory__frame/Apple-button/apple-quantity"
@onready var exit_button = $"Inventory__frame/exit-button"

func _ready() -> void:
	visible = false
	narra_button.pressed.connect(_on_seed_pressed.bind("narra_seed"))
	tropical_button.pressed.connect(_on_seed_pressed.bind("tropical_almond_seed"))
	apple_button.pressed.connect(_on_seed_pressed.bind("apple_seed"))
	exit_button.pressed.connect(close_inventory)

func open_inventory() -> void:
	_refresh_quantities()
	visible = true

func close_inventory() -> void:
	visible = false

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
