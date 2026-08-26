extends Control

func _ready() -> void:
	print("Scene started")

	# Hide button first
	$Button.hide()

	# Play video
	$VideoStreamPlayer.play()
	print("Playing:", $VideoStreamPlayer.is_playing())

	# Start invisible
	$AnimatedSprite2D.modulate.a = 0.0

	# Play animation
	$AnimatedSprite2D.play("fade")

	# Fade in
	var tween = create_tween()
	tween.tween_property(
		$AnimatedSprite2D,
		"modulate:a",
		1.0,
		3.0
	)

	# Wait until animation finishes
	await $AnimatedSprite2D.animation_finished

	# Show the button
	$Button.show()



func _on_button_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes_intro/LoginPage.tscn")
