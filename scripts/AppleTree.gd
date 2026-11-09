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
## Seconds a freshly watered, ripe tree waits before its FIRST apple.
## Mirrors Tree.gd's WARMUP_SECONDS and is economy-neutral for the same
## reason: the warm-up ends by dropping a fruit AND starting the timer,
## so it replaces the first interval instead of adding to it. The harvest
## is still FRUITS_PER_HARVEST apples.
const WARMUP_SECONDS : float = FRUIT_INTERVAL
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
var warmup_timer : Timer

## True while a watered, ripe tree counts down to its first apple.
var is_warming_up : bool = false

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

	warmup_timer = Timer.new()
	warmup_timer.name = "WarmupTimer"
	warmup_timer.wait_time = WARMUP_SECONDS
	warmup_timer.one_shot = true
	add_child(warmup_timer)
	warmup_timer.timeout.connect(_on_warmup_timeout)

	# Water-drop bubble that appears above the tree while it's thirsty.
	_add_indicator("res://scripts/WaterIndicator.gd")
	# Countdown badge that appears while the tree is waiting on a timer.
	_add_indicator("res://scripts/WaitingIndicator.gd")


## Adds an optional visual indicator above the tree.
##
## Deliberately uses load() with a path instead of the class_name global
## (WaterIndicator.new()). A class_name is resolved when this script is
## PARSED, so if the indicator script is missing from the project — or
## has a parse error of its own, which stops its class_name registering —
## the tree script fails to parse too and the tree stops working
## entirely. A decorative bubble must never be able to do that.
##
## With load(), a missing indicator means no bubble and a warning in the
## log. The tree carries on.
func _add_indicator(path: String) -> void:
	if not ResourceLoader.exists(path):
		push_warning("SILONG: indicator script not found, skipping: %s" % path)
		return
	var scr := load(path)
	if scr == null:
		push_warning("SILONG: indicator script failed to load: %s" % path)
		return
	var node = scr.new()
	if node != null:
		add_child(node)


## True while the tree is waiting for water: still growing and not
## watered, or picked clean with no fruit left to drop.
func needs_water() -> bool:
	if is_fully_grown:
		return fruits_remaining <= 0 and fruit_timer.is_stopped()
	return not is_watered


# ---------------- Watering / growth ----------------

func water_tree() -> void:
	# Safety net, as in Tree.water_tree().
	if current_stage >= RIPE_STAGE:
		is_fully_grown = true

	if is_fully_grown:
		# Ripe already — refill the harvest rather than wasting the water.
		if fruits_remaining <= 0:
			fruits_remaining = FRUITS_PER_HARVEST
		_begin_warmup()
		print("Apple tree watered — first apple in %d s." % int(WARMUP_SECONDS))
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


## Starts the wait before the first apple of a newly watered harvest.
## Skipped when the tree is already dropping fruit.
func _begin_warmup() -> void:
	if not fruit_timer.is_stopped():
		return
	is_warming_up = true
	warmup_timer.start(WARMUP_SECONDS)


## End of the wait: release the apple the first timer tick would have
## produced, then hand over to the timer. Keeps the harvest count intact.
##
## Unlike leaves, an apple only drops when the player is standing nearby
## (see _on_fruit_timer_timeout). The same rule applies here, otherwise
## an ad watched from across the farm would waste one of the harvest.
func _on_warmup_timeout() -> void:
	is_warming_up = false
	if not is_fully_grown or fruits_remaining <= 0:
		return
	if _player_in_range():
		drop_fruit()
	_start_producing()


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
	# See the note in Tree.drop_leaf(): current_scene is briefly null
	# during a scene change, and a timer firing then would crash.
	var host: Node = get_tree().current_scene
	if host == null:
		host = get_parent()
	if host == null:
		fruit.queue_free()
		return
	host.add_child(fruit)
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
	warmup_timer.stop()
	is_warming_up = false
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

# An ad SKIPS A WAIT and never produces fruit on its own. The two waits
# are the growth countdown and the warm-up before the first apple. The
# old "instant apple" branch was free income rather than a time skip, and
# it is gone.

## True when this tree is counting down something an ad could skip.
func is_waiting_for_time() -> bool:
	if is_warming_up:
		return true
	return not is_fully_grown and is_watered and not growth_timer.is_stopped()


## Seconds left on whatever this tree is waiting for, 0.0 when idle.
func waiting_seconds_left() -> float:
	if is_warming_up:
		return warmup_timer.time_left
	if not is_fully_grown and is_watered and not growth_timer.is_stopped():
		return growth_timer.time_left
	return 0.0


## Short phrase for the countdown badge above the tree.
func waiting_label() -> String:
	if is_warming_up:
		return "First apple"
	if not is_fully_grown and is_watered and not growth_timer.is_stopped():
		return "Growing"
	return ""


## Skips whatever this tree is waiting on. Returns whether anything was
## actually skipped, so the player is not told "skipped!" when the
## countdown had already finished while the ad played.
func apply_ad_boost() -> bool:
	if not is_fully_grown and is_watered and not growth_timer.is_stopped():
		growth_timer.stop()
		grow()
		is_watered = false
		print("Ad boost: skipped the growth wait.")
		return true

	if is_warming_up:
		warmup_timer.stop()
		_on_warmup_timeout()
		print("Ad boost: skipped the wait for the first apple.")
		return true

	print("Ad boost: nothing was waiting on this apple tree.")
	return false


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
	# The stage is the source of truth — see the note in Tree.set_stage().
	# A tree saved on RIPE_STAGE is ripe whatever the flag says, and
	# without this it would show "Growing" above a tree already bearing
	# fruit. Note RESET_STAGE (picked clean) is deliberately NOT ripe.
	is_fully_grown = fully_grown or current_stage >= RIPE_STAGE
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
