extends CanvasLayer

# ============================================================
# Wires the Menu panel and Seed Shop (Plants/Fruits tabs) into
# the game's existing HUD. Both panels were merged in as
# separate scenes (see Menu/Menu.tscn and SeedShop/*.tscn) and
# have no scripts of their own — all show/hide and button
# logic lives here so their original files stay untouched.
# ============================================================

@onready var menu = $MenuInstance
@onready var seed_shop_plants = $SeedShopPlantsInstance
@onready var seed_shop_fruits = $SeedShopFruitsInstance
@onready var menu_button = $Menu_Button

func _ready() -> void:
	menu_button.pressed.connect(_toggle_menu)

	# ---- Menu internal buttons ----
	menu.get_node("CloseMenuButton").pressed.connect(_close_menu)
	menu.get_node("MenuPanel/logoutButton").pressed.connect(_on_logout_pressed)

	# leaderboardButton / settingButton / pogButton: no destination screens
	# exist yet (see Phase 2 roadmap — 2.2 leaderboard screen is still
	# pending). Wired to a stub for now so tapping them doesn't silently
	# do nothing with no feedback.
	menu.get_node("MenuPanel/leaderboardButton").pressed.connect(_stub.bind("Leaderboard"))
	menu.get_node("MenuPanel/settingButton").pressed.connect(_stub.bind("Settings"))
	menu.get_node("MenuPanel/pogButton").pressed.connect(_stub.bind("POG"))

	# ---- Seed Shop tab switching ----
	# "Button" / "Button2" are the Plants/Fruits tab toggles built into
	# each scene by the seed shop's original design.
	seed_shop_plants.get_node("Shop Background Panel/Button2").pressed.connect(_show_fruits_tab)
	seed_shop_fruits.get_node("Shop Background Panel/Button2").pressed.connect(_show_plants_tab)

	# ---- Seed Shop exit buttons ----
	seed_shop_plants.get_node("Shop Background Panel/Exit Button").pressed.connect(close_seed_shop)
	seed_shop_fruits.get_node("Shop Background Panel/Exit Button").pressed.connect(close_seed_shop)

# ---------------- Menu ----------------

func _toggle_menu() -> void:
	menu.visible = not menu.visible

func _close_menu() -> void:
	menu.visible = false

func _on_logout_pressed() -> void:
	Api.logout()
	get_tree().change_scene_to_file("res://scenes_intro/LoginPage.tscn")

func _stub(label: String) -> void:
	print(label, " screen isn't built yet.")

# ---------------- Seed Shop ----------------

func open_seed_shop() -> void:
	seed_shop_plants.visible = true
	seed_shop_fruits.visible = false

func close_seed_shop() -> void:
	seed_shop_plants.visible = false
	seed_shop_fruits.visible = false

func _show_fruits_tab() -> void:
	seed_shop_plants.visible = false
	seed_shop_fruits.visible = true

func _show_plants_tab() -> void:
	seed_shop_fruits.visible = false
	seed_shop_plants.visible = true
