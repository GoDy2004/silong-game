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

	# Someone signing in to this account on another device invalidates this
	# device's token. Api clears the saved session and emits; the handler at
	# the end of this file explains it and returns to the login screen.
	Api.session_replaced.connect(_on_session_replaced)

	# ---- Menu internal buttons ----
	menu.get_node("CloseMenuButton").pressed.connect(_close_menu)
	menu.get_node("MenuPanel/logoutButton").pressed.connect(_on_logout_pressed)

	# Every menu button now has a destination screen.
	menu.get_node("MenuPanel/pogButton").pressed.connect(_on_pog_button_pressed)
	menu.get_node("MenuPanel/leaderboardButton").pressed.connect(_on_leaderboard_button_pressed)
	menu.get_node("MenuPanel/achie-and-badges_button").pressed.connect(_on_achievements_button_pressed)
	menu.get_node("MenuPanel/settingButton").pressed.connect(_on_settings_button_pressed)

	# The pogButton line that used to sit here connected the stub as WELL as
	# the real handler two lines above, so every tap opened the gallery and
	# printed "POG screen isn't built yet." at the same time. Removed.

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

## Placeholder for any menu button wired up before its screen exists.
## Nothing uses it at the moment -- kept so a new button can be given
## visible feedback in one line instead of appearing broken.
func _stub(label: String) -> void:
	print(label, " screen isn't built yet.")


# ---------------- Settings ----------------

# Loaded by UID rather than by path. The UID is written inside
# Settings.tscn itself, so moving or renaming the file does not break
# this; the path list below is the fallback for a rebuilt UID cache.
const SETTINGS_SCENE_UID := "uid://4waq85xjavoj"
const SETTINGS_SCENE_PATHS: Array[String] = [
	"res://scenes/Settings.tscn",
	"res://Settings/Settings.tscn",
	"res://Menu/Settings.tscn",
	"res://scenes_intro/Settings.tscn",
	"res://Settings.tscn",
]
var _settings: Control = null

func _on_settings_button_pressed() -> void:
	if _settings == null or not is_instance_valid(_settings):
		# Use an instance already placed in the scene, if there is one.
		_settings = find_child("Settings", true, false) as Control
		if _settings == null:
			_settings = get_tree().current_scene.find_child("Settings", true, false) as Control

	if _settings == null:
		var scene: PackedScene = null
		if ResourceLoader.exists(SETTINGS_SCENE_UID):
			scene = load(SETTINGS_SCENE_UID)
		if scene == null:
			for p: String in SETTINGS_SCENE_PATHS:
				if ResourceLoader.exists(p):
					scene = load(p)
					break
		if scene == null:
			push_error("Settings.tscn not found. Add its real path to "
				+ "SETTINGS_SCENE_PATHS in UIController.gd.")
			return
		_settings = scene.instantiate()
		# Must be added to a CanvasLayer. Under the Node2D scene root a
		# Control renders in WORLD space and ends up off-screen.
		add_child(_settings)

	_close_menu()
	if _settings.has_method("toggle_panel"):
		_settings.toggle_panel()
	else:
		push_warning("Settings: Settings.gd is not attached to the root of "
			+ "Settings.tscn, so the volume bars will not respond.")
		_settings.visible = not _settings.visible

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
	


# ---------------- Proof of Gallery ----------------
#
# Proof_of_Gallery.tscn has no script of its own, like Menu.tscn and the
# seed shop scenes, so everything it does is wired here and the scene
# file stays untouched.
#
# The scene is a sign-post, not a gallery: a card explaining that the
# planting evidence lives on the SILONG website, with one button to go
# there. What it does NOT have is any way back out, so a dark backdrop
# and a close button are added below.

const POG_SCENE := "res://scenes/Proof_of_Gallery.tscn"

# ------------------------------------------------------------
# WHERE THE PUBLIC PORTAL LIVES — change this ONE line per environment,
# the same way Api.gd's SERVER_ROOT works.
#
#   Editor, website running on the same PC .. "http://127.0.0.1:5173/"
#   Phone via Wi-Fi / hotspot ............... "http://192.168.137.1:5173/"
#   Deployed ................................ "https://your-site.up.railway.app/"
#
# This is the WEBSITE (Vite, port 5173), not the backend API (port 5000).
# On a phone 127.0.0.1 means the phone itself, so an exported APK opening
# that address will always fail — use the laptop's LAN IP while testing.
#
# The address lands on the portal's home page, which carries the links to
# the transparency figures, the approved reports, the NGO directory and
# the planting gallery. To drop the player straight onto the photographs
# instead, put "/gallery" on the end.
# ------------------------------------------------------------
const PUBLIC_PORTAL_URL := "https://silong-ten.vercel.app/gallery"

var _pog: Control = null


func _on_pog_button_pressed() -> void:
	Sfx.play("click")

	if _pog == null or not is_instance_valid(_pog):
		if not ResourceLoader.exists(POG_SCENE):
			Toast.error("The gallery screen is missing from the project.")
			push_error("Could not find %s" % POG_SCENE)
			return
		var scene := load(POG_SCENE)
		if scene == null:
			push_error("Could not load %s" % POG_SCENE)
			return
		_pog = scene.instantiate()
		# Same rule as the leaderboard: a Control added under the Node2D
		# scene root draws in WORLD space and lands off-screen.
		add_child(_pog)
		_prepare_pog(_pog)

	_close_menu()
	_pog.visible = true
	_pog.move_to_front()


## Adds the two things the scene is missing — a way to dismiss it, and a
## working destination for its button.
func _prepare_pog(panel: Control) -> void:
	var card := panel.get_node_or_null("background") as Control

	# A dark backdrop behind the card. Tapping it closes the screen,
	# which is the only way out on a phone with no Escape key.
	var backdrop := ColorRect.new()
	backdrop.name = "Backdrop"
	backdrop.color = Color(0, 0, 0, 0.55)
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	backdrop.gui_input.connect(_on_pog_backdrop_input)
	panel.add_child(backdrop)
	panel.move_child(backdrop, 0)        # behind the card, not over it

	if card != null:
		# A TextureRect lets clicks through by default, which would let a
		# tap on the card reach the backdrop and close it by accident.
		card.mouse_filter = Control.MOUSE_FILTER_STOP
		card.add_child(_make_pog_close_button())

	var go := panel.get_node_or_null("background/Button") as Button
	if go != null:
		go.pressed.connect(_on_pog_website_pressed)
	else:
		push_warning("SILONG: 'CONTINUE TO WEBSITE' button not found in %s" % POG_SCENE)


const POG_CLOSE_WIDTH := 34.0
const POG_CLOSE_HEIGHT := 54.0
const POG_CLOSE_MARGIN := 14.0

const POG_BROWN := Color(0.592, 0.404, 0.251)          # #976740, sampled
const POG_BROWN_HOVER := Color(0.671, 0.478, 0.318)    # a shade up
const POG_BROWN_PRESSED := Color(0.486, 0.325, 0.196)  # a shade down
const POG_GLYPH := Color(1, 1, 1)


func _make_pog_close_button() -> Button:
	var btn := Button.new()
	btn.name = "ClosePogButton"
	btn.text = "X"
	btn.focus_mode = Control.FOCUS_NONE
	btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	btn.offset_left = -(POG_CLOSE_MARGIN + POG_CLOSE_WIDTH)
	btn.offset_top = POG_CLOSE_MARGIN
	btn.offset_right = -POG_CLOSE_MARGIN
	btn.offset_bottom = POG_CLOSE_MARGIN + POG_CLOSE_HEIGHT

	# The X in the mock-up is heavier than a default-weight font draws, and
	# it fills 46% of the button's width (12 px across a 26 px button). A
	# semi-bold system font at 28 pt reproduces both on a 34 px button.
	# "Arial Rounded MT" is the family the rest of the SILONG panels use,
	# with the others as fallbacks for Android, which does not ship it.
	var font := SystemFont.new()
	font.font_names = PackedStringArray([
		"Arial Rounded MT", "Arial Rounded MT Bold", "Arial", "Roboto",
		"Helvetica", "DejaVu Sans"])
	font.font_weight = 700
	font.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	btn.add_theme_font_override("font", font)
	btn.add_theme_font_size_override("font_size", 28)
	for state: String in ["font_color", "font_hover_color",
			"font_pressed_color", "font_focus_color"]:
		btn.add_theme_color_override(state, POG_GLYPH)

	btn.add_theme_stylebox_override("normal", _pog_close_box(POG_BROWN))
	btn.add_theme_stylebox_override("hover", _pog_close_box(POG_BROWN_HOVER))
	btn.add_theme_stylebox_override("pressed", _pog_close_box(POG_BROWN_PRESSED))
	btn.add_theme_stylebox_override("focus", _pog_close_box(POG_BROWN))

	btn.pressed.connect(_close_pog)
	return btn


## A flat rounded rectangle. The radius is taken from the WIDTH, the
## shorter side, so the corners keep their shape if the size is changed.
func _pog_close_box(fill: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.set_corner_radius_all(int(round(POG_CLOSE_WIDTH * 0.31)))
	# Keeps the X off the edges at any font size.
	sb.content_margin_left = 2
	sb.content_margin_right = 2
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	return sb


## The white circular buttons the rest of the HUD uses.
func _round_white(colour: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = colour
	sb.corner_radius_top_left = 22
	sb.corner_radius_top_right = 22
	sb.corner_radius_bottom_right = 22
	sb.corner_radius_bottom_left = 22
	return sb


func _on_pog_backdrop_input(event: InputEvent) -> void:
	if (event is InputEventMouseButton or event is InputEventScreenTouch) and event.pressed:
		_close_pog()


func _close_pog() -> void:
	Sfx.play("click")
	if _pog != null and is_instance_valid(_pog):
		_pog.visible = false


## Hands the address to the phone's browser. Godot cannot show the site
## itself, and the evidence belongs on the public portal where anyone can
## check it without having the game installed.
func _on_pog_website_pressed() -> void:
	Sfx.play("click")
	var err := OS.shell_open(PUBLIC_PORTAL_URL)
	if err != OK:
		Toast.error("Could not open the website.")
		push_error("shell_open(%s) failed with code %d" % [PUBLIC_PORTAL_URL, err])
	else:
		Toast.success("Opening the SILONG website in your browser.")


# ---------------- Signed out from another device ----------------
#
# The backend allows one active session per account, because the game saves
# the farm to the server every few seconds. With the same account open on
# two devices each would overwrite the other and whichever wrote last would
# win, destroying trees, leaves and coins with no error shown to anybody.

func _on_session_replaced(message: String) -> void:
	# Stop the timers first. The token is already dead, so every autosave
	# and coin sync from here would fail and spam the log. The player's real
	# progress is safe on the server under the device that signed in.
	var players := get_tree().get_nodes_in_group("player")
	if not players.is_empty():
		var p = players[0]
		if "autosave_timer" in p and p.autosave_timer != null:
			p.autosave_timer.stop()
		if "coin_sync_timer" in p and p.coin_sync_timer != null:
			p.coin_sync_timer.stop()

	Toast.error(message)
	await get_tree().create_timer(2.5).timeout
	get_tree().change_scene_to_file("res://scenes_intro/LoginPage.tscn")
