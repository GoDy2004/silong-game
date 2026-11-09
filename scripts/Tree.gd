extends Node2D

# ============================================================
# SILONG — TREE (leaf-dropping trees)
#
# Used by tree.tscn (starter/narra) and tropicalAlmondTree.tscn.
# Apple trees use AppleTree.gd instead, which has a harvest cycle.
#
# Changes from the previous version:
#   * Drops the LEAF SCENE that matches its seed type, so a tropical
#     almond tree drops tropical almond leaves rather than starter ones.
#   * Reads its stage count from the AnimatedSprite2D instead of assuming
#     5, so a tree scene with fewer stages still works.
#   * Creates its own LeafTimer if the scene doesn't provide one.
# ============================================================

const DefaultLeafScene = preload("res://scenes/leaf.tscn")

## Which leaf scene each tree drops. Anything not listed falls back to
## the default leaf.tscn.
const LEAF_SCENES := {
	"starter_seed":         preload("res://scenes/leaf.tscn"),
	"narra_seed":           preload("res://scenes/leaf.tscn"),
	"tropical_almond_seed": preload("res://scenes/tropicalAlmondLeaf.tscn"),
}

# ---- ECONOMY TUNING -----------------------------------------------
# These three numbers decide how fast a player earns, and therefore how
# long a real sapling takes to fund. Changing them changes the whole
# game's pace, so the reasoning is written down here.
#
#   A watered tree produces  WATER_DECAY_SECONDS / LEAF_INTERVAL  leaves
#   before it dries out:  300 / 10 = 30 leaves per watering.
#
# WHY 10 SECONDS AND NOT LESS
#
# What a player earns per minute has to stay put — it is what decides how
# long a real PHP 25 sapling takes to fund. So doubling the drop rate
# means halving what a leaf is worth, and leaf_value is an integer number
# of coins in seed_types:
#
#     narra earns 6 coins/min.  At 1 coin a leaf that is 6 leaves/min,
#     which is one leaf every 10 seconds. There is no way to go faster
#     without either paying out more per minute or paying fractions of a
#     coin per leaf.
#
# So 10s is the floor, not a preference. Going to 5s would double every
# player's earnings and halve the time to a sapling, which is a funding
# decision rather than a feel one — see WEEK3_LEAF_RATE.md.
#
# (The original 3s / 60s gave 20 leaves in a single minute, which was
# more than a player could physically walk around and collect. The limit
# then was running speed, which is invisible and frustrating.)
#
# Seconds per growth stage. Five stages = 100 seconds to maturity.
const GROWTH_SECONDS : float = 20.0
## Seconds between leaves on a grown, watered tree.
## Paired with leaf_value in seed_types — halving one means doubling the
## other, or the economy moves. See the note above.
const LEAF_INTERVAL : float = 10.0
## Seconds a fully grown tree keeps dropping leaves before it dries out.
const WATER_DECAY_SECONDS : float = 300.0
## Seconds a freshly watered, fully grown tree waits before its FIRST leaf.
##
## ECONOMY-NEUTRAL BY CONSTRUCTION. Before this existed, watering started
## leaf_timer and the first leaf fell one LEAF_INTERVAL later, so there
## was already a ten second wait — it was just invisible. The warm-up
## replaces that first interval rather than adding to it: the warm-up
## ends by dropping a leaf AND starting leaf_timer, so leaves still fall
## at t=10, 20, 30 ... and a watering still yields
## WATER_DECAY_SECONDS / LEAF_INTERVAL = 30 leaves.
##
## RAISING THIS COSTS LEAVES. At 20.0 the first leaf lands at t=20 and
## the player gets 29 per watering instead of 30, which moves coins per
## minute and therefore how long a PHP 25 sapling takes to fund. Keep it
## equal to LEAF_INTERVAL unless you mean to change the economy.
const WARMUP_SECONDS : float = LEAF_INTERVAL

@onready var sprite : AnimatedSprite2D = $AnimatedSprite2D

var leaf_timer : Timer
var growth_timer : Timer
var water_decay_timer : Timer
var warmup_timer : Timer

## True while a watered, fully grown tree is counting down to its first
## leaf. This is one of the two waits a rewarded ad can skip.
var is_warming_up : bool = false

## Number of stage_N animations this tree actually has. Detected at
## runtime so trees with different art still grow correctly.
var max_stage : int = 5

var current_stage : int = 0
var is_fully_grown : bool = false
var is_watered : bool = false
var watered_at : float = 0.0   # Unix timestamp of growth-phase watering

var seed_type : String = "starter_seed"
var leaf_value : int = 1   # overwritten from seed_types; lowest value as a safe default


func _ready() -> void:
	max_stage = _detect_max_stage()
	_play_stage()

	# Reuse the scene's LeafTimer if it has one, otherwise make our own.
	leaf_timer = get_node_or_null("LeafTimer")
	if leaf_timer == null:
		leaf_timer = Timer.new()
		leaf_timer.name = "LeafTimer"
		add_child(leaf_timer)
	leaf_timer.wait_time = LEAF_INTERVAL
	leaf_timer.autostart = false
	leaf_timer.one_shot = false
	leaf_timer.timeout.connect(_on_leaf_timer_timeout)

	growth_timer = Timer.new()
	growth_timer.name = "GrowthTimer"
	growth_timer.wait_time = GROWTH_SECONDS
	growth_timer.one_shot = true
	add_child(growth_timer)
	growth_timer.timeout.connect(_on_growth_timer_timeout)

	water_decay_timer = Timer.new()
	water_decay_timer.name = "WaterDecayTimer"
	water_decay_timer.wait_time = WATER_DECAY_SECONDS
	water_decay_timer.one_shot = true
	add_child(water_decay_timer)
	water_decay_timer.timeout.connect(_on_water_decay_timeout)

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


## True while the tree is waiting for water: a sapling ready for its next
## growth stage, or a grown tree that has dried out and stopped dropping
## leaves. Used by the water bubble and the phone reminder.
func needs_water() -> bool:
	return not is_watered


## Counts stage_0, stage_1, ... until one is missing.
func _detect_max_stage() -> int:
	if sprite == null or sprite.sprite_frames == null:
		return 5
	var count := 0
	while sprite.sprite_frames.has_animation("stage_%d" % count):
		count += 1
	if count == 0:
		push_error("SILONG: %s has no stage_0 animation." % name)
		return 5
	return count


func _play_stage() -> void:
	if sprite != null and sprite.sprite_frames != null:
		var anim_name := "stage_%d" % current_stage
		if sprite.sprite_frames.has_animation(anim_name):
			sprite.play(anim_name)


## Restores a tree to a saved stage instantly (used when loading progress).
func set_stage(
	stage: int,
	fully_grown: bool,
	watered: bool,
	watered_at_value: float = 0.0,
	seed_type_value: String = "starter_seed",
	leaf_value_value: int = 1
) -> void:
	current_stage = clampi(stage, 0, max_stage - 1)
	# THE STAGE IS THE SOURCE OF TRUTH, not the saved flag.
	#
	# grow() always sets both together, but a save written by an older
	# build — or any path that set the stage without the flag — can hold
	# stage 4 with fully_grown = false. The tree then looks full-size on
	# screen while the code still thinks it is a sapling, so watering it
	# starts a growth countdown and the badge reads "Growing" above a tree
	# that plainly is not. Deriving the flag here heals those saves on
	# load instead of leaving them wrong forever.
	is_fully_grown = fully_grown or current_stage >= max_stage - 1
	is_watered = watered
	watered_at = watered_at_value
	seed_type = seed_type_value
	leaf_value = leaf_value_value
	_play_stage()

	if is_fully_grown and watered:
		start_dropping_leaves()
		water_decay_timer.start()
	elif not is_fully_grown and watered:
		# Resume the growth timer from where it actually was.
		var elapsed := Time.get_unix_time_from_system() - watered_at
		var remaining := GROWTH_SECONDS - elapsed
		if remaining <= 0.0:
			grow()
			is_watered = false
		else:
			growth_timer.start(remaining)


func water_tree() -> void:
	# Cheap safety net: a tree sitting on the last stage is fully grown,
	# whatever the flag says. Without this it would start a growth timer
	# it can never finish usefully.
	if current_stage >= max_stage - 1:
		is_fully_grown = true

	if is_fully_grown:
		is_watered = true
		water_decay_timer.stop()
		water_decay_timer.start()
		_begin_warmup()
		print("Tree re-watered! First leaf in %d s, then dropping for %d s."
			% [int(WARMUP_SECONDS), int(WATER_DECAY_SECONDS)])
		return

	if is_watered:
		print("Tree already watered!")
		return

	is_watered = true
	watered_at = Time.get_unix_time_from_system()
	growth_timer.start(GROWTH_SECONDS)
	print("Tree watered. Growing in ", GROWTH_SECONDS, " seconds.")


func _on_growth_timer_timeout() -> void:
	if is_watered:
		grow()
		is_watered = false


## Starts the wait before the first leaf. Does nothing if the tree is
## already producing, so re-watering mid-cycle tops up the decay timer
## without interrupting the leaves that are already falling.
func _begin_warmup() -> void:
	if not leaf_timer.is_stopped():
		return
	is_warming_up = true
	warmup_timer.start(WARMUP_SECONDS)


## End of the wait: drop the leaf that the first leaf_timer tick used to
## produce, then let the timer take over from there. Doing both keeps the
## leaves-per-watering count exactly where it was.
func _on_warmup_timeout() -> void:
	is_warming_up = false
	if not is_watered or not is_fully_grown:
		return
	drop_leaf()
	leaf_timer.start()


# =====================================================
# WAITING TIME — what a rewarded ad can skip
#
# An ad SKIPS A WAIT. It never produces a leaf or a coin on its own.
# There are exactly two waits in a tree's life:
#
#   1. GROWING   — watered sapling counting down to its next stage.
#   2. WARM-UP   — watered mature tree counting down to its first leaf.
#
# The previous version also had the ad drop a leaf instantly on a mature
# tree, which is not a time skip at all — it is free income, and it made
# an ad worth coins. That branch is gone.
# =====================================================

## True when this tree is counting down something an ad could skip.
## player.gd checks this BEFORE playing an ad, so no watch is spent on a
## tree with nothing to skip.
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
		return "First leaf"
	if not is_fully_grown and is_watered and not growth_timer.is_stopped():
		return "Growing"
	return ""


## Called by the player after a rewarded ad, to skip whatever this tree
## is waiting on. Returns whether anything was actually skipped — the
## tree can finish its countdown while the ad is playing, and the player
## should not be told "skipped!" when nothing was.
func apply_ad_boost() -> bool:
	if not is_fully_grown and is_watered and not growth_timer.is_stopped():
		growth_timer.stop()
		grow()
		is_watered = false
		print("Ad boost: skipped the growth wait.")
		return true

	if is_warming_up:
		warmup_timer.stop()
		_on_warmup_timeout()      # drops the first leaf and starts the timer
		print("Ad boost: skipped the wait for the first leaf.")
		return true

	print("Ad boost: nothing was waiting on this tree.")
	return false


func grow() -> void:
	if is_fully_grown:
		return

	current_stage += 1
	if current_stage >= max_stage - 1:
		current_stage = max_stage - 1
		is_fully_grown = true

	_play_stage()
	print("Tree grew to stage: ", current_stage)

	if is_fully_grown:
		print("Tree fully grown! Water it to start leaf drops.")


func start_dropping_leaves() -> void:
	if leaf_timer.is_stopped():
		leaf_timer.start()


func stop_dropping_leaves() -> void:
	leaf_timer.stop()


func _on_water_decay_timeout() -> void:
	leaf_timer.stop()
	warmup_timer.stop()
	is_warming_up = false
	is_watered = false
	print("Tree dried out! Water it again to resume leaf drops.")


func _on_leaf_timer_timeout() -> void:
	drop_leaf()


func drop_leaf() -> void:
	var scene : PackedScene = LEAF_SCENES.get(seed_type, DefaultLeafScene)
	if scene == null:
		scene = DefaultLeafScene

	var leaf = scene.instantiate()
	# current_scene is null for a moment while scenes are being swapped,
	# and a leaf timer firing in that window would crash the game. Fall
	# back to this tree's own parent, which is always valid.
	var host: Node = get_tree().current_scene
	if host == null:
		host = get_parent()
	if host == null:
		leaf.queue_free()
		return
	host.add_child(leaf)
	leaf.global_position = global_position + Vector2(
		randf_range(-20.0, 20.0),
		-30.0
	)
	# leaf_value is informational on the client — the NPC sale is priced
	# server-side from seed_types, so a modified client can't overpay itself.
	leaf.leaf_value = leaf_value
	leaf.seed_type = seed_type
