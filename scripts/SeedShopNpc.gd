extends Node2D

# Same detection-zone pattern as npc.gd (the leaf-selling merchant), but
# opens/closes the Seed Shop panel instead of the sell prompt. Kept as a
# separate script rather than reusing npc.gd so the two NPCs' behavior
# can't accidentally interfere with each other.

@onready var detection_zone : Area2D = $DetectionZone

func _ready() -> void:
	detection_zone.body_entered.connect(_on_body_entered)
	detection_zone.body_exited.connect(_on_body_exited)

func _on_body_entered(body: Node) -> void:
	if body.is_in_group("player"):
		get_node("/root/Game/CanvasLayer").open_seed_shop()

func _on_body_exited(body: Node) -> void:
	if body.is_in_group("player"):
		get_node("/root/Game/CanvasLayer").close_seed_shop()
