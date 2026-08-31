extends Node2D

const LeafScene = preload("res://scenes/leaf.tscn")
const MAX_STAGE : int = 5

@onready var sprite : AnimatedSprite2D = $AnimatedSprite2D
@onready var leaf_timer : Timer = $LeafTimer

var current_stage : int = 0
var is_fully_grown : bool = false
var is_watered : bool = false
var watered_at : float = 0.0  # Unix timestamp — when growth-phase watering happened

# Tracks whether the tree has been watered in the last 60 seconds
var water_decay_timer : Timer
var growth_timer : Timer

var seed_type : String = "starter_seed"
var leaf_value : int = 5

func _ready() -> void:
	sprite.play("stage_0")

	leaf_timer.wait_time = 3.0
	leaf_timer.autostart = false
	leaf_timer.one_shot = false
	leaf_timer.timeout.connect(_on_leaf_timer_timeout)

	# Growth timer (5 seconds per stage as you had it)
	growth_timer = Timer.new()
	growth_timer.wait_time = 60.0
	growth_timer.one_shot = true
	add_child(growth_timer)
	growth_timer.timeout.connect(_on_growth_timer_timeout)

	# Water decay timer: after 60 seconds without watering, leaves stop dropping
	water_decay_timer = Timer.new()
	water_decay_timer.wait_time = 60.0
	water_decay_timer.one_shot = true
	add_child(water_decay_timer)
	water_decay_timer.timeout.connect(_on_water_decay_timeout)

## Restores a tree to a saved stage instantly (used when loading progress).
func set_stage(stage: int, fully_grown: bool, watered: bool, watered_at_value: float = 0.0, seed_type_value: String = "starter_seed", leaf_value_value: int = 5) -> void:
	current_stage = clampi(stage, 0, MAX_STAGE - 1)
	is_fully_grown = fully_grown
	is_watered = watered
	watered_at = watered_at_value
	seed_type = seed_type_value
	leaf_value = leaf_value_value
	sprite.play("stage_" + str(current_stage))	

	if is_fully_grown and watered:
		start_dropping_leaves()
		water_decay_timer.start()
	elif not is_fully_grown and watered:
		# NEW: resume the growth timer from where it actually was
		var elapsed = Time.get_unix_time_from_system() - watered_at
		var remaining = growth_timer.wait_time - elapsed
		if remaining <= 0.0:
			# Enough time passed while the player was away — it should have grown already
			grow()
			is_watered = false
		else:
			growth_timer.start(remaining)

func water_tree() -> void:
	if is_fully_grown:
		is_watered = true
		water_decay_timer.stop()
		water_decay_timer.start()
		if leaf_timer.is_stopped():
			leaf_timer.start()
		print("Tree re-watered! Leaves will drop for 60 more seconds.")
		return
	if is_watered:
		print("Tree already watered!")
		return
	is_watered = true
	watered_at = Time.get_unix_time_from_system()   # NEW
	growth_timer.start()
	print("Tree watered. Growing in ", growth_timer.wait_time, " seconds.")

func _on_growth_timer_timeout() -> void:
	if is_watered:
		grow()
		is_watered = false

## Called by the player after a rewarded ad, to instantly skip whatever
## this tree is currently waiting on.
func apply_ad_boost() -> void:
	if not is_fully_grown and is_watered and not growth_timer.is_stopped():
		# Currently growing: finish it right now instead of waiting.
		growth_timer.stop()
		grow()
		is_watered = false
		print("Ad boost: tree finished growing instantly!")
	elif is_fully_grown and is_watered:
		# Fully grown and watered: drop a leaf right now, keep the normal
		# drop timer running afterwards.
		drop_leaf()
		leaf_timer.stop()
		leaf_timer.start()
		print("Ad boost: instant leaf drop!")
	else:
		print("Ad boost: nothing to speed up on this tree right now (water it first).")

func grow() -> void:
	if is_fully_grown:
		return

	current_stage += 1

	if current_stage >= MAX_STAGE - 1:
		current_stage = MAX_STAGE - 1
		is_fully_grown = true

	sprite.play("stage_" + str(current_stage))
	print("Tree grew to stage: ", current_stage)

	if is_fully_grown:
		print("Tree fully grown! Water it to start leaf drops.")

func start_dropping_leaves() -> void:
	if leaf_timer.is_stopped():
		leaf_timer.start()

func stop_dropping_leaves() -> void:
	leaf_timer.stop()

func _on_water_decay_timeout() -> void:
	# 60 seconds passed without watering — stop leaf drops
	leaf_timer.stop()
	is_watered = false
	print("Tree dried out! Water it again to resume leaf drops.")

func _on_leaf_timer_timeout() -> void:
	drop_leaf()

func drop_leaf() -> void:
	var leaf = LeafScene.instantiate()
	get_tree().current_scene.add_child(leaf)
	leaf.global_position = global_position + Vector2(
		randf_range(-20.0, 20.0),
		-30.0
	)
	leaf.leaf_value = leaf_value
	leaf.seed_type = seed_type
