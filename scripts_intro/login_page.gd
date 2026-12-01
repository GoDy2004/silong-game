extends Node2D

@onready var status_label: Label = $Panel/StatusLabel

var _forgot: Control


func _ready() -> void:
	# "Forgot password?" sits under the password box, right-aligned.
	var link := LinkButton.new()
	link.text = "Forgot password?"
	link.underline = LinkButton.UNDERLINE_MODE_ON_HOVER
	link.add_theme_font_size_override("font_size", 15)
	link.add_theme_color_override("font_color", Color(0.10, 0.27, 0.13))
	link.add_theme_color_override("font_hover_color", Color(0.02, 0.15, 0.05))
	link.add_theme_color_override("font_pressed_color", Color(0.02, 0.15, 0.05))
	link.position = Vector2(935, 411)
	link.pressed.connect(_on_forgot_pressed)
	$Panel.add_child(link)

	# The reset screen covers the whole window, above the login panel.
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	_forgot = preload("res://scenes_intro/ForgotPassword.tscn").instantiate()
	_forgot.on_done = _on_password_reset
	layer.add_child(_forgot)


func _on_forgot_pressed() -> void:
	_forgot.open($Panel/Username.text.strip_edges())


func _on_password_reset(identifier: String) -> void:
	# Pre-fill the username box (unless they reset by email) so the player
	# only has to type the new password.
	if not identifier.contains("@"):
		$Panel/Username.text = identifier
	$Panel/Password.text = ""
	$Panel/Password.grab_focus()
	status_label.modulate = Color(0.3, 0.8, 0.3)
	status_label.text = "Password updated. Log in with your new password."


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
