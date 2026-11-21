extends CharacterBody2D

signal seeds_updated

const SPEED = 60.0

# ----- Sprint -----
# Collecting leaves means walking the same 18 plots over and over, which
# is where the tedium comes from. Sprint takes the edge off without
# removing the walking entirely.
#
# Why 20s on / 60s off rather than something longer: at 25% uptime the
# button is available often enough to feel like a tool. A one-minute
# sprint on a five-minute cooldown is 20% uptime but, far more
# importantly, is greyed out almost every time a player reaches for it,
# which reads as a tease. Short and frequent beats long and rare.
#
# The farm is 15 tiles across, so at 60 px/s a lap takes a few seconds --
# a full minute of sprint was never needed to cross it. WATER_DECAY_SECONDS
# is 300, so a 60s cooldown gives about five sprints per watering cycle.
const SPRINT_MULTIPLIER := 1.75
const SPRINT_DURATION := 20.0
const SPRINT_COOLDOWN := 60.0

## Emitted when a sprint starts and when it ends. The HUD button polls the
## functions below for its countdown, so nothing depends on this firing.
signal sprint_changed(active: bool, seconds_left: float, cooldown_left: float)

var _sprint_until := 0.0
var _sprint_ready_at := 0.0
var _sprint_was_active := false

const TreeScene = preload("res://scenes/tree.tscn")

# Which scene each seed grows into. Anything not listed falls back to
# the default tree.tscn, so new seeds keep working before they get art.
const TREE_SCENES := {
	"starter_seed":         preload("res://scenes/tree.tscn"),
	"narra_seed":           preload("res://scenes/tree.tscn"),
	"tropical_almond_seed": preload("res://scenes/tropicalAlmondTree.tscn"),
	"apple_seed":           preload("res://scenes/apple_tree.tscn"),
}

func _tree_scene_for(seed_key: String) -> PackedScene:
	return TREE_SCENES.get(seed_key, TreeScene)

@onready var anim = $AnimatedSprite2D
@onready var tilemap : TileMapLayer = $"../TileMap/Grass"

# UI labels (add these nodes to your CanvasLayer in game.tscn)
@onready var coin_label  : Label = $"../CanvasLayer/CoinPanel/CoinLabel"
@onready var seed_label  : Label = $"../CanvasLayer/InventoryPanel/SeedLabel"
@onready var sell_panel = $"../CanvasLayer/SellPanel"
@onready var sell_text = $"../CanvasLayer/SellPanel/SellText"
@onready var yes_button = $"../CanvasLayer/SellPanel/YesButton"
@onready var no_button = $"../CanvasLayer/SellPanel/NoButton"
@onready var leaf_entries_container = $"../CanvasLayer/LeafPanel/LeafEntries"

var joystick : TouchScreenJoystick
var is_hoeing    : bool = false
var is_planting  : bool = false
var is_watering  : bool = false
var _lock_since : float = 0.0   # watchdog for the tool animations
var last_direction : String = "down"

var leaf_count : int = 0
var coins      : int = 0

# ----- Seed inventory -----
# Add new seed types here once the Seed Shop exists — InventoryUI.gd reads
# straight from this catalog, so nothing else needs to change.
const SEED_CATALOG := {
	"starter_seed": {
		"name": "Starter Seed",
		"icon": preload("res://assets/icons/starter leaf.png"),
		"harvest_noun": "leaf",
		"harvest_noun_plural": "leaves"
	},
	"narra_seed": {
		"name": "Narra Seed",
		"icon": preload("res://SeedShop/Seed Shop assets/narra seed.png"),
		"harvest_noun": "leaf",
		"harvest_noun_plural": "leaves"
	},
	"tropical_almond_seed": {
		"name": "Tropical Almond Seed",
		"icon": preload("res://SeedShop/Seed Shop assets/tropical_almond_seed.png"),
		"harvest_noun": "leaf",
		"harvest_noun_plural": "leaves"
	},
	"apple_seed": {
		"name": "Apple Seed",
		"icon": preload("res://SeedShop/Seed Shop assets/apple seed.png"),
		"harvest_icon": preload("res://assets/Tree/appleFruit.png"),
		"harvest_noun": "apple",
		"harvest_noun_plural": "apples"
	}
}

# Icons shown in the LeafPanel for harvested items. Anything not listed
# here falls back to that seed's normal icon.
const HARVEST_ICONS := {
	"apple_seed": preload("res://assets/Tree/appleFruit.png"),
	"tropical_almond_seed": preload("res://assets/Tree/tropicalAlmondLeaf.png"),
	"narra_seed": preload("res://assets/Tree/Narra Leaf.png"),
}

var seed_prices : Dictionary = {}

# New players start with Narra seeds. "starter_seed" was the old name
# for the same tree, but it has no slot in the inventory UI, so nothing
# could ever select it.
var seeds : Dictionary = {"narra_seed": 5}
var selected_seed : String = "narra_seed"

var leaves_collected_by_type : Dictionary = {}

# Fallback only — real value always comes from seed_prices once loaded,
# and the actual coins are credited server-side from seed_types.
#
# Set to the LOWEST leaf value in the game (1, narra) on purpose. This
# number is only ever used when the price list failed to load, and in
# that case the sack preview should under-promise rather than over: a
# player who is shown 5 coins a leaf and credited 1 will think they were
# robbed. Was 5, which is now 5x the real narra value.
const LEAF_VALUE : int = 1

# ----- Farm plots -----
# The ONLY tiles where a player may till and plant. A fixed farm keeps the
# map tidy, makes the tutorial teachable, and stops players covering the
# whole world in trees.
const PLANTABLE_TILES : Array[Vector2i] = [
	Vector2i(6, -7), Vector2i(6, -5), Vector2i(6, -3),
	Vector2i(9, -7), Vector2i(9, -5), Vector2i(9, -3),
	Vector2i(12, -7), Vector2i(12, -5), Vector2i(12, -3),
	Vector2i(15, -7), Vector2i(15, -5), Vector2i(15, -3),
	Vector2i(18, -7), Vector2i(18, -5), Vector2i(18, -3),
	Vector2i(21, -7), Vector2i(21, -5), Vector2i(21, -3),
]

func is_plantable_tile(tile: Vector2i) -> bool:
	return PLANTABLE_TILES.has(tile)

## Read by TutorialManager to draw the glowing plot markers, so the
## coordinates live in exactly one place.
func get_plantable_tiles() -> Array[Vector2i]:
	return PLANTABLE_TILES

var planted_trees : Dictionary = {}

# Whether the player is near the NPC
var near_npc : bool = false

# ----- Auto-save / cloud progress -----
var total_leaves_collected : int = 0
var autosave_timer : Timer
const AUTOSAVE_INTERVAL : float = 5.0  # seconds between auto-saves
var is_loading_progress : bool = false

# Keeps the HUD coin count in step with the server. Needed because an
# admin can approve a GCash purchase at any time, with no action from
# the player to trigger a refresh.
var coin_sync_timer : Timer
const COIN_SYNC_INTERVAL : float = 5.0

## Only true once a load has actually SUCCEEDED this session. Until then
## we must never autosave, or we'd overwrite good data with an empty world.
var progress_loaded : bool = false

func _ready() -> void:
	add_to_group("player")   # NEW — lets Shop.gd find this node to push balance updates
	joystick = get_node("/root/Game/CanvasLayer/TouchScreenJoystick")

	yes_button.pressed.connect(_on_yes_sell)
	no_button.pressed.connect(_on_no_sell)

	sell_panel.visible = false

	_update_ui()

	# Auto-save on a timer so progress is periodically synced to the database
	autosave_timer = Timer.new()
	autosave_timer.wait_time = AUTOSAVE_INTERVAL
	autosave_timer.autostart = true
	autosave_timer.one_shot = false
	add_child(autosave_timer)
	autosave_timer.timeout.connect(_autosave)
	coin_sync_timer = Timer.new()
	coin_sync_timer.wait_time = COIN_SYNC_INTERVAL
	coin_sync_timer.autostart = true
	coin_sync_timer.one_shot = false
	add_child(coin_sync_timer)
	coin_sync_timer.timeout.connect(_sync_coins)

	if Api.is_logged_in():
		await _load_saved_progress()

	await _load_seed_types()

func _load_seed_types() -> void:
	if not Api.is_logged_in():
		return
	var res = await Api.get_seed_types()
	if res.get("ok", false):
		for entry in res.get("seed_types", []):
			seed_prices[entry.get("seed_type_key")] = entry
	else:
		# Prices fall back to LEAF_VALUE, so the player would silently be
		# paid the wrong amount. Worth telling them.
		Toast.warn("Could not load seed prices. Leaf values may be wrong until you reconnect.")
		print("Could not load seed prices: ", res.get("error", "unknown error"))

func _notification(what: int) -> void:
	# Save one last time when the game window is closing
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_autosave()

func _physics_process(_delta: float) -> void:
	if is_hoeing or is_planting or is_watering:
		# Watchdog: a tool should never hold the player for more than a
		# couple of seconds. If it does, something went wrong with the
		# animation — let go rather than leaving the player frozen.
		if _lock_since == 0.0:
			_lock_since = Time.get_ticks_msec() / 1000.0
		elif Time.get_ticks_msec() / 1000.0 - _lock_since > 3.0:
			_clear_tool_locks()
			_lock_since = 0.0
			Toast.warn("That action timed out — you can move again.")
		velocity = Vector2.ZERO
		move_and_slide()
		return
	_lock_since = 0.0

	var dir : Vector2 = Vector2.ZERO
	var is_moving : bool = false

	var key_x := Input.get_axis("ui_left", "ui_right")
	var key_y := Input.get_axis("ui_up", "ui_down")

	if key_x != 0 or key_y != 0:
		dir = Vector2(key_x, key_y).normalized()
		is_moving = true
	elif joystick != null and joystick.is_pressing and not joystick.is_in_deadzone():
		dir = joystick.get_direction()
		is_moving = true

	var move_speed := SPEED * (SPRINT_MULTIPLIER if is_sprinting() else 1.0)
	velocity.x = dir.x * move_speed if is_moving else 0.0
	velocity.y = dir.y * move_speed if is_moving else 0.0
	move_and_slide()

	if is_moving:
		Tutorial.notify_action("move")

	if not is_moving:
		anim.play("idle")
	elif dir.x < -0.1:
		anim.play("walk_left")
		last_direction = "left"
	elif dir.x > 0.1:
		anim.play("walk_right")
		last_direction = "right"
	elif dir.y < -0.1:
		anim.play("walk_up")
		last_direction = "up"
	elif dir.y > 0.1:
		anim.play("walk_down")
		last_direction = "down"

	if Input.is_action_just_pressed("hoe"):
		use_hoe()
	if Input.is_action_just_pressed("plant"):
		use_plant()
	if Input.is_action_just_pressed("water"):
		use_water()
	#if Input.is_action_just_pressed("sell"):
		#try_sell()

## Waits for the current tool animation to finish, but never waits longer
## than max_seconds. Without this the player can get stuck standing still
## forever: if the animation loops, or another animation replaces it
## mid-swing, "animation_finished" never fires and the await never returns.
func _wait_for_tool_anim(max_seconds: float = 1.5) -> void:
	var done := [false]
	var finish := func(): done[0] = true
	anim.animation_finished.connect(finish, CONNECT_ONE_SHOT)
	var timer := get_tree().create_timer(max_seconds)
	timer.timeout.connect(finish, CONNECT_ONE_SHOT)
	while not done[0]:
		await get_tree().process_frame
	if anim.animation_finished.is_connected(finish):
		anim.animation_finished.disconnect(finish)


## Safety net: if a tool flag is somehow left on, clear it so the player
## can always move again.
func _clear_tool_locks() -> void:
	is_hoeing = false
	is_planting = false
	is_watering = false


# =====================================================
# HOE
# =====================================================

func _on_hoe_button_pressed() -> void:
	use_hoe()

func use_hoe() -> void:
	if is_hoeing:
		return

	# Check BEFORE playing the animation, so the player isn't locked in
	# place for a second only to be told it didn't work.
	var tile := tilemap.local_to_map(tilemap.to_local(global_position))
	if not is_plantable_tile(tile):
		Toast.warn("You can only prepare soil on the glowing farm plots.")
		return

	if tilemap.get_cell_source_id(tile) == 2:
		Toast.show_message("This plot is already soil — plant a seed here.")
		return

	is_hoeing = true
	velocity = Vector2.ZERO
	Sfx.play("hoe")

	match last_direction:
		"left":  anim.play("hoe_animleft")
		"right": anim.play("hoe_animright")
		"up":    anim.play("hoe_animup")
		"down":  anim.play("hoe_animdown")

	await _wait_for_tool_anim()
	hoe_tile()
	is_hoeing = false

func hoe_tile() -> void:
	var player_tile := tilemap.local_to_map(tilemap.to_local(global_position))

	if not is_plantable_tile(player_tile):
		Toast.warn("You can only prepare soil on the glowing farm plots.")
		return

	var current_source := tilemap.get_cell_source_id(player_tile)

	if current_source == 0:
		tilemap.set_cell(player_tile, 2, Vector2i(3, 3))
		Toast.success("Soil ready! Now plant a seed here.")
		Tutorial.notify_action("hoe")

# =====================================================
# PLANT
# =====================================================

func _on_plant_button_pressed() -> void:
	use_plant()

func use_plant() -> void:
	if is_planting:
		return

	var player_tile := tilemap.local_to_map(tilemap.to_local(global_position))

	if not is_plantable_tile(player_tile):
		Toast.warn("You can only plant on the glowing farm plots.")
		return

	var current_source := tilemap.get_cell_source_id(player_tile)

	if current_source != 2:
		Toast.warn("Use the hoe here first to turn the grass into soil.")
		return

	if planted_trees.has(player_tile):
		Toast.warn("There's already a tree growing on this plot.")
		return

	if int(seeds.get(selected_seed, 0)) <= 0:
		var seed_name : String = SEED_CATALOG.get(selected_seed, {}).get("name", selected_seed)
		Toast.warn("No %s left. Buy more from the seed merchant." % seed_name)
		return

	is_planting = true
	velocity = Vector2.ZERO
	Sfx.play("plant")

	match last_direction:
		"left":  anim.play("plant_animleft")
		"right": anim.play("plant_animright")
		"up":    anim.play("plant_animup")
		"down":  anim.play("plant_animdown")

	await _wait_for_tool_anim()

	var tree = _tree_scene_for(selected_seed).instantiate()
	get_parent().add_child(tree)

	var tile_center = tilemap.to_global(tilemap.map_to_local(player_tile))
	tree.global_position = tile_center

	var price_info : Dictionary = seed_prices.get(selected_seed, {})
	tree.seed_type = selected_seed
	tree.leaf_value = int(price_info.get("leaf_value", LEAF_VALUE))

	planted_trees[player_tile] = {
		"node": tree,
		"stage": 0,
		"seed_type": selected_seed
	}

	seeds[selected_seed] = int(seeds.get(selected_seed, 0)) - 1
	_update_ui()
	seeds_updated.emit()

	var planted_name : String = SEED_CATALOG.get(selected_seed, {}).get("name", selected_seed)
	Toast.success("%s planted! Water it to help it grow." % planted_name)
	is_planting = false
	Tutorial.notify_action("plant")

	if Api.is_logged_in():
		Api.record_action()  # fire and forget — feeds the ad anti-cheat gate

	_autosave()

# =====================================================
# WATER
# =====================================================

func _on_water_button_pressed() -> void:
	use_water()

func use_water() -> void:
	if is_watering:
		return

	var player_tile := tilemap.local_to_map(tilemap.to_local(global_position))

	if not planted_trees.has(player_tile):
		Toast.warn("Nothing planted here. Stand on one of your trees to water it.")
		return

	var tree_data : Dictionary = planted_trees[player_tile]
	var tree_node = tree_data["node"]

	is_watering = true
	velocity = Vector2.ZERO
	Sfx.play("water")

	match last_direction:
		"left":  anim.play("watering_leftanim")
		"right": anim.play("watering_rightanim")
		"up":    anim.play("watering_upanim")
		"down":  anim.play("watering_downanim")

	await _wait_for_tool_anim()

	tree_node.water_tree()
	is_watering = false
	Tutorial.notify_action("water")

	if Api.is_logged_in():
		Api.water_tree_event()  # fire and forget

# =====================================================
# TREE REMOVAL (shovel)
# =====================================================

## Removes the tree on a tile and frees the plot for replanting. Called by
## the Shovel tool. Returns true if something was actually removed.
##
## The tile is LEFT AS SOIL rather than reverted to grass, so the player
## can plant a higher-tier seed straight away without hoeing again.
func remove_tree_at(tile: Vector2i) -> bool:
	if not planted_trees.has(tile):
		return false

	var data : Dictionary = planted_trees[tile]
	var node = data.get("node")
	if node != null and is_instance_valid(node):
		node.queue_free()

	planted_trees.erase(tile)
	_update_ui()
	_autosave()
	return true

# =====================================================
# SPRINT
# =====================================================

## Seconds since the game started, matching the clock _lock_since uses.
func _sprint_now() -> float:
	return Time.get_ticks_msec() / 1000.0


func is_sprinting() -> bool:
	return _sprint_now() < _sprint_until


## True when the button should be usable: not already sprinting, and the
## cooldown has run out.
func can_sprint() -> bool:
	return not is_sprinting() and _sprint_now() >= _sprint_ready_at


func sprint_seconds_left() -> float:
	return max(0.0, _sprint_until - _sprint_now())


func sprint_cooldown_remaining() -> float:
	if is_sprinting():
		return 0.0
	return max(0.0, _sprint_ready_at - _sprint_now())


## Exposed so a progress bar can work out how full to draw itself.
func sprint_cooldown_total() -> float:
	return SPRINT_COOLDOWN


## Returns false if the sprint was not available, so the caller can show a
## message rather than guessing.
func start_sprint() -> bool:
	if not can_sprint():
		return false
	var now := _sprint_now()
	_sprint_until = now + SPRINT_DURATION
	# The cooldown starts when the sprint ENDS, not when it begins --
	# otherwise 20s of the 60s wait elapses while still running and the
	# real gap between sprints is only 40s.
	_sprint_ready_at = _sprint_until + SPRINT_COOLDOWN
	_sprint_was_active = true
	sprint_changed.emit(true, SPRINT_DURATION, 0.0)
	Tutorial.notify_action("sprint")
	return true


## Watches for the sprint running out. This lives in _process rather than
## _physics_process because the tool animations return early from
## _physics_process, which would delay the signal while hoeing.
func _process(_delta: float) -> void:
	if _sprint_was_active and not is_sprinting():
		_sprint_was_active = false
		sprint_changed.emit(false, 0.0, sprint_cooldown_remaining())


# =====================================================
# REWARDED ADS
# =====================================================

## Called by an ad-trigger button (see AdButtonTrigger.gd). Finds the tree
## the player is currently standing on and, if a rewarded ad is watched
## successfully, instantly skips whatever that tree is waiting on.
func watch_ad_for_current_tree() -> void:
	if not Api.is_logged_in():
		Toast.warn("Log in to watch ads.")
		return

	var player_tile := tilemap.local_to_map(tilemap.to_local(global_position))
	if not planted_trees.has(player_tile):
		Toast.warn("Stand on one of your trees to use an ad boost.")
		return

	var tree_node = planted_trees[player_tile]["node"]

	# CHECKED BEFORE THE AD, NOT AFTER.
	#
	# This used to play the ad first and call apply_ad_boost() afterwards.
	# On a tree with nothing to skip the boost silently did nothing, but
	# the ad had already been watched: the server logged it, counted it
	# against the hourly and daily limits and recorded ad revenue, and the
	# player was shown "Ad boost applied!". They sat through a full ad for
	# nothing and were told it worked.
	if not tree_node.has_method("is_waiting_for_time"):
		Toast.warn("This tree can't be boosted.")
		return
	if not tree_node.is_waiting_for_time():
		if tree_node.has_method("needs_water") and tree_node.needs_water():
			Toast.warn("Water this tree first — then an ad can skip the wait.")
		else:
			Toast.warn("Nothing to skip here. This tree isn't waiting on anything.")
		return

	var res = await Ads.request_ad()
	if not res.get("ok", false):
		# The server's limit messages are already player-friendly
		# ("Hourly ad limit reached", "Play a bit first…").
		Toast.warn(String(res.get("error", "Ads aren't available right now.")))
		return

	# A rewarded ad takes 15-30 seconds, and a short countdown can finish
	# while it plays. apply_ad_boost() reports whether it actually skipped
	# anything rather than being assumed to have worked.
	if tree_node.apply_ad_boost():
		Toast.success("Wait skipped!")
	else:
		Toast.warn("That tree finished waiting while the ad was playing.")

# =====================================================
# LEAF COLLECTION
# =====================================================

func collect_leaf(_value: int = 5, leaf_seed_type: String = "narra_seed") -> void:
	# Apples get their own juicier sound.
	Sfx.play("fruit" if leaf_seed_type == "apple_seed" else "collect")
	leaf_count += 1
	total_leaves_collected += 1
	leaves_collected_by_type[leaf_seed_type] = int(leaves_collected_by_type.get(leaf_seed_type, 0)) + 1
	# No toast here on purpose — leaves drop every few seconds and it would
	# spam the screen. The LeafPanel already shows the running count.
	_update_ui()
	Tutorial.notify_action("collect_leaf")

# =====================================================
# SELL SYSTEM
# =====================================================

func _compute_sell_total() -> int:
	var total := 0
	for t in leaves_collected_by_type.keys():
		var count = int(leaves_collected_by_type[t])
		var price_info : Dictionary = seed_prices.get(t, {})
		var value = int(price_info.get("leaf_value", LEAF_VALUE))
		total += count * value
	return total


## Describes what the player is carrying, in words: "12 leaves",
## "5 apples", "8 leaves and 4 apples".
##
## Counts are grouped by NOUN, not by seed, so narra and tropical almond
## leaves read as one "9 leaves" rather than being listed twice. Singular
## is handled too, so a single apple never shows as "1 apples".
func _describe_harvest() -> String:
	var by_noun := {}
	var order : Array[String] = []

	for seed_key in leaves_collected_by_type.keys():
		var count := int(leaves_collected_by_type[seed_key])
		if count <= 0:
			continue
		var info : Dictionary = SEED_CATALOG.get(seed_key, {})
		var singular := String(info.get("harvest_noun", "leaf"))
		var plural := String(info.get("harvest_noun_plural", "leaves"))
		if not by_noun.has(singular):
			by_noun[singular] = {"count": 0, "plural": plural}
			order.append(singular)
		by_noun[singular]["count"] = int(by_noun[singular]["count"]) + count

	if order.is_empty():
		return "nothing"

	var parts : Array[String] = []
	for singular in order:
		var count := int(by_noun[singular]["count"])
		var word := singular if count == 1 else String(by_noun[singular]["plural"])
		parts.append("%d %s" % [count, word])

	if parts.size() == 1:
		return parts[0]

	# "8 leaves and 4 apples"; with three or more, "a, b and c".
	var last : String = parts[parts.size() - 1]
	parts.remove_at(parts.size() - 1)
	return "%s and %s" % [", ".join(parts), last]

# Called by the NPC's Area2D when player enters/exits
func set_near_npc(value: bool) -> void:
	near_npc = value

	if value:
		show_sell_prompt()
	else:
		sell_panel.visible = false

func show_sell_prompt() -> void:
	if leaf_count <= 0:
		Toast.show_message("You have nothing to sell. Collect leaves or fruit from your trees first.")
		return

	var total = _compute_sell_total()

	# Bahnschrift Bold
	var font = load("res://assets/fonts/Bahnschrift-Bold.ttf")
	if font != null:
		sell_text.add_theme_font_override("font", font)
	sell_text.add_theme_font_size_override("font_size", 18)

	# Text color
	sell_text.add_theme_color_override("font_color", Color("#5A3825"))

	# Text outline
	sell_text.add_theme_constant_override("outline_size", 2)
	sell_text.add_theme_color_override("font_outline_color", Color("#5A3825"))

	# Set the message
	sell_text.text = "Sell %s for %d coins?" % [_describe_harvest(), total]

	# Show the panel
	sell_panel.visible = true

func _on_yes_sell() -> void:
	var sold = leaf_count
	var sold_by_type = leaves_collected_by_type.duplicate()
	# Taken BEFORE the sale clears the sack — afterwards there is nothing
	# left to describe and the toast would read "Sold nothing for 30 coins".
	var sold_text := _describe_harvest()
	sell_panel.visible = false

	if sold <= 0:
		Toast.show_message("You have nothing to sell.")
		return

	if Api.is_logged_in():
		var res = await Api.sell_leaves(sold_by_type)
		if res.get("ok", false):
			leaf_count = 0
			leaves_collected_by_type = {}
			coins = res.get("coin_balance", coins)
			Sfx.play("coins")
			Toast.success("Sold %s for %d coins!" % [sold_text, int(res.get("coins_earned", 0))])
			Tutorial.notify_action("sell")
		else:
			# Leaves are NOT cleared on failure, so the player can retry.
			Toast.error(String(res.get("error", "Sale failed. Check your connection and try again.")))
	else:
		# Not logged in: fall back to local-only coins (won't be saved)
		var earned := _compute_sell_total()
		coins += earned
		leaf_count = 0
		leaves_collected_by_type = {}
		Sfx.play("coins")
		Toast.warn("Sold %s for %d coins locally — log in to save your progress." % [sold_text, earned])
		Tutorial.notify_action("sell")

	_update_ui()

func _on_no_sell() -> void:
	sell_panel.visible = false

## Called by Shop (via the "player" group) whenever the wallet balance is
## re-fetched from the backend, e.g. after opening the shop or an admin
## approves a GCash purchase. Keeps the HUD coin count accurate without
## requiring a full progress reload.
func refresh_coin_balance(new_balance: int) -> void:
	coins = new_balance
	_update_ui()

## Called by InventoryUI.gd when the player taps a seed slot in the popup.
func select_seed(seed_type: String) -> void:
	if not SEED_CATALOG.has(seed_type):
		return
	selected_seed = seed_type
	_update_ui()
	seeds_updated.emit()
	Tutorial.notify_action("select_seed")
	_autosave()

# =====================================================
# UI
# =====================================================

func _update_ui() -> void:

	if coin_label:
		coin_label.text = "Coins: %d" % coins

	if seed_label:
		var info : Dictionary = SEED_CATALOG.get(selected_seed, {})
		var seed_name : String = info.get("name", selected_seed)
		seed_label.text = "%s: %d" % [seed_name, int(seeds.get(selected_seed, 0))]

	if sell_panel.visible and near_npc and leaf_count > 0:
		var total = _compute_sell_total()
		sell_text.text = "Sell %s for %d coins?" % [_describe_harvest(), total]

	# Keep the My Impact bar in step with the coin counter. This is a local
	# calculation — no network call — so it's cheap to run on every UI update.
	ImpactManager.update_from_coins(coins)

	_update_leaf_panel()

func _update_leaf_panel() -> void:
	if not leaf_entries_container:
		return
	for c in leaf_entries_container.get_children():
		c.queue_free()

	for seed_key in leaves_collected_by_type.keys():
		var count = int(leaves_collected_by_type[seed_key])
		if count <= 0:
			continue
		var info : Dictionary = SEED_CATALOG.get(seed_key, {})

		var row := HBoxContainer.new()
		var icon := TextureRect.new()
		icon.texture = HARVEST_ICONS.get(seed_key, info.get("icon"))
		icon.custom_minimum_size = Vector2(24, 24)
		icon.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
		row.add_child(icon)

		var count_label := Label.new()
		count_label.text = str(count)
		row.add_child(count_label)

		leaf_entries_container.add_child(row)

# =====================================================
# CLOUD SAVE / LOAD
# =====================================================

## Turns the planted_trees Dictionary (Vector2i -> {node, stage}) into
## JSON-safe data (String -> {stage, fully_grown, watered}) for the API.
func _serialize_planted_trees() -> Dictionary:
	var out := {}
	for tile in planted_trees.keys():
		var data : Dictionary = planted_trees[tile]
		var node = data.get("node")
		if node == null or not is_instance_valid(node):
			continue

		var key := "%d,%d" % [tile.x, tile.y]
		var entry := {
			"stage": node.current_stage,
			"fully_grown": node.is_fully_grown,
			"watered": node.is_watered,
			"watered_at": node.watered_at,
			"seed_type": node.seed_type,
			"leaf_value": node.leaf_value
		}
		if "fruits_remaining" in node:
			entry["fruits_remaining"] = node.fruits_remaining
		out[key] = entry

	return out


## Recreates tree nodes on the map from previously saved data.
func _restore_planted_trees(saved: Dictionary) -> void:
	for key in saved.keys():
		var parts = key.split(",")
		if parts.size() != 2:
			continue
		var tile := Vector2i(int(parts[0]), int(parts[1]))
		var info : Dictionary = saved[key]

		var seed_key := String(info.get("seed_type", "narra_seed"))
		var scene : PackedScene = _tree_scene_for(seed_key)
		if scene == null:
			push_warning("SILONG: no scene for seed '%s' — skipping tree at %s." % [seed_key, str(tile)])
			continue

		var tree = scene.instantiate()
		if not tree.has_method("set_stage"):
			# Almost always means the scene has no tree script attached.
			push_error("SILONG: %s has no set_stage() — attach the tree script to its root node." % scene.resource_path)
			tree.queue_free()
			continue

		get_parent().add_child(tree)
		tree.global_position = tilemap.to_global(tilemap.map_to_local(tile))

		if "fruits_remaining" in tree:
			tree.set_stage(
				int(info.get("stage", 0)),
				bool(info.get("fully_grown", false)),
				bool(info.get("watered", false)),
				float(info.get("watered_at", 0.0)),
				seed_key,
				int(info.get("leaf_value", 1)),
				int(info.get("fruits_remaining", -1))
			)
		else:
			tree.set_stage(
				int(info.get("stage", 0)),
				bool(info.get("fully_grown", false)),
				bool(info.get("watered", false)),
				float(info.get("watered_at", 0.0)),
				seed_key,
				int(info.get("leaf_value", 1))
			)

		planted_trees[tile] = {"node": tree, "stage": int(info.get("stage", 0))}

## Loads saved progress from the backend and applies it to the player/world.
func _load_saved_progress() -> void:
	is_loading_progress = true
	var res = await Api.load_progress()
	if res.get("ok", false):
		leaf_count = res.get("leaf_count", 0)
		coins = res.get("coin_balance", 0)
		total_leaves_collected = res.get("total_leaves_collected", 0)

		# Per-type breakdown — without this the NPC quotes 0 coins.
		var loaded_leaves = res.get("leaves_by_type", {})
		if typeof(loaded_leaves) == TYPE_DICTIONARY:
			leaves_collected_by_type = loaded_leaves
		else:
			leaves_collected_by_type = {}

		# Saves made before this fix have a leaf_count but no breakdown.
		# Credit those as narra leaves so nothing is silently lost.
		if leaves_collected_by_type.is_empty() and leaf_count > 0:
			leaves_collected_by_type = {"narra_seed": leaf_count}

		# Keep the header count consistent with the breakdown.
		var counted := 0
		for k in leaves_collected_by_type.keys():
			counted += int(leaves_collected_by_type[k])
		leaf_count = counted

		var loaded_seeds = res.get("seeds", {})
		if typeof(loaded_seeds) == TYPE_DICTIONARY and not loaded_seeds.is_empty():
			seeds = loaded_seeds

		# Fold the legacy "starter_seed" into narra_seed — same tree, and
		# the inventory has no starter slot, so those seeds were unusable.
		if seeds.has("starter_seed"):
			seeds["narra_seed"] = int(seeds.get("narra_seed", 0)) + int(seeds["starter_seed"])
			seeds.erase("starter_seed")
		if leaves_collected_by_type.has("starter_seed"):
			leaves_collected_by_type["narra_seed"] = int(leaves_collected_by_type.get("narra_seed", 0)) + int(leaves_collected_by_type["starter_seed"])
			leaves_collected_by_type.erase("starter_seed")

		selected_seed = res.get("selected_seed", "narra_seed")
		if selected_seed == "starter_seed":
			selected_seed = "narra_seed"
		if not seeds.has(selected_seed):
			selected_seed = seeds.keys()[0] if not seeds.is_empty() else "narra_seed"

		var px = res.get("pos_x", 0.0)
		var py = res.get("pos_y", 0.0)
		if px != 0.0 or py != 0.0:
			global_position = Vector2(px, py)

		var trees = res.get("planted_trees", {})
		if typeof(trees) == TYPE_DICTIONARY and not trees.is_empty():
			_restore_planted_trees(trees)

		_update_ui()
		seeds_updated.emit()
		progress_loaded = true
		print("Progress loaded from server. Trees restored: ", planted_trees.size())
		Tutorial.begin(int(res.get("tutorial_step", 0)))
	else:
		# CRITICAL for the player to see: autosave is now disabled, so
		# anything they do this session will be lost when they close.
		Toast.error("Could not load your saved progress. Your play won't be saved — check your connection and restart the game.")
		push_error("SILONG: could not load progress (%s). Autosave is DISABLED for this session to protect your saved trees. Restart the game once the server is reachable." % res.get("error", "unknown error"))
	is_loading_progress = false

## Periodically (and on key events) pushes current world state to the backend.
func _autosave() -> void:
	if is_loading_progress or not Api.is_logged_in():
		return

	# Hard stop: if the load never succeeded, saving now would wipe the
	# player's real progress with this session's empty world.
	if not progress_loaded:
		push_warning("SILONG: autosave skipped — saved progress was never loaded.")
		return

	var trees_data := _serialize_planted_trees()
	Api.save_progress(leaf_count, leaves_collected_by_type, seeds, selected_seed, global_position, trees_data, total_leaves_collected)


## Blocking save — waits for the server to confirm before returning.
## Used on logout so nothing is lost between the last autosave and quitting.
func save_now() -> void:
	if is_loading_progress or not progress_loaded or not Api.is_logged_in():
		return
	var trees_data := _serialize_planted_trees()
	await Api.save_progress(leaf_count, leaves_collected_by_type, seeds, selected_seed, global_position, trees_data, total_leaves_collected)


## Pulls the authoritative coin balance and updates the HUD. Runs on a
## timer so admin-approved GCash purchases appear without the player
## having to open the shop.
func _sync_coins() -> void:
	if not Api.is_logged_in() or is_loading_progress:
		return
	if not Api.has_method("get_coin_balance"):
		return

	var res = await Api.get_coin_balance()
	if not res.get("ok", false):
		return

	var server_balance := int(res.get("coin_balance", coins))
	if server_balance != coins:
		var gained := server_balance - coins
		coins = server_balance
		_update_ui()
		# An admin just approved a GCash purchase — tell the player, since
		# nothing they did caused this and they'd otherwise miss it.
		if gained > 0:
			Sfx.play("coins")
			Toast.success("+%d coins added to your wallet!" % gained)
