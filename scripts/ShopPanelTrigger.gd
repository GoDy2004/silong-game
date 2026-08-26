extends Panel

# Attach this to CanvasLayer/ShopPanel in game.tscn.
# ShopPanel is a plain Panel (not a Button), so it needs its own click
# detection to open the shop.
#
# Requires the "Shop" autoload from Shop.gd to be set up
# (Project Settings > Autoload > Shop.gd named "Shop").

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP

func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.pressed:
		_open_shop()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_open_shop()

func _open_shop() -> void:
	if has_node("/root/Shop"):
		get_node("/root/Shop").open_shop()
	else:
		print("Shop autoload not found — add Shop.gd as an autoload named 'Shop'.")
