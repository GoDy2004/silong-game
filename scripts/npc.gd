extends Node2D

# Attach this script to an NPC node that has a child Area2D named "DetectionZone"
# with a CollisionShape2D large enough to cover the interaction range.
# The Area2D should have collision layer set to detect the player's physics body.

@onready var detection_zone : Area2D = $DetectionZone

func _ready() -> void:
	detection_zone.body_entered.connect(_on_body_entered)
	detection_zone.body_exited.connect(_on_body_exited)

func _on_body_entered(body):
	print("ENTERED:", body.name)

	if body.is_in_group("player"):
		print("PLAYER DETECTED")
		body.set_near_npc(true)

func _on_body_exited(body: Node) -> void:
	if body.is_in_group("player"):
		body.set_near_npc(false)


func _on_sponsor_button_pressed() -> void:
	pass # Replace with function body.
