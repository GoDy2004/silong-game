extends Node

# ============================================================
# SILONG — TUTORIAL MANAGER
#
# Add as an AUTOLOAD named "Tutorial"
#   Project > Project Settings > Globals
#   Path: res://scripts/TutorialManager.gd     Node Name: Tutorial
#
# Builds its own overlay in code, so it points at your EXISTING buttons
# without you adding or renaming a single node in game.tscn.
#
# ------------------------------------------------------------
# TWO KINDS OF STEP
#
#   mode = "do"    The player must perform the action. Screen dims except
#                  a hole over the required button — nothing else can be
#                  tapped until it's done.
#
#   mode = "info"  For features a new player CAN'T use yet (sponsoring
#                  needs 10,000 coins, GCash needs real money, ads are
#                  rate limited). Whole screen dims, a ring shows where
#                  the feature lives, a "Got it" button continues. The
#                  feature stays locked so the player can't open a panel
#                  and get stuck behind the overlay.
#
# ------------------------------------------------------------
# EDITING STEPS — every field is optional except id/title/text
#
#   id        unique key
#   mode      "do" (default) or "info"
#   title     heading, e.g. "Water Your Tree"
#   text      simple-English explanation
#   icon      res:// path to a texture, or "" for none
#   target    NODE NAME to spotlight (searched anywhere in the scene)
#   action    "do" only — completed by Tutorial.notify_action(action).
#             Leave "" to complete when the target Button is pressed.
#   count     how many times the action is needed (default 1)
#   blocking  "do" only — false for actions done out in the world,
#             otherwise the player couldn't walk anywhere
#   button    "info" only — continue label (default "Got it")
#   box       panel position: "auto" (default), "top", "bottom", "center"
# ============================================================

signal tutorial_started
signal step_changed(index: int, step: Dictionary)
signal tutorial_finished

const TUTORIAL_ENABLED := true
## Shows a Skip button. false for real players; true while rehearsing.
const SHOW_SKIP_BUTTON := false
const SAVE_TO_SERVER := true

const FADE_TIME := 0.25
const SLIDE_DISTANCE := 24.0

# On steps that can't dim permanently (the player has to walk), the screen
# darkens briefly so the highlight is impossible to miss, then clears.
const FLASH_ALPHA := 0.6      # how dark the attention flash goes
const FLASH_HOLD := 1.2       # seconds held before it fades
const FLASH_FADE := 0.6       # seconds to fade back to clear

const STEPS := [
	{
		"id": "welcome",
		"mode": "info",
		"title": "Welcome to SILONG!",
		"text": "Grow trees, earn coins, and turn them into REAL saplings planted by our partner NGOs. Let's learn the basics.",
		"icon": "",
		"target": "",
		"button": "Let's go!",
		"box": "center"
	},
	{
		"id": "move",
		"mode": "do",
		"title": "Move Around",
		"text": "Drag the joystick to walk around your farm. The glowing squares are your farm plots — they're the only places you can plant.",
		"icon": "",
		"target": "TouchScreenJoystick",
		"tiles": "plantable",
		"action": "move",
		"count": 1,
		"blocking": true
	},
	{
		# Not blocking: the player has to WALK to a plot, so the joystick
		# must stay usable. The glowing squares show where to go.
		"id": "hoe",
		"mode": "do",
		"title": "Find a Planting Plot",
		"text": "Only the glowing squares can be planted on. Walk onto one and tap the HOE to turn it into soil.",
		"icon": "",
		"target": "HoeButton",
		"tiles": "plantable",
		"action": "hoe",
		"count": 1,
		"blocking": false,
		"box": "top"
	},
	{
		# Target is the inventory POPUP, not the small HUD button that
		# opens it. While the popup is hidden nothing is blocked, so the
		# player can open it; once it's open the hole covers the whole
		# popup so every seed slot stays tappable.
		"id": "select_seed",
		"mode": "do",
		"title": "Choose a Seed",
		"text": "Tap your seed bag to open the inventory, then tap a seed to select it.",
		"icon": "",
		"target": ["InventoryInstance", "InventoryPanel"],
		"action": "select_seed",
		"count": 1,
		"blocking": true,
		"box": "top"
	},
	{
		"id": "plant",
		"mode": "do",
		"title": "Plant Your First Tree",
		"text": "Standing on the soil you just tilled, tap PLANT.",
		"icon": "",
		"target": "PlantButton",
		"tiles": "plantable",
		"action": "plant",
		"count": 1,
		"blocking": true
	},
	{
		"id": "water",
		"mode": "do",
		"title": "Water Your Tree",
		"text": "Tap the WATER button to help your tree grow. It grows one stage each time you water it.",
		"icon": "",
		"target": "WaterButton",
		"action": "water",
		"count": 1,
		"blocking": true
	},
	{
		"id": "collect",
		"mode": "do",
		"title": "Collect the Leaves",
		"text": "When your tree is grown it drops leaves. Walk into them to collect 3.",
		"icon": "",
		"target": "",
		"action": "collect_leaf",
		"count": 3,
		"blocking": false,
		"box": "top"
	},
	{
		"id": "sell",
		"mode": "do",
		"title": "Sell for Coins",
		"text": "Walk to the merchant and tap YES to sell your leaves.",
		"icon": "",
		"target": "",
		"world_target": ["Npc", "npc", "Merchant"],
		"action": "sell",
		"count": 1,
		"blocking": false,
		"box": "top"
	},
	{
		"id": "seed_upgrade",
		"mode": "info",
		"title": "Better Seeds, Better Leaves",
		"text": "The seed merchant sells Narra, Tropical Almond and Apple seeds. They cost more, but their leaves and fruit sell for much more. Come back when you've saved up.",
		"icon": "",
		"target": "",
		"world_target": ["SeedShopNpc", "SeedShopNPC"],
		"button": "Got it"
	},
	{
		# Sits straight after seed_upgrade on purpose: the moment a player
		# is told about better seeds is the moment they wonder where to
		# put them. "info" rather than "do" — making someone destroy a
		# tree to pass the tutorial is a poor trade, and a new player may
		# not have one to spare.
		#
		# TARGET NAME: the shovel is a node you added to game.tscn by hand,
		# so its name is whatever you called it. The list below covers the
		# usual spellings and the tutorial uses whichever one it finds on
		# screen. If none match, the step still shows its text and prints
		# a warning naming the step — rename the node, or add its real
		# name to this list.
		"id": "shovel",
		"mode": "info",
		"title": "Need More Space?",
		"text": "Press and hold the shovel, drag it onto a tree, then let go. The tree is removed, so a better seed can planted but you need to hoe again.",
		"icon": "",
		"target": ["ShovelButton", "Shovel", "ShovelBtn", "Shovel_Button",
			"ShovelTextureButton", "Shovel_Btn"],
		"button": "Got it"
	},
	{
		"id": "impact",
		"mode": "info",
		"title": "Your Real-World Impact",
		"text": "This is the heart of SILONG. Every 12,000 coins sponsors one REAL sapling. Tap Sponsor to choose which reforestation project it goes to.",
		"icon": "",
		"target": "ImpactPanel",
		"button": "Got it"
	},
	{
		"id": "weekly_tasks",
		"mode": "do",
		"title": "Weekly Tasks",
		"text": "Tap here to see your weekly goals and claim rewards.",
		"icon": "",
		"target": "WeeklyTask_Panel",
		"until_visible": "WeeklyTaskUI",
		"action": "",
		"count": 1,
		"blocking": true
	},
	{
		"id": "leaderboard",
		"mode": "info",
		"title": "Leaderboard",
		"text": "Open the menu to see the top players. Rankings are based on how many real saplings you've sponsored.",
		"icon": "",
		"target": "Menu_Button",
		"button": "Got it"
	},
	{
		"id": "notifications",
		"mode": "do",
		"title": "Notifications",
		"text": "Tap the bell for news about your purchases, achievements and planted saplings.",
		"icon": "",
		"target": "NotifButton",
		"until_visible": "NotifPanel",
		"action": "",
		"count": 1,
		"blocking": true
	},
	{
		"id": "shop",
		"mode": "info",
		"title": "The Coin Shop",
		"text": "You can buy coins with GCash here. Upload a screenshot of your GCash receipt and the reference number fills in by itself. An administrator checks each payment before coins arrive. This is optional — everything can be earned by playing.",
		"icon": "",
		"target": "ShopPanel",
		"button": "Got it"
	},
	{
		"id": "ads",
		"mode": "info",
		"title": "Rewarded Ads",
		"text": "Watching a short ad skip waiting time instantly. There are hourly and daily limits, and you must play between ads, so gameplay is always the main way to progress.",
		"icon": "",
		"target": "WatchAdButton",
		"button": "Got it"
	},
	{
		"id": "done",
		"mode": "info",
		"title": "Tutorial Complete!",
		"text": "Plant, water, collect, sell, repeat. Every coin you earn brings a real sapling closer to the ground. Happy planting!",
		"icon": "",
		"target": "",
		"button": "Start Playing",
		"box": "center"
	}
]

# ---------------- State ----------------
var _active := false
var _index := 0
var _progress := 0
var _target: Control = null
var _connected_button: Button = null
var _full_dim := false
var _slide := 0.0          # animated offset used by the slide-in
var _box_mode := "auto"

# ---------------- UI ----------------
var _layer: CanvasLayer
var _dims: Array[ColorRect] = []
var _ring: Panel
var _box: PanelContainer
var _icon: TextureRect
var _title: Label
var _body: Label
var _counter: Label
var _continue: Button
var _skip: Button
var _pulse: Tween
var _fade: Tween

# World-tile markers (the plantable plots)
var _marker_root: Control
var _markers: Array[Panel] = []
var _tilemap: TileMapLayer = null
var _step_tiles: Array = []
var _target_names: Array = []
var _world_target_names: Array = []
var _until_visible := ""
var _world_ring: Panel
var _flash: ColorRect
var _flash_tween: Tween
var _step_blocking := false
var _marker_pulse: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)
	_build_ui()


## Called by player.gd once saved progress is known.
func begin(saved_step: int = 0) -> void:
	if not TUTORIAL_ENABLED:
		return
	if saved_step >= STEPS.size():
		_finish(false)
		return

	_index = maxi(saved_step, 0)
	_progress = 0
	_active = true
	_layer.visible = true
	set_process(true)
	tutorial_started.emit()
	_show_step()


func is_active() -> bool:
	return _active


## Called from gameplay code, e.g. Tutorial.notify_action("water")
func notify_action(action: String) -> void:
	if not _active:
		return
	var step: Dictionary = STEPS[_index]
	if String(step.get("mode", "do")) != "do":
		return
	if String(step.get("action", "")) != action:
		return

	_progress += 1
	_update_counter()
	if _progress >= int(step.get("count", 1)):
		_advance()


func skip_all() -> void:
	_finish(true)


# ---------------- Step flow ----------------

func _show_step() -> void:
	_progress = 0
	_disconnect_button()

	var step: Dictionary = STEPS[_index]
	var mode := String(step.get("mode", "do"))
	_box_mode = String(step.get("box", "auto"))
	_step_tiles = _resolve_tiles(step)
	_target_names = _resolve_target_names(step)
	_world_target_names = _resolve_world_targets(step)
	_until_visible = String(step.get("until_visible", ""))
	_target = _pick_target()

	if _target == null and not _target_names.is_empty():
		push_warning("SILONG Tutorial: none of %s found for step '%s'. Showing the text without a spotlight — fix the 'target' name in STEPS." % [str(_target_names), step.get("id")])

	_title.text = String(step.get("title", ""))
	_body.text = String(step.get("text", ""))
	_set_icon(String(step.get("icon", "")))

	if mode == "info":
		_full_dim = true
		_step_blocking = false
		_continue.text = String(step.get("button", "Got it"))
		_continue.visible = true
	else:
		_full_dim = false
		_continue.visible = false
		_step_blocking = bool(step.get("blocking", true))

		# No action given: complete when the highlighted button is pressed.
		# Many HUD "buttons" are a Panel wrapping a Button, so fall back
		# to the first Button inside the target.
		if String(step.get("action", "")) == "":
			var btn := _button_for(_target)
			if btn != null:
				_connected_button = btn
				if not _connected_button.pressed.is_connected(_on_target_pressed):
					_connected_button.pressed.connect(_on_target_pressed)

	_update_counter()
	step_changed.emit(_index, step)
	_layout()
	_start_pulse()
	_start_marker_pulse()
	_play_intro()
	_play_attention_flash()


## Darkens the screen for a moment so the player notices the highlight,
## then clears it. Only runs on steps with no permanent dim — the ones
## where the player has to walk somewhere.
func _play_attention_flash() -> void:
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()

	if _full_dim or _step_blocking:
		_flash.color.a = 0.0
		return

	_flash.color.a = FLASH_ALPHA
	_flash_tween = create_tween()
	_flash_tween.tween_interval(FLASH_HOLD)
	_flash_tween.tween_property(_flash, "color:a", 0.0, FLASH_FADE)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## Fades and slides the panel in so steps don't snap between each other.
func _play_intro() -> void:
	if _fade != null and _fade.is_valid():
		_fade.kill()
	_box.modulate.a = 0.0
	_ring.modulate.a = 0.0
	_slide = SLIDE_DISTANCE

	_fade = create_tween().set_parallel(true)
	_fade.tween_property(_box, "modulate:a", 1.0, FADE_TIME)
	_fade.tween_property(_ring, "modulate:a", 1.0, FADE_TIME)
	_fade.tween_property(self, "_slide", 0.0, FADE_TIME)\
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _set_icon(path: String) -> void:
	if path != "" and ResourceLoader.exists(path):
		_icon.texture = load(path)
		_icon.visible = true
	else:
		_icon.texture = null
		_icon.visible = false


## The Button to listen to for a step: the target itself, or the first
## Button inside it (HoePanel > HoeButton, WeeklyTask_Panel > Button).
func _button_for(node: Control) -> Button:
	if node == null:
		return null
	if node is Button:
		return node
	return _first_button(node)


func _first_button(node: Node) -> Button:
	for c in node.get_children():
		if c is Button:
			return c
		var deeper := _first_button(c)
		if deeper != null:
			return deeper
	return null


## Some steps are "open this panel". Watching for the panel to become
## visible is more reliable than guessing which button opens it.
func _check_until_visible() -> void:
	if _until_visible == "":
		return
	var root := get_tree().current_scene
	if root == null:
		return
	var n := root.find_child(_until_visible, true, false) as CanvasItem
	if n != null and n.is_visible_in_tree():
		_advance()


func _on_target_pressed() -> void:
	if _active:
		_advance()


func _on_continue_pressed() -> void:
	if _active:
		_advance()


func _advance() -> void:
	_disconnect_button()
	_save_step(_index + 1)

	_index += 1
	if _index >= STEPS.size():
		_finish(false)
		return
	_show_step()


func _finish(skipped: bool) -> void:
	_active = false
	_disconnect_button()
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	if _flash != null:
		_flash.color.a = 0.0
	set_process(false)
	if _layer:
		_layer.visible = false
	_save_step(STEPS.size())
	tutorial_finished.emit()
	print("SILONG Tutorial: ", "skipped" if skipped else "complete")


func _save_step(step: int) -> void:
	if not SAVE_TO_SERVER or not Api.is_logged_in():
		return
	if Api.has_method("set_tutorial_step"):
		Api.set_tutorial_step(step)   # fire and forget


func _disconnect_button() -> void:
	if _connected_button != null and is_instance_valid(_connected_button):
		if _connected_button.pressed.is_connected(_on_target_pressed):
			_connected_button.pressed.disconnect(_on_target_pressed)
	_connected_button = null


func _find_target(node_name: String) -> Control:
	if node_name == "":
		return null
	var root := get_tree().current_scene
	if root == null:
		return null
	# owned = false so nodes inside instanced scenes are found too.
	return root.find_child(node_name, true, false) as Control


## "target" may be one name or a list of names. With a list, whichever is
## currently ON SCREEN wins — so a step can point at the button that opens
## a panel, then jump to the panel itself once it's open.
func _resolve_target_names(step: Dictionary) -> Array:
	var t = step.get("target", "")
	if typeof(t) == TYPE_ARRAY:
		return t
	if typeof(t) == TYPE_STRING and t != "":
		return [t]
	return []


func _pick_target() -> Control:
	var first_found: Control = null
	for n in _target_names:
		var c := _find_target(String(n))
		if c == null:
			continue
		if first_found == null:
			first_found = c
		if c.is_visible_in_tree():
			return c
	return first_found


# ---------------- Plot markers ----------------

## A step can ask for tile highlights with either
##   "tiles": "plantable"            -> asks player.gd for the real list
##   "tiles": [Vector2i(5,-7), ...]  -> an explicit list
func _resolve_tiles(step: Dictionary) -> Array:
	var t = step.get("tiles", null)
	if t == null:
		return []

	if typeof(t) == TYPE_STRING:
		if t == "plantable":
			var players := get_tree().get_nodes_in_group("player")
			if players.is_empty():
				return []
			var p = players[0]
			if p.has_method("get_plantable_tiles"):
				return p.get_plantable_tiles()
			push_warning("SILONG Tutorial: player.gd has no get_plantable_tiles() — add it to highlight the plots.")
		return []

	if typeof(t) == TYPE_ARRAY:
		return t
	return []


func _get_tilemap() -> TileMapLayer:
	if _tilemap != null and is_instance_valid(_tilemap):
		return _tilemap
	var root := get_tree().current_scene
	if root == null:
		return null
	_tilemap = root.find_child("Grass", true, false) as TileMapLayer
	if _tilemap == null:
		push_warning("SILONG Tutorial: TileMapLayer 'Grass' not found — plot markers disabled.")
	return _tilemap


func _make_marker() -> Panel:
	var m := Panel.new()
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var st := StyleBoxFlat.new()
	st.bg_color = Color(1, 0.87, 0.36, 0.22)
	st.border_width_left = 3
	st.border_width_top = 3
	st.border_width_right = 3
	st.border_width_bottom = 3
	st.border_color = Color(1, 0.87, 0.36, 0.95)
	st.corner_radius_top_left = 4
	st.corner_radius_top_right = 4
	st.corner_radius_bottom_right = 4
	st.corner_radius_bottom_left = 4
	m.add_theme_stylebox_override("panel", st)
	_marker_root.add_child(m)
	return m


## "world_target" names a node out in the LEVEL rather than a UI control —
## the merchant, the seed shop. One name or a list.
func _resolve_world_targets(step: Dictionary) -> Array:
	var t = step.get("world_target", "")
	if typeof(t) == TYPE_ARRAY:
		return t
	if typeof(t) == TYPE_STRING and t != "":
		return [t]
	return []


## Screen-space box around a world object, taken from its sprite when it
## has one so the ring actually fits the character.
func _world_node_rect(node: Node2D) -> Rect2:
	for c in node.get_children():
		if c is Sprite2D or c is AnimatedSprite2D:
			if c.has_method("get_rect"):
				var r: Rect2 = c.get_rect()
				var tl: Vector2 = c.to_global(r.position)
				var br: Vector2 = c.to_global(r.end)
				return Rect2(tl, br - tl).grow(6.0)
	# No sprite found — a sensible box around the origin.
	return Rect2(node.global_position - Vector2(20, 30), Vector2(40, 60))


func _update_world_ring() -> void:
	if _world_ring == null:
		return
	if _world_target_names.is_empty():
		_world_ring.visible = false
		return

	var root := get_tree().current_scene
	if root == null:
		_world_ring.visible = false
		return

	var node: Node2D = null
	for n in _world_target_names:
		node = root.find_child(String(n), true, false) as Node2D
		if node != null:
			break

	if node == null or not node.is_inside_tree():
		_world_ring.visible = false
		return

	var xform := get_viewport().get_canvas_transform()
	var rect := _world_node_rect(node)
	var tl := xform * rect.position
	var br := xform * rect.end
	_world_ring.position = tl
	_world_ring.size = br - tl
	_world_ring.visible = true


## Converts each tile to screen space and draws a marker over it. Runs
## every frame because the camera follows the player.
func _update_markers() -> void:
	if _step_tiles.is_empty():
		for m in _markers:
			m.visible = false
		return

	var tm := _get_tilemap()
	if tm == null:
		return

	var xform := get_viewport().get_canvas_transform()
	var tile_size := Vector2(16, 16)
	if tm.tile_set != null:
		tile_size = Vector2(tm.tile_set.tile_size)
	var half: Vector2 = tile_size * tm.global_scale * 0.5

	while _markers.size() < _step_tiles.size():
		_markers.append(_make_marker())

	for i in _markers.size():
		if i >= _step_tiles.size():
			_markers[i].visible = false
			continue
		var tile: Vector2i = _step_tiles[i]
		var center: Vector2 = tm.to_global(tm.map_to_local(tile))
		var top_left: Vector2 = xform * (center - half)
		var bottom_right: Vector2 = xform * (center + half)
		_markers[i].position = top_left
		_markers[i].size = bottom_right - top_left
		_markers[i].visible = true


# ---------------- UI construction ----------------

func _build_ui() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 128
	_layer.visible = false
	add_child(_layer)

	for i in 4:
		var d := ColorRect.new()
		d.color = Color(0, 0, 0, 0.66)
		d.mouse_filter = Control.MOUSE_FILTER_STOP   # swallows taps
		_layer.add_child(d)
		_dims.append(d)

	# Brief attention flash. MOUSE_FILTER_IGNORE so it never blocks a tap,
	# even while it's visible.
	_flash = ColorRect.new()
	_flash.color = Color(0, 0, 0, 0.0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_layer.add_child(_flash)

	# Holds the plot markers. Added after the dims so the plots stay
	# visible through the darkened overlay.
	_marker_root = Control.new()
	_marker_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marker_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_layer.add_child(_marker_root)

	# Ring drawn over a WORLD object (the merchant, the seed shop). Lives
	# in _marker_root so it pulses and sits above the dim like the plots.
	_world_ring = Panel.new()
	_world_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var world_style := StyleBoxFlat.new()
	world_style.bg_color = Color(1, 0.87, 0.36, 0.18)
	world_style.border_width_left = 3
	world_style.border_width_top = 3
	world_style.border_width_right = 3
	world_style.border_width_bottom = 3
	world_style.border_color = Color(1, 0.87, 0.36, 0.95)
	world_style.corner_radius_top_left = 10
	world_style.corner_radius_top_right = 10
	world_style.corner_radius_bottom_right = 10
	world_style.corner_radius_bottom_left = 10
	_world_ring.add_theme_stylebox_override("panel", world_style)
	_world_ring.visible = false
	_marker_root.add_child(_world_ring)

	_ring = Panel.new()
	_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ring_style := StyleBoxFlat.new()
	ring_style.bg_color = Color(0, 0, 0, 0)
	ring_style.border_width_left = 4
	ring_style.border_width_top = 4
	ring_style.border_width_right = 4
	ring_style.border_width_bottom = 4
	ring_style.border_color = Color(1, 0.87, 0.36)
	ring_style.corner_radius_top_left = 12
	ring_style.corner_radius_top_right = 12
	ring_style.corner_radius_bottom_right = 12
	ring_style.corner_radius_bottom_left = 12
	_ring.add_theme_stylebox_override("panel", ring_style)
	_layer.add_child(_ring)

	# Added last so it draws — and receives input — above the dim panels.
	_box = PanelContainer.new()
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box_style := StyleBoxFlat.new()
	box_style.bg_color = Color(0.949, 0.784, 0.639)
	box_style.border_width_left = 5
	box_style.border_width_top = 5
	box_style.border_width_right = 5
	box_style.border_width_bottom = 5
	box_style.border_color = Color(0.647, 0.333, 0.223)
	box_style.corner_radius_top_left = 18
	box_style.corner_radius_top_right = 18
	box_style.corner_radius_bottom_right = 18
	box_style.corner_radius_bottom_left = 18
	box_style.content_margin_left = 16
	box_style.content_margin_top = 12
	box_style.content_margin_right = 16
	box_style.content_margin_bottom = 12
	_box.add_theme_stylebox_override("panel", box_style)
	_layer.add_child(_box)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	_box.add_child(vb)

	# Icon + title on one row.
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	vb.add_child(head)

	_icon = TextureRect.new()
	_icon.custom_minimum_size = Vector2(32, 32)
	_icon.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon.visible = false
	head.add_child(_icon)

	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 20)
	_title.add_theme_color_override("font_color", Color(0.353, 0.22, 0.145))
	_title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_title)

	_body = Label.new()
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.custom_minimum_size = Vector2(420, 0)
	_body.add_theme_font_size_override("font_size", 15)
	_body.add_theme_color_override("font_color", Color(0.353, 0.22, 0.145))
	vb.add_child(_body)

	_counter = Label.new()
	_counter.add_theme_font_size_override("font_size", 13)
	_counter.add_theme_color_override("font_color", Color(0.45, 0.32, 0.22))
	vb.add_child(_counter)

	_continue = Button.new()
	_continue.text = "Got it"
	_continue.custom_minimum_size = Vector2(0, 40)
	_continue.visible = false
	_continue.pressed.connect(_on_continue_pressed)
	var btn_style := StyleBoxFlat.new()
	btn_style.bg_color = Color(0.647, 0.333, 0.223)
	btn_style.corner_radius_top_left = 12
	btn_style.corner_radius_top_right = 12
	btn_style.corner_radius_bottom_right = 12
	btn_style.corner_radius_bottom_left = 12
	_continue.add_theme_stylebox_override("normal", btn_style)
	_continue.add_theme_color_override("font_color", Color(0.98, 0.93, 0.85))
	vb.add_child(_continue)

	_skip = Button.new()
	_skip.text = "Skip tutorial"
	_skip.visible = SHOW_SKIP_BUTTON
	_skip.pressed.connect(skip_all)
	vb.add_child(_skip)


func _process(_delta: float) -> void:
	# Targets move (panels slide, joysticks reposition), so realign each frame.
	if _active:
		_layout()
		_check_until_visible()


func _set_dims_visible(v: bool) -> void:
	for d in _dims:
		d.visible = v


func _update_counter() -> void:
	var step: Dictionary = STEPS[_index]
	var total := int(step.get("count", 1))
	if String(step.get("mode", "do")) == "do" and total > 1:
		_counter.text = "%d / %d" % [_progress, total]
	else:
		_counter.text = "Step %d of %d" % [_index + 1, STEPS.size()]


func _layout() -> void:
	var vp := get_viewport().get_visible_rect().size

	# The target can appear or disappear mid-step (a popup opening), so
	# re-pick every frame rather than trusting the one chosen at the start.
	if not _target_names.is_empty():
		_target = _pick_target()

	var has_target: bool = _target != null and is_instance_valid(_target) and _target.is_visible_in_tree()
	_set_dims_visible(_full_dim or (_step_blocking and has_target))
	var hole := Rect2()

	if has_target:
		hole = _target.get_global_rect().grow(10.0)
		hole.position.x = clampf(hole.position.x, 0.0, vp.x)
		hole.position.y = clampf(hole.position.y, 0.0, vp.y)
		hole.size.x = clampf(hole.size.x, 0.0, vp.x - hole.position.x)
		hole.size.y = clampf(hole.size.y, 0.0, vp.y - hole.position.y)
		_ring.visible = true
		_ring.position = hole.position
		_ring.size = hole.size
	else:
		_ring.visible = false

	if _full_dim:
		# Info step: cover everything so the feature can't be opened.
		_dims[0].position = Vector2.ZERO
		_dims[0].size = vp
		for i in range(1, 4):
			_dims[i].size = Vector2.ZERO
	elif has_target:
		# Do step: four panels leaving a tappable hole.
		_dims[0].position = Vector2.ZERO
		_dims[0].size = Vector2(vp.x, hole.position.y)
		_dims[1].position = Vector2(0, hole.end.y)
		_dims[1].size = Vector2(vp.x, maxf(vp.y - hole.end.y, 0.0))
		_dims[2].position = Vector2(0, hole.position.y)
		_dims[2].size = Vector2(hole.position.x, hole.size.y)
		_dims[3].position = Vector2(hole.end.x, hole.position.y)
		_dims[3].size = Vector2(maxf(vp.x - hole.end.x, 0.0), hole.size.y)
	else:
		for d in _dims:
			d.size = Vector2.ZERO

	_update_markers()
	_update_world_ring()
	_place_box(hole, vp, has_target)


func _place_box(hole: Rect2, vp: Vector2, has_target: bool) -> void:
	var bs := _box.size
	var margin := 18.0
	var x := (vp.x - bs.x) * 0.5
	var y := vp.y - bs.y - 40.0

	match _box_mode:
		"center":
			y = (vp.y - bs.y) * 0.5
		"top":
			y = 40.0
		"bottom":
			y = vp.y - bs.y - 40.0
		_:
			# auto: sit beside the spotlight, on whichever side has room
			if has_target:
				x = clampf(hole.get_center().x - bs.x * 0.5, 12.0, maxf(vp.x - bs.x - 12.0, 12.0))
				if hole.end.y + margin + bs.y < vp.y:
					y = hole.end.y + margin
				elif hole.position.y - margin - bs.y > 0.0:
					y = hole.position.y - margin - bs.y
				else:
					y = clampf(vp.y - bs.y - 20.0, 12.0, vp.y)

	_box.position = Vector2(x, y + _slide)


func _start_pulse() -> void:
	if _pulse != null and _pulse.is_valid():
		_pulse.kill()
	if not _ring.visible:
		return
	_pulse = create_tween().set_loops()
	_pulse.tween_property(_ring, "modulate:a", 0.35, 0.6)
	_pulse.tween_property(_ring, "modulate:a", 1.0, 0.6)


## Markers pulse on their own loop so they glow even on steps that have
## no UI target (like "walk to a plot").
func _start_marker_pulse() -> void:
	if _marker_pulse != null and _marker_pulse.is_valid():
		_marker_pulse.kill()
	_marker_pulse = create_tween().set_loops()
	_marker_pulse.tween_property(_marker_root, "modulate:a", 0.45, 0.7)
	_marker_pulse.tween_property(_marker_root, "modulate:a", 1.0, 0.7)
