extends Node2D

@onready var status_label: Label = $Panel/StatusLabel
@onready var email_edit: LineEdit = $Panel/Email
@onready var age_edit: LineEdit = $Panel/Age
@onready var gender_option: OptionButton = $Panel/Gender


func _ready() -> void:
	email_edit.placeholder_text = "(Optional)"
	age_edit.placeholder_text = "(Optional)"

	for edit in [email_edit, age_edit]:
		edit.add_theme_color_override("font_placeholder_color", Color(0.6, 0.6, 0.6))

	# Gender dropdown
	gender_option.clear()
	gender_option.add_item("(Optional)")  # index 0 = placeholder
	gender_option.add_item("Male")               # index 1
	gender_option.add_item("Female")             # index 2
	gender_option.set_item_disabled(0, true)     # can't be picked from the list
	gender_option.selected = 0


func _get_gender() -> String:
	# Index 0 is the placeholder, so no real choice was made
	if gender_option.selected <= 0:
		return ""
	return gender_option.get_item_text(gender_option.selected)


func _on_btn_sign_in_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes_intro/LoginPage.tscn")


func _on_btn_register_pressed() -> void:
	var username = $Panel/Username.text
	var password = $Panel/Password.text
	var email = email_edit.text.strip_edges()
	var age = age_edit.text.strip_edges()
	var gender = _get_gender()

	status_label.modulate = Color(0.85, 0.2, 0.2)

	if username.strip_edges() == "" or password.strip_edges() == "":
		status_label.text = "Username and password are required."
		return
	if password.length() < 6:
		status_label.text = "Password must be at least 6 characters."
		return

	UserData.username = username
	UserData.password = password
	UserData.email = email
	UserData.gender = gender
	UserData.age = age

	status_label.text = "Creating account..."
	status_label.modulate = Color(1, 1, 1)
	$Panel/btn_register.disabled = true
	var res = await Api.register(username, password, email, age, gender)
	$Panel/btn_register.disabled = false

	if res.get("ok", false):
		status_label.modulate = Color(0.3, 0.8, 0.3)
		status_label.text = "Account created!"
		get_tree().change_scene_to_file("res://scenes/game.tscn")
	else:
		status_label.modulate = Color(0.85, 0.2, 0.2)
		status_label.text = res.get("error", "Could not create account")
