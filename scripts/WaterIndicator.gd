class_name WaterIndicator
extends Node2D

# ============================================================
# SILONG — "NEEDS WATER" BUBBLE
#
# A small bobbing water-drop bubble above a tree while it needs water.
# Nothing to set up in the editor: each tree script creates one in its
# _ready() with   add_child(WaterIndicator.new())
#
# It asks its tree  needs_water()  a few times a second and shows or
# hides itself. The height is a fixed offset above the tree (OFFSET_Y),
# which keeps it steady; set FOLLOW_SPRITE_HEIGHT to true if you want it
# to rise with the tree instead.
#
# Your icon: res://assets/icons/WaterDroplet.png
# Remove that file and a drop is drawn in code instead.
# ============================================================

const ICON_PATH := "res://assets/icons/WaterDroplet.png"

# ---- SIZE / POSITION — change these two numbers to taste ----
## How big the icon is on screen, in pixels (height of your PNG's longest
## side). 0 = use the image's own size. Try 24, 32 or 48.
const ICON_PIXELS := 5.0
## Overall size of the whole bubble, including the drawn one when you have
## no PNG. 1.0 = normal, 1.5 = half again as big, 0.7 = smaller.
const SIZE_SCALE := 2.0

## Height above the tree for EACH GROWTH STAGE, in pixels.
## More negative = higher up. stage 0 is the freshly planted sprout,
## the last one is the fully grown tree.
## Tweak these numbers until the drop sits nicely on your art.
const STAGE_OFFSETS := {
	0: -12.0,   # seed / mound
	1: -20.0,   # sprout
	2: -20.0,   # small tree
	3: -30.0,   # medium tree
	4: -39.0,   # fully grown
}

## Optional: different heights for one kind of tree, when its art is a
## different size. Leave empty to use STAGE_OFFSETS for everything.
## Example:
##   const SEED_STAGE_OFFSETS := {
##       "apple_seed": {0: -30.0, 1: -44.0, 2: -60.0, 3: -80.0, 4: -96.0},
##   }
const SEED_STAGE_OFFSETS := {}

## Used when a stage isn't listed above.
const OFFSET_Y := -72.0

## true = ignore the table and measure the sprite instead. Only use this
## if all your animation frames are the same size.
const FOLLOW_SPRITE_HEIGHT := false

const GAP_ABOVE_TREE := 3.0
const BOB_PIXELS := 3.0
const BOB_SPEED := 4.0

## Turn on to print which tree each bubble belongs to, and where it is.
## Useful if a bubble appears over empty grass — the print names the node.
const DEBUG := false

const C_BUBBLE := Color(1, 1, 1, 0.95)
const C_OUTLINE := Color(0.12, 0.20, 0.30)
const C_DROP := Color(0.25, 0.62, 0.95)
const C_SHINE := Color(0.85, 0.95, 1.0)

var _tree: Node = null
var _sprite: AnimatedSprite2D = null
var _icon: Sprite2D = null
var _base_y := -40.0
var _t := 0.0
var _check_timer := 0.0


func _ready() -> void:
	_tree = get_parent()

	# Only ever one bubble per tree. If the tree already has one (e.g. the
	# scene was reloaded, or _ready ran twice), this copy removes itself.
	for sibling in _tree.get_children():
		if sibling != self and sibling is WaterIndicator:
			queue_free()
			return
	name = "WaterIndicator"

	_sprite = _tree.get_node_or_null("AnimatedSprite2D")
	z_index = 20                 # draw above leaves, fruit and the player
	z_as_relative = false

	if ResourceLoader.exists(ICON_PATH):
		_icon = Sprite2D.new()
		_icon.texture = load(ICON_PATH)
		_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if ICON_PIXELS > 0.0 and _icon.texture != null:
			var longest := float(max(_icon.texture.get_width(), _icon.texture.get_height()))
			if longest > 0.0:
				_icon.scale = Vector2.ONE * (ICON_PIXELS / longest)
		add_child(_icon)

	visible = false
	_refresh()


func _process(delta: float) -> void:
	# The tree was removed (shovel, scene change): go with it.
	if _tree == null or not is_instance_valid(_tree):
		queue_free()
		return

	_check_timer -= delta
	if _check_timer <= 0.0:
		_check_timer = 0.25
		_refresh()
	if visible:
		_t += delta
		position.y = _base_y + sin(_t * BOB_SPEED) * BOB_PIXELS


func _refresh() -> void:
	var need := false
	if _tree.has_method("needs_water"):
		need = _tree.needs_water()
	elif "is_watered" in _tree:
		need = not _tree.is_watered
	if need and not visible:
		_t = 0.0
		scale = Vector2.ONE * SIZE_SCALE * 0.2
		create_tween().tween_property(self, "scale", Vector2.ONE * SIZE_SCALE, 0.25) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# Never show over a tree that isn't being drawn.
	if _sprite != null and not _sprite.visible:
		need = false
	if need and not visible and DEBUG:
		print("[WaterIndicator] shown for '%s' at %s (parent type: %s)"
			% [_tree.name, str(_tree.global_position), _tree.get_script().resource_path if _tree.get_script() else "?"])
	visible = need
	if need:
		_base_y = _height_above_tree()


## Looks up this tree's current growth stage in the tables above.
func _offset_for_stage() -> float:
	var stage := 0
	if "current_stage" in _tree:
		stage = int(_tree.current_stage)

	# Per-seed table first, if this seed type has one.
	if "seed_type" in _tree:
		var per_seed = SEED_STAGE_OFFSETS.get(str(_tree.seed_type))
		if typeof(per_seed) == TYPE_DICTIONARY and per_seed.has(stage):
			return float(per_seed[stage])

	if STAGE_OFFSETS.has(stage):
		return float(STAGE_OFFSETS[stage])
	return OFFSET_Y


## How far above the tree's origin the bubble sits, in the tree's own space.
func _height_above_tree() -> float:
	if not FOLLOW_SPRITE_HEIGHT:
		return _offset_for_stage()
	if _sprite == null or _sprite.sprite_frames == null:
		return OFFSET_Y
	var tex := _sprite.sprite_frames.get_frame_texture(_sprite.animation, _sprite.frame)
	if tex == null:
		return OFFSET_Y
	var h := tex.get_height() * absf(_sprite.scale.y)
	var top := _sprite.position.y - h if not _sprite.centered else _sprite.position.y - h / 2.0
	top += _sprite.offset.y * absf(_sprite.scale.y)
	return top - GAP_ABOVE_TREE - 12.0 * SIZE_SCALE


func _draw() -> void:
	if _icon != null:
		return
	# Speech-bubble circle with a little tail
	draw_colored_polygon(PackedVector2Array([Vector2(-4, 9), Vector2(4, 9), Vector2(0, 15)]), C_BUBBLE)
	draw_circle(Vector2.ZERO, 11.0, C_BUBBLE)
	draw_arc(Vector2.ZERO, 11.0, 0, TAU, 32, C_OUTLINE, 1.5, true)

	# Water drop
	var drop := PackedVector2Array([Vector2(0, -8), Vector2(-4.6, 0.5), Vector2(4.6, 0.5)])
	draw_colored_polygon(drop, C_DROP)
	draw_circle(Vector2(0, 2.2), 4.8, C_DROP)
	draw_circle(Vector2(-1.8, 1.2), 1.3, C_SHINE)
