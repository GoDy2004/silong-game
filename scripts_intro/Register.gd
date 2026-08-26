extends Node2D

@onready var status_label: Label = $Panel/StatusLabel


func _on_btn_sign_in_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes_intro/LoginPage.tscn")


func _on_btn_register_pressed() -> void:
	var username = $Panel/Username.text
	var password = $Panel/Password.text
	var email = $Panel/Email.text

	status_label.modulate = Color(0.85, 0.2, 0.2)

	if username.strip_edges() == "" or password.strip_edges() == "":
		status_label.text = "Username and password are required."
		return
	if password.length() < 6:
		status_label.text = "Password must be at least 6 characters."
		return

	# UserData still keeps gender/age locally if you want to use them elsewhere in the game
	UserData.username = username
	UserData.password = password
	UserData.email = email
	UserData.gender = $Panel/Gender.text
	UserData.age = $Panel/Age.text

	status_label.text = "Creating account..."
	status_label.modulate = Color(1, 1, 1)
	$Panel/btn_register.disabled = true
	var res = await Api.register(username, password, email, UserData.age, UserData.gender)
	$Panel/btn_register.disabled = false

	if res.get("ok", false):
		status_label.modulate = Color(0.3, 0.8, 0.3)
		status_label.text = "Account created!"
		get_tree().change_scene_to_file("res://scenes/game.tscn")
	else:
		status_label.modulate = Color(0.85, 0.2, 0.2)
		status_label.text = res.get("error", "Could not create account")
