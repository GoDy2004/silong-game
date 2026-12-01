extends Control

# ============================================================
# SILONG — FORGOT PASSWORD (game)
#
# Opened from "Forgot password?" on the login screen.
#
#   Step 1  The player enters their username or email. The server emails
#           a 6-digit code to the address on the account.
#   Step 2  The player enters the code and a new password.
#
# The layout lives in res://scenes_intro/ForgotPassword.tscn. Open it in
# the editor and restyle anything: colours, fonts, sizes, positions.
#
# FOR WHOEVER IS DESIGNING THE PANEL
#   The nodes this script needs are marked "Access as Unique Name" (the %
#   badge in the Scene dock). You can MOVE them anywhere in the tree, but
#   do not rename or delete them. Step1 and Step2 are shown one at a time.
#
# on_done(username_or_email) is called after a successful reset so the
# login screen can pre-fill the username field.
# ============================================================

const COLOR_MUTED := Color(0.80, 0.88, 0.80)
const COLOR_ERROR := Color(0.95, 0.45, 0.40)
const COLOR_OK := Color(0.50, 0.90, 0.50)

var on_done: Callable

@onready var _close_btn: Button = %CloseButton
@onready var _step1: Control = %Step1
@onready var _step2: Control = %Step2
@onready var _identifier: LineEdit = %IdentifierInput
@onready var _send_btn: Button = %SendButton
@onready var _info: Label = %InfoLabel
@onready var _code: LineEdit = %CodeInput
@onready var _password: LineEdit = %PasswordInput
@onready var _confirm: LineEdit = %ConfirmInput
@onready var _reset_btn: Button = %ResetButton
@onready var _resend_btn: Button = %ResendButton
@onready var _status: Label = %StatusLabel

var _busy := false


func _ready() -> void:
	visible = false
	_close_btn.pressed.connect(close)
	_send_btn.pressed.connect(_on_send_pressed)
	_identifier.text_submitted.connect(func(_t): _on_send_pressed())
	_reset_btn.pressed.connect(_on_reset_pressed)
	_confirm.text_submitted.connect(func(_t): _on_reset_pressed())
	_resend_btn.pressed.connect(_on_send_pressed)


func open(prefill: String = "") -> void:
	_identifier.text = prefill
	_code.text = ""
	_password.text = ""
	_confirm.text = ""
	_show_step(1)
	_set_status("", COLOR_MUTED)
	visible = true
	move_to_front()
	_identifier.grab_focus()


func close() -> void:
	if not _busy:
		visible = false


func _show_step(n: int) -> void:
	_step1.visible = n == 1
	_step2.visible = n == 2


# ---------------- Actions ----------------

func _on_send_pressed() -> void:
	if _busy:
		return
	var who := _identifier.text.strip_edges()
	if who == "":
		_set_status("Enter your username or email.", COLOR_ERROR)
		return

	_set_busy(true)
	_set_status("Sending code...", COLOR_MUTED)
	var res = await Api.forgot_password(who)
	_set_busy(false)

	if res.get("ok", false):
		_info.text = String(res.get("message", "If the account has an email, a code was sent to it."))
		_set_status("", COLOR_MUTED)
		_show_step(2)
		_code.grab_focus()
	else:
		_set_status(String(res.get("error", "Could not send the code. Check your connection.")), COLOR_ERROR)


func _on_reset_pressed() -> void:
	if _busy:
		return
	var code := _code.text.strip_edges()
	if code.length() != 6 or not code.is_valid_int():
		_set_status("Enter the 6-digit code from the email.", COLOR_ERROR)
		return
	if _password.text.length() < 6:
		_set_status("Password must be at least 6 characters.", COLOR_ERROR)
		return
	if _password.text != _confirm.text:
		_set_status("The two passwords do not match.", COLOR_ERROR)
		return

	_set_busy(true)
	_set_status("Saving...", COLOR_MUTED)
	var res = await Api.reset_password(_identifier.text.strip_edges(), code, _password.text)
	_set_busy(false)

	if res.get("ok", false):
		_set_status("Password updated! You can now log in.", COLOR_OK)
		Toast.success("Password updated! Log in with your new password.")
		var who := _identifier.text.strip_edges()
		await get_tree().create_timer(1.2).timeout
		visible = false
		if on_done.is_valid():
			on_done.call(who)
	else:
		_set_status(String(res.get("error", "Could not reset the password.")), COLOR_ERROR)


func _set_busy(b: bool) -> void:
	_busy = b
	_send_btn.disabled = b
	_reset_btn.disabled = b
	_resend_btn.disabled = b


func _set_status(text: String, color: Color) -> void:
	_status.text = text
	_status.add_theme_color_override("font_color", color)
