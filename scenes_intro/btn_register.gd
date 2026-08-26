extends Button

var username: String = ""
var password: String = ""
var email: String = ""
var gender: String = ""
var age: String = ""

var created = false

func _on_button_down() -> void:
	if !created:
		username = $Username.text
		password = $Password.text.sha256_buffer().hex_encode()
		email = $Email.text
		gender = $Gender.text
		age = $Age.text

		created = true
		print("OKIEEEEEEEEEE")


func btn_register_on_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes_intro/Register.tscn")


func _on_btn_sign_in_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes_intro/LoginPage.tscn")
