extends Node2D

@onready var status_label: Label = $Panel/StatusLabel


func _on_btn_register_pressed():
	get_tree().change_scene_to_file("res://scenes_intro/Register.tscn")


func _on_btn_login_pressed() -> void:
	var username = $Panel/Username.text
	var password = $Panel/Password.text

	status_label.modulate = Color(0.85, 0.2, 0.2)

	if username.strip_edges() == "" or password.strip_edges() == "":
		status_label.text = "Please enter a username and password."
		return

	status_label.text = "Signing in..."
	status_label.modulate = Color(1, 1, 1)
	$Panel/btn_login.disabled = true
	var res = await Api.login(username, password)
	$Panel/btn_login.disabled = false

	if res.get("ok", false):
		status_label.modulate = Color(0.3, 0.8, 0.3)
		status_label.text = "Login successful!"
		get_tree().change_scene_to_file("res://scenes/game.tscn")
	else:
		status_label.modulate = Color(0.85, 0.2, 0.2)
		status_label.text = res.get("error", "Invalid username or password")
