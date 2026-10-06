extends Node2D

# ============================================================
# SILONG — APPLE TREE
#
# Attach to the root node of res://scenes/apple_tree.tscn.
#
# Differences from the normal Tree.gd:
#   * Produces apples (appleFruit.tscn) instead of falling leaves.
#   * Only produces while the player is standing within PLAYER_RANGE.
#   * The apple flies straight to the player instead of drifting down.
#   * After FRUITS_PER_HARVEST apples the tree drops back to stage_3 and
#     must be watered again to return to stage_4 and bear the next harvest.
#
# It keeps the same public API as Tree.gd — water_tree(), apply_ad_boost(),
# set_stage(), and the current_stage / is_fully_grown / is_watered /
# watered_at / seed_type / leaf_value properties — so player.gd's
# save/load and ad-boost code works with either tree type.
# ============================================================

const FruitScene = preload("res://scenes/appleFruit.tscn")

const MAX_STAGE   : int = 5
const RIPE_STAGE  : int = MAX_STAGE - 1   # 4 — fully grown, bearing fruit
const RESET_STAGE : int = MAX_STAGE - 2   # 3 — harvested, needs watering

## How many apples one watering produces before the tree resets to stage_3.
# ---- ECONOMY TUNING -----------------------------------------------
# Kept in step with Tree.gd so fruit trees and leaf trees run on the
# same five-minute watering rhythm:
#   FRUITS_PER_HARVEST * FRUIT_INTERVAL = 30 * 10 = 300 seconds.
# At leaf_value 3 that is 90 coins per harvest, against 30 for narra and
# 60 for tropical almond — the tier spread the seed prices assume.
#
# Both numbers moved together with Tree.gd's LEAF_INTERVAL (20s -> 10s).
# FRUITS_PER_HARVEST had to double as well, or the harvest would have
# finished in 150 seconds instead of 300 and the apple tree would pay out
# twice as fast as every other tree. That is the trap in this file: the
# leaf trees stop on a timer, but this one stops on a COUNT, so changing
# the interval alone silently changes the apple tree's earnings.
const FRUITS_PER_HARVEST : int = 30
## Seconds from watering to reaching the next stage.
const GROWTH_SECONDS : float = 20.0
## Seconds between apples while the player is nearby.
const FRUIT_INTERVAL : float = 10.0
## How close the player must stand for the tree to release an apple (pixels).
const PLAYER_RANGE : float = 120.0

@onready var sprite : AnimatedSprite2D = $AnimatedSprite2D

var current_stage   : int = 0
var is_fully_grown  : bool = false
var is_watered      : bool = false
var watered_at      : float = 0.0
var fruits_remaining : int = 0

var seed_type  : String = "apple_seed"
var leaf_value : int = 1   # overwritten from seed_types; lowest value as a safe default

var fruit_timer  : Timer
var growth_timer : Timer

var _player : Node2D = null


func _ready() -> void:
	# The scene ships with a Timer called "LeafTimer"; reuse it if present.
	fruit_timer = get_node_or_null("LeafTimer")
	if fruit_timer == null:
		fruit_timer = Timer.new()
		fruit_timer.name = "LeafTimer"
		add_child(fruit_timer)
	fruit_timer.wait_time = FRUIT_INTERVAL
	fruit_timer.one_shot = false
	fruit_timer.autostart = false
	fruit_timer.timeout.connect(_on_fruit_timer_timeout)

	growth_timer = Timer.new()
	growth_timer.name = "GrowthTimer"
	growth_timer.one_shot = true
	add_child(growth_timer)
	growth_timer.timeout.connect(_on_growth_timer_timeout)

	_play_stage()

	# Water-drop bubble that appears above the tree while it's thirsty.
	add_child(WaterIndicator.new())


## True while the tree is waiting for water: still growing and not
## watered, or picked clean with no fruit left to drop.
func needs_water() -> bool:
	if is_fully_grown:
		return fruits_remaining <= 0 and fruit_timer.is_stopped()
	return not is_watered


# ---------------- Watering / growth ----------------

func water_tree() -> void:
	if is_fully_grown:
		# Ripe already — refill the harvest rather than wasting the water.
		if fruits_remaining <= 0:
			fruits_remaining = FRUITS_PER_HARVEST
		_start_producing()
		print("Apple tree watered — bearing fruit again.")
		return

	if is_watered:
		print("Apple tree already watered!")
		return

	is_watered = true
	watered_at = Time.get_unix_time_from_system()
	growth_timer.start(GROWTH_SECONDS)
	print("Apple tree watered. Growing in ", GROWTH_SECONDS, " seconds.")


func _on_growth_timer_timeout() -> void:
	if is_watered:
		grow()
		is_watered = false


func grow() -> void:
	if is_fully_grown:
		return

	current_stage += 1
	if current_stage >= RIPE_STAGE:
		current_stage = RIPE_STAGE
		is_fully_grown = true

	_play_stage()

	if is_fully_grown:
		# Reaching stage_4 starts the harvest straight away — the player
		# already paid for it with the watering that got it here.
		fruits_remaining = FRUITS_PER_HARVEST
		_start_producing()
		print("Apple tree is ripe! Stand near it to collect apples.")


func _play_stage() -> void:
	if sprite != null:
		sprite.play("stage_%d" % current_stage)


# ---------------- Fruit production ----------------

func _start_producing() -> void:
	if is_fully_grown and fruits_remaining > 0 and fruit_timer.is_stopped():
		fruit_timer.start()


func _on_fruit_timer_timeout() -> void:
	if not is_fully_grown or fruits_remaining <= 0:
		fruit_timer.stop()
		return

	# Player walked off — pause the harvest instead of wasting an apple.
	if not _player_in_range():
		return

	drop_fruit()


func drop_fruit() -> void:
	if fruits_remaining <= 0:
		return

	var fruit = FruitScene.instantiate()
	get_tree().current_scene.add_child(fruit)
	fruit.global_position = global_position + Vector2(randf_range(-14.0, 14.0), -26.0)
	fruit.leaf_value = leaf_value
	fruit.seed_type = seed_type
	if fruit.has_method("set_target"):
		fruit.set_target(_get_player())

	fruits_remaining -= 1
	if fruits_remaining <= 0:
		_finish_harvest()


## Harvest done: back to stage_3, waiting to be watered again.
func _finish_harvest() -> void:
	fruit_timer.stop()
	fruits_remaining = 0
	current_stage = RESET_STAGE
	is_fully_grown = false
	is_watered = false
	watered_at = 0.0
	_play_stage()
	print("Apple tree is picked clean — water it to grow the next harvest.")


# ---------------- Player proximity ----------------

func _get_player() -> Node2D:
	if _player != null and is_instance_valid(_player):
		return _player
	var players := get_tree().get_nodes_in_group("player")
	_player = players[0] if not players.is_empty() else null
	return _player


func _player_in_range() -> bool:
	var p := _get_player()
	if p == null:
		return false
	return global_position.distance_to(p.global_position) <= PLAYER_RANGE


# ---------------- Rewarded ad boost ----------------

func apply_ad_boost() -> void:
	if not is_fully_grown and is_watered and not growth_timer.is_stopped():
		growth_timer.stop()
		grow()
		is_watered = false
		print("Ad boost: apple tree ripened instantly!")
	elif is_fully_grown and fruits_remaining > 0:
		drop_fruit()
		# Only restart the interval if the harvest isn't finished.
		if is_fully_grown and fruits_remaining > 0:
			fruit_timer.stop()
			fruit_timer.start()
		print("Ad boost: instant apple!")
	else:
		print("Ad boost: nothing to speed up — water the apple tree first.")


# ---------------- Save / load ----------------

## Restores a saved tree. The 7th argument is optional so this stays
## call-compatible with Tree.gd's 6-argument set_stage().
func set_stage(
	stage: int,
	fully_grown: bool,
	watered: bool,
	watered_at_value: float = 0.0,
	seed_type_value: String = "apple_seed",
	leaf_value_value: int = 1,
	fruits_left: int = -1
) -> void:
	current_stage = clampi(stage, 0, RIPE_STAGE)
	is_fully_grown = fully_grown
	is_watered = watered
	watered_at = watered_at_value
	seed_type = seed_type_value
	leaf_value = leaf_value_value

	if fruits_left >= 0:
		fruits_remaining = fruits_left
	elif fully_grown:
		# Older saves have no fruit count — assume a full harvest.
		fruits_remaining = FRUITS_PER_HARVEST
	else:
		fruits_remaining = 0

	_play_stage()

	if is_fully_grown:
		if fruits_remaining > 0:
			_start_producing()
		else:
			_finish_harvest()
	elif is_watered:
		# Resume the growth timer from where it actually was.
		var elapsed := Time.get_unix_time_from_system() - watered_at
		var remaining := GROWTH_SECONDS - elapsed
		if remaining <= 0.0:
			grow()
			is_watered = false
		else:
			growth_timer.start(remaining)
