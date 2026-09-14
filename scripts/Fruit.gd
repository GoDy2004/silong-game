extends Area2D

# ============================================================
# SILONG — FRUIT (apple)
#
# Attach to the root of res://scenes/appleFruit.tscn.
# The root MUST be an Area2D with a CollisionShape2D child, same as
# leaf.tscn — easiest route is to duplicate leaf.tscn and swap the texture.
#
# Unlike Leaf.gd (which drifts downward and waits to be walked into),
# the fruit pops off the branch and then flies straight at the player,
# so it collects itself as soon as it catches up.
#
# Collection goes through the player's existing collect_leaf(), so the
# apple lands in the same LeafPanel as every other harvest, filed under
# its seed_type ("apple_seed").
# ============================================================

## How fast the fruit can end up travelling toward the player.
@export var max_speed : float = 260.0
## How quickly it winds up to max_speed.
@export var acceleration : float = 320.0
## Distance at which it counts as collected (pixels).
@export var collect_radius : float = 10.0
## Little upward pop as it leaves the branch.
@export var pop_strength : float = 45.0
## Safety net — despawns if it somehow never reaches anyone.
@export var max_lifetime : float = 12.0

# Set by AppleTree.drop_fruit()
var leaf_value : int = 5
var seed_type : String = "apple_seed"

var _target : Node2D = null
var _velocity : Vector2 = Vector2.ZERO
var _speed : float = 0.0
var _lifetime : float = 0.0
var _collected : bool = false


func _ready() -> void:
	rotation = randf_range(-0.3, 0.3)
	# Pop off the branch before the homing kicks in.
	_velocity = Vector2(randf_range(-25.0, 25.0), -pop_strength)

	if _target == null:
		_acquire_target()

	# Backup collection path in case the fruit is walked into head-on.
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)


## Called by AppleTree so the fruit knows who to fly to.
func set_target(node: Node2D) -> void:
	_target = node


func _acquire_target() -> void:
	var players := get_tree().get_nodes_in_group("player")
	if not players.is_empty():
		_target = players[0]


func _physics_process(delta: float) -> void:
	if _collected:
		return

	_lifetime += delta
	if _lifetime >= max_lifetime:
		queue_free()
		return

	if _target == null or not is_instance_valid(_target):
		_acquire_target()

	if _target != null and is_instance_valid(_target):
		var to_player: Vector2 = _target.global_position - global_position
		if to_player.length() <= collect_radius:
			_collect()
			return

		# Accelerate and steer toward the player. The lerp keeps the
		# initial pop visible instead of snapping instantly.
		_speed = minf(_speed + acceleration * delta, max_speed)
		_velocity = _velocity.lerp(to_player.normalized() * _speed, minf(delta * 6.0, 1.0))
	else:
		# Nobody to fly to — just fall gently.
		_velocity.y += 120.0 * delta

	global_position += _velocity * delta
	rotation += delta * 1.5 * signf(_velocity.x)


func _on_body_entered(body: Node) -> void:
	if body.is_in_group("player"):
		_target = body
		_collect()


func _collect() -> void:
	if _collected:
		return
	_collected = true

	if _target != null and is_instance_valid(_target) and _target.has_method("collect_leaf"):
		_target.collect_leaf(leaf_value, seed_type)

	queue_free()
