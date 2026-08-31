extends Area2D

var float_speed : float = 25.0
var drift_x : float = 0.0
var lifetime : float = 0.0
var max_lifetime : float = 10.0
var leaf_value : int = 5
var seed_type : String = "starter_seed"

func _ready() -> void:
	drift_x = randf_range(-20.0, 20.0)
	rotation = randf_range(-0.5, 0.5)
	# Connect signal in code to be safe (works even if not connected in scene)
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)

func _physics_process(delta: float) -> void:
	position.y += float_speed * delta
	position.x += drift_x * delta
	rotation += sin(lifetime * 3.0) * 0.02
	lifetime += delta
	if lifetime >= max_lifetime:
		queue_free()

func _on_body_entered(body: Node) -> void:
	if body.is_in_group("player"):
		body.collect_leaf(leaf_value, seed_type)
		queue_free()
