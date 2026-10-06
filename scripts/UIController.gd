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
@onready var shop_coin_label_plants = seed_shop_plants.get_node("Shop Background Panel/PanelContainer/Coin Label")
@onready var shop_coin_label_fruits = seed_shop_fruits.get_node("Shop Background Panel/PanelContainer/Coin Label")
@onready var inventory_selector = $InventoryInstance
@onready var inventory_click_area = $InventoryPanel/ClickArea

func _ready() -> void:
	menu_button.pressed.connect(_toggle_menu)
	inventory_click_area.pressed.connect(inventory_selector.open_inventory)

	# ---- Menu internal buttons ----
	menu.get_node("CloseMenuButton").pressed.connect(_close_menu)
	menu.get_node("MenuPanel/logoutButton").pressed.connect(_on_logout_pressed)

	# leaderboardButton / settingButton / pogButton: no destination screens
	# exist yet (see Phase 2 roadmap — 2.2 leaderboard screen is still
	# pending). Wired to a stub for now so tapping them doesn't silently
	# do nothing with no feedback.
	menu.get_node("MenuPanel/leaderboardButton").pressed.connect(_on_leaderboard_button_pressed)
	menu.get_node("MenuPanel/achie-and-badges_button").pressed.connect(_on_achievements_button_pressed)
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

	# ---- Seed Shop buy buttons ----
	seed_shop_plants.get_node("Shop Background Panel/Seeds Panel/Narra Seeds Panel/Button") \
		.pressed.connect(_on_buy_pressed.bind("narra_seed"))
	seed_shop_plants.get_node("Shop Background Panel/Seeds Panel/Tropical_Almond Panel/buy_button") \
		.pressed.connect(_on_buy_pressed.bind("tropical_almond_seed"))
	seed_shop_fruits.get_node("Shop Background Panel/Seeds Panel/Apple Seeds Panel/Button") \
		.pressed.connect(_on_buy_pressed.bind("apple_seed"))
# ---------------- Menu ----------------

func _toggle_menu() -> void:
	Sfx.play("click")
	menu.visible = not menu.visible

func _close_menu() -> void:
	menu.visible = false

func _on_logout_pressed() -> void:
	var players := get_tree().get_nodes_in_group("player")
	if not players.is_empty():
		await players[0].save_now()
	Api.logout()
	get_tree().change_scene_to_file("res://scenes_intro/LoginPage.tscn")

func _stub(label: String) -> void:
	print(label, " screen isn't built yet.")

const LEADERBOARD_SCENE := "res://scenes/Leaderboard.tscn"
var _leaderboard: Control = null

func _on_leaderboard_button_pressed() -> void:
	if _leaderboard == null or not is_instance_valid(_leaderboard):
		# Look for an instance already placed in the scene.
		_leaderboard = find_child("Leaderboard", true, false) as Control
		if _leaderboard == null:
			_leaderboard = get_tree().current_scene.find_child("Leaderboard", true, false) as Control

	if _leaderboard == null:
		var scene := load(LEADERBOARD_SCENE)
		if scene == null:
			push_error("Could not load %s" % LEADERBOARD_SCENE)
			return
		_leaderboard = scene.instantiate()
		# Must be added to a CanvasLayer. Under the Node2D scene root a
		# Control renders in WORLD space and ends up off-screen.
		add_child(_leaderboard)

	_close_menu()
	_leaderboard.toggle_panel()
	print("Leaderboard visible: ", _leaderboard.visible, " parent: ", _leaderboard.get_parent().name)
	
	
# ---------------- Achievements and Badges ----------------

const ACHIEVEMENTS_SCENE := "res://scenes/Achievement-Badges.tscn"
var _achievements: Control = null

func _on_achievements_button_pressed() -> void:
	if _achievements == null or not is_instance_valid(_achievements):
		# Use an instance already placed in the scene, if there is one.
		_achievements = find_child("Achievement-Badges", true, false) as Control
		if _achievements == null:
			_achievements = get_tree().current_scene.find_child("Achievement-Badges", true, false) as Control

	if _achievements == null:
		var scene := load(ACHIEVEMENTS_SCENE)
		if scene == null:
			push_error("Could not load %s" % ACHIEVEMENTS_SCENE)
			return
		_achievements = scene.instantiate()
		# Same reason as the leaderboard: a Control parented under the
		# Node2D scene root renders in world space and lands off-screen.
		add_child(_achievements)

	_close_menu()
	_achievements.toggle_panel()


# ---------------- Seed Shop ----------------

func open_seed_shop() -> void:
	Sfx.play("click")
	seed_shop_plants.visible = true
	seed_shop_fruits.visible = false
	_update_shop_coin_labels()

func close_seed_shop() -> void:
	seed_shop_plants.visible = false
	seed_shop_fruits.visible = false
	Sfx.play("click")

func _show_fruits_tab() -> void:
	seed_shop_plants.visible = false
	seed_shop_fruits.visible = true
	Sfx.play("click")

func _show_plants_tab() -> void:
	seed_shop_fruits.visible = false
	seed_shop_plants.visible = true
	Sfx.play("click")
	
func _on_buy_pressed(seed_type_key: String) -> void:
	if not Api.is_logged_in():
		Toast.warn("Log in to buy seeds.")
		return

	var players = get_tree().get_nodes_in_group("player")
	if players.is_empty():
		Toast.error("Something went wrong. Try reopening the shop.")
		return
	var player = players[0]

	# Friendly name for the messages, e.g. "Apple Seed".
	var seed_name : String = player.SEED_CATALOG.get(seed_type_key, {}).get("name", seed_type_key)

	# Check affordability locally first so the player gets an instant,
	# specific answer instead of waiting on a round trip to be told no.
	var price_info : Dictionary = player.seed_prices.get(seed_type_key, {})
	var cost := int(price_info.get("cost_coins", 0))
	if cost > 0 and player.coins < cost:
		Toast.warn("Not enough coins — %s costs %s, you have %s." % [
			seed_name, _commas(cost), _commas(player.coins)
		])
		return

	var res = await Api.buy_seed(seed_type_key)
	if not res.get("ok", false):
		Toast.error(String(res.get("error", "Purchase failed. Check your connection.")))
		return

	Sfx.play("buy")

	var granted = int(res.get("granted", 0))
	player.seeds[seed_type_key] = int(player.seeds.get(seed_type_key, 0)) + granted
	player.refresh_coin_balance(int(res.get("new_balance", player.coins)))
	player.seeds_updated.emit()
	player._autosave()
	_update_shop_coin_labels()

	Toast.success("Bought %d %s! You now have %d." % [
		granted,
		seed_name if granted == 1 else seed_name + "s",
		int(player.seeds.get(seed_type_key, 0))
	])

	
func _update_shop_coin_labels() -> void:
	var players = get_tree().get_nodes_in_group("player")
	if players.is_empty():
		return
	var coin_text = str(players[0].coins)
	shop_coin_label_plants.text = coin_text
	shop_coin_label_fruits.text = coin_text


## 1,200 rather than 1200 — easier to read at a glance.
func _commas(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	var count := 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		count += 1
		if count % 3 == 0 and i > 0:
			out = "," + out
	return out
