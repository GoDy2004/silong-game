extends Control

# ============================================================
# SILONG — SHOVEL (tree remover)
#
# ATTACH THIS to a node YOU add inside game.tscn's CanvasLayer.
# It is NOT an autoload — an autoload would follow you onto the intro
# and login screens, which is why the shovel appeared on the splash.
#
# WHAT NODE TO USE
#   Any Control works: TextureButton, TextureRect, Button or Panel.
#   TextureButton is easiest if you have shovel art.
#
# HOW IT WORKS
#   Press and hold the shovel, drag onto a planted tree, release.
#   The tree is removed and the plot stays as SOIL, so a higher-tier
#   seed can go straight in without hoeing again.
#
# NEEDS
#   * the "player" group (player.gd already joins it)
#   * player.remove_tree_at(tile)  — in the updated player.gd
#   * the "Toast" autoload
# ============================================================

## Drag the icon under the finger, or leave the button in place.
@export var show_drag_ghost: bool = true
## Ghost size in pixels while dragging.
@export var ghost_size: Vector2 = Vector2(64, 64)
## Ask before removing a fully grown tree. Off = instant, like PvZ.
@export var confirm_grown_trees: bool = false
## Prints drag coordinates and the resolved tile to the console.
@export var debug_logging: bool = false

var _dragging := false
var _ghost: TextureRect
var _confirm_tile: Vector2i
var _confirm_dialog: ConfirmationDialog


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	gui_input.connect(_on_gui_input)
	

	if show_drag_ghost:
		_build_ghost()


## Builds the thing that follows the finger. If no texture can be found,
## a plain coloured square is used instead — an invisible ghost is the
## most common reason this looks like "nothing happens".
func _build_ghost() -> void:
	var tex := _find_icon_texture()

	_ghost = TextureRect.new()
	_ghost.custom_minimum_size = ghost_size
	_ghost.size = ghost_size
	_ghost.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_ghost.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ghost.modulate = Color(1, 1, 1, 0.85)
	_ghost.visible = false
	_ghost.z_index = 100

	if tex != null:
		_ghost.texture = tex
	else:
		push_warning("ShovelButton: no icon texture found. Set Texture > Normal on the button. Using a placeholder square.")
		var fallback := ColorRect.new()
		fallback.color = Color(0.72, 0.74, 0.78, 0.9)
		fallback.set_anchors_preset(Control.PRESET_FULL_RECT)
		fallback.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_ghost.add_child(fallback)

	# Added to the CanvasLayer rather than to this button, so it can move
	# freely across the whole screen instead of being clipped.
	#
	# DEFERRED on purpose: during _ready() the parent is still adding its
	# own children, and Godot blocks add_child() while that's happening.
	# call_deferred waits until the tree has settled.
	get_parent().add_child.call_deferred(_ghost)


## Pulls the icon off whatever node type this script is attached to, so
## the dragged ghost matches the button the player pressed.
func _find_icon_texture() -> Texture2D:
	# get() returns null when the property doesn't exist on this node type,
	# so this works for TextureButton, TextureRect and Button alike without
	# naming the class. Writing "self is TextureButton" would not compile:
	# the script declares "extends Control", so the checker knows self can
	# never be a TextureButton.
	var tex = get("texture_normal")      # TextureButton
	if tex != null:
		return tex
	tex = get("texture")                 # TextureRect / Sprite-like
	if tex != null:
		return tex
	tex = get("icon")                    # Button
	if tex != null:
		return tex

	# Nothing on this node — look for an image child, a common setup.
	for c in get_children():
		if c is TextureRect and c.texture != null:
			return c.texture
		if c is Sprite2D and c.texture != null:
			return c.texture
	return null


# ---------------- Drag ----------------

## Screen-space position of an input event. get_global_mouse_position()
## means different things for Node2D and for Controls in a CanvasLayer,
## which is exactly the kind of mix-up that makes a drag land nowhere.
## The viewport's mouse position is always plain screen pixels.
func _event_pos(event: InputEvent) -> Vector2:
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		return event.position
	if event is InputEventMouseButton or event is InputEventMouseMotion:
		return event.position
	return get_viewport().get_mouse_position()


func _on_gui_input(event: InputEvent) -> void:
	if (event is InputEventScreenTouch or event is InputEventMouseButton) and event.pressed:
		# gui_input gives coordinates relative to THIS control, so convert
		# back to screen space before using them.
		_start_drag(global_position + event.position)
		accept_event()


func _input(event: InputEvent) -> void:
	if not _dragging:
		return

	if event is InputEventScreenDrag or event is InputEventMouseMotion:
		_move_ghost(_event_pos(event))
		get_viewport().set_input_as_handled()

	elif (event is InputEventScreenTouch or event is InputEventMouseButton) and not event.pressed:
		_end_drag(_event_pos(event))
		get_viewport().set_input_as_handled()


func _start_drag(pos: Vector2) -> void:
	_dragging = true
	if debug_logging:
		print("Shovel: drag started at screen ", pos)
	if _ghost != null and is_instance_valid(_ghost):
		_ghost.visible = true
		_move_ghost(pos)
	modulate = Color(1, 1, 1, 0.5)     # dim the button while it's "lifted"


func _move_ghost(pos: Vector2) -> void:
	if _ghost != null and is_instance_valid(_ghost):
		_ghost.position = pos - ghost_size * 0.5


func _end_drag(pos: Vector2) -> void:
	_dragging = false
	modulate = Color(1, 1, 1, 1)
	if _ghost != null and is_instance_valid(_ghost):
		_ghost.visible = false

	var players := get_tree().get_nodes_in_group("player")
	if players.is_empty():
		return
	var player = players[0]

	if not player.has_method("remove_tree_at"):
		push_error("Shovel: player.gd has no remove_tree_at(). Use the updated player.gd.")
		return

	var tilemap = player.tilemap
	if tilemap == null:
		return

	# Screen position -> world position. The canvas transform accounts for
	# the camera, so this is correct wherever the player has scrolled to.
	var world_pos: Vector2 = get_viewport().get_canvas_transform().affine_inverse() * pos
	var tile: Vector2i = tilemap.local_to_map(tilemap.to_local(world_pos))

	if debug_logging:
		print("Shovel: released at screen ", pos, " -> world ", world_pos,
			" -> tile ", tile, " | trees at ", player.planted_trees.keys())

	if not player.planted_trees.has(tile):
		Toast.warn("No tree there. Drag the shovel onto one of your trees.")
		return

	if confirm_grown_trees and _is_grown(player, tile):
		_ask_confirm(tile)
		return

	_do_remove(player, tile)


func _is_grown(player, tile: Vector2i) -> bool:
	var data = player.planted_trees.get(tile, {})
	var node = data.get("node")
	return node != null and is_instance_valid(node) and "is_fully_grown" in node and node.is_fully_grown


func _do_remove(player, tile: Vector2i) -> void:
	var label := "Tree"
	var data = player.planted_trees.get(tile, {})
	var node = data.get("node")
	if node != null and is_instance_valid(node) and "seed_type" in node:
		label = player.SEED_CATALOG.get(node.seed_type, {}).get("name", "Tree")

	if player.remove_tree_at(tile):
		Sfx.play("shovel")
		Toast.success("%s removed. The plot is free for a new seed." % label)
	else:
		Toast.error("Could not remove that tree.")


# ---------------- Optional confirmation ----------------

func _ask_confirm(tile: Vector2i) -> void:
	_confirm_tile = tile
	if _confirm_dialog == null:
		_confirm_dialog = ConfirmationDialog.new()
		_confirm_dialog.title = "Remove this tree?"
		_confirm_dialog.dialog_text = "This tree is fully grown. Removing it won't refund the seed."
		_confirm_dialog.confirmed.connect(_on_confirmed)
		get_parent().add_child(_confirm_dialog)
		await get_tree().process_frame     # let it enter the tree first
	_confirm_dialog.popup_centered()


func _on_confirmed() -> void:
	var players := get_tree().get_nodes_in_group("player")
	if players.is_empty():
		return
	_do_remove(players[0], _confirm_tile)
