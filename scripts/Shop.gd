extends CanvasLayer

# ============================================================
# SILONG SHOP — Buy Coins via GCash
#
# SETUP:
#   Project > Project Settings > Autoload > add this script,
#   name it "Shop". That's it — no scene editing required.
#   It builds its own trigger button and its own panel at runtime.
#
# Player taps the "🛒 Shop" button (top-right, always visible) to open it.
# ============================================================

var _packages: Array = []
var _gcash_info: Dictionary = {}
var _selected_package: Dictionary = {}

var _root_backdrop: ColorRect
var _panel: Panel
var _package_list: VBoxContainer
var _history_list: VBoxContainer
var _amount_input: LineEdit
var _reference_input: LineEdit
var _status_label: Label
var _qr_rect: TextureRect
var _gcash_label: Label
var _submit_button: Button

const PANEL_W := 460
const PANEL_H := 640

func _ready() -> void:
	layer = 20
	_build_panel()

# ---------------- UI construction ----------------


func _build_panel() -> void:
	# Full-screen dimmed backdrop, blocks clicks to the game underneath
	_root_backdrop = ColorRect.new()
	_root_backdrop.color = Color(0, 0, 0, 0.55)
	_root_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_root_backdrop.visible = false
	add_child(_root_backdrop)

	_panel = Panel.new()
	_panel.custom_minimum_size = Vector2(PANEL_W, PANEL_H)
	_panel.size = Vector2(PANEL_W, PANEL_H)
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.position = Vector2(-PANEL_W / 2.0, -PANEL_H / 2.0)
	_root_backdrop.add_child(_panel)

	var scroll := ScrollContainer.new()
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	scroll.offset_left = 12
	scroll.offset_top = 12
	scroll.offset_right = -12
	scroll.offset_bottom = -12
	_panel.add_child(scroll)

	var main_vbox := VBoxContainer.new()
	main_vbox.custom_minimum_size = Vector2(PANEL_W - 24, 0)
	main_vbox.add_theme_constant_override("separation", 10)
	scroll.add_child(main_vbox)

	# Header row: title + close button
	var header := HBoxContainer.new()
	main_vbox.add_child(header)
	var title := Label.new()
	title.text = "Buy Coins"
	title.add_theme_font_size_override("font_size", 22)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close_btn := Button.new()
	close_btn.text = "X"
	close_btn.custom_minimum_size = Vector2(36, 36)
	close_btn.pressed.connect(close_shop)
	header.add_child(close_btn)

	main_vbox.add_child(HSeparator.new())

	# GCash payment info
	_gcash_label = Label.new()
	_gcash_label.text = "Loading payment info..."
	_gcash_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	main_vbox.add_child(_gcash_label)

	_qr_rect = TextureRect.new()
	_qr_rect.custom_minimum_size = Vector2(180, 180)
	_qr_rect.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
	_qr_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_qr_rect.visible = false
	main_vbox.add_child(_qr_rect)

	main_vbox.add_child(HSeparator.new())

	# Package list
	var pkg_title := Label.new()
	pkg_title.text = "1. Choose a coin package"
	pkg_title.add_theme_font_size_override("font_size", 16)
	main_vbox.add_child(pkg_title)

	_package_list = VBoxContainer.new()
	_package_list.add_theme_constant_override("separation", 6)
	main_vbox.add_child(_package_list)

	main_vbox.add_child(HSeparator.new())

	# Submission form
	var form_title := Label.new()
	form_title.text = "2. Submit your payment details"
	form_title.add_theme_font_size_override("font_size", 16)
	main_vbox.add_child(form_title)

	var amount_label := Label.new()
	amount_label.text = "Amount Paid (₱)"
	main_vbox.add_child(amount_label)
	_amount_input = LineEdit.new()
	_amount_input.placeholder_text = "e.g. 100"
	main_vbox.add_child(_amount_input)

	var ref_label := Label.new()
	ref_label.text = "GCash Reference Number"
	main_vbox.add_child(ref_label)
	_reference_input = LineEdit.new()
	_reference_input.placeholder_text = "e.g. 1234567890123"
	main_vbox.add_child(_reference_input)

	_submit_button = Button.new()
	_submit_button.text = "Submit Purchase Request"
	_submit_button.pressed.connect(_on_submit_pressed)
	main_vbox.add_child(_submit_button)

	_status_label = Label.new()
	_status_label.text = ""
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	main_vbox.add_child(_status_label)

	main_vbox.add_child(HSeparator.new())

	# Purchase history
	var history_title := Label.new()
	history_title.text = "My Purchase Requests"
	history_title.add_theme_font_size_override("font_size", 16)
	main_vbox.add_child(history_title)

	_history_list = VBoxContainer.new()
	_history_list.add_theme_constant_override("separation", 4)
	main_vbox.add_child(_history_list)

# ---------------- Open / close ----------------

func open_shop() -> void:
	if not Api.is_logged_in():
		Toast.warn("Log in to buy coins.")
		return
	Sfx.play("click")
	_root_backdrop.visible = true
	_status_label.text = ""
	await _load_packages()
	await _load_history()
	await _refresh_player_balance()   # NEW

func close_shop() -> void:
	_root_backdrop.visible = false

# ---------------- Data loading ----------------

func _load_packages() -> void:
	for c in _package_list.get_children():
		c.queue_free()
	_selected_package = {}

	var res = await Api.get_packages()
	if not res.get("ok", false):
		_gcash_label.text = "Could not load packages: " + res.get("error", "unknown error")
		Toast.error("Could not load coin packages. Check your connection.")
		return

	_packages = res.get("packages", [])
	_gcash_info = res.get("gcash", {})

	_gcash_label.text = "Send payment via GCash to:\n%s\n%s\n\nThen fill out the form below with your payment details." % [
		_gcash_info.get("name", ""), _gcash_info.get("number", "")
	]

	_try_load_qr(_gcash_info.get("qr_url", ""))

	if _packages.is_empty():
		var empty_label := Label.new()
		empty_label.text = "No coin packages available right now."
		_package_list.add_child(empty_label)
		return

	for pkg in _packages:
		var row := Button.new()
		row.toggle_mode = true
		row.button_group = _get_package_button_group()
		row.text = "%s — %s coins — ₱%s" % [pkg.get("package_name", ""), str(pkg.get("coin_amount", 0)), str(pkg.get("price", 0))]
		row.pressed.connect(_on_package_selected.bind(pkg))
		_package_list.add_child(row)

var _package_button_group: ButtonGroup

func _get_package_button_group() -> ButtonGroup:
	if _package_button_group == null:
		_package_button_group = ButtonGroup.new()
	return _package_button_group

func _on_package_selected(pkg: Dictionary) -> void:
	_selected_package = pkg
	_amount_input.text = str(pkg.get("price", ""))
	_status_label.text = "Selected: %s" % pkg.get("package_name", "")

func _try_load_qr(qr_url: String) -> void:
	_qr_rect.visible = false
	if qr_url == "":
		return
	var full_url = qr_url
	if not qr_url.begins_with("http"):
		full_url = Api.SERVER_ROOT + qr_url

	var http := HTTPRequest.new()
	add_child(http)
	var err := http.request(full_url)
	if err != OK:
		http.queue_free()
		return
	var result = await http.request_completed
	http.queue_free()

	var response_code: int = result[1]
	var body: PackedByteArray = result[3]
	if response_code != 200:
		return

	var image := Image.new()
	var load_err := image.load_png_from_buffer(body)
	if load_err != OK:
		load_err = image.load_jpg_from_buffer(body)
	if load_err != OK:
		return

	var tex := ImageTexture.create_from_image(image)
	_qr_rect.texture = tex
	_qr_rect.visible = true

func _load_history() -> void:
	for c in _history_list.get_children():
		c.queue_free()

	var res = await Api.get_purchase_status()
	var items: Array = res.get("items", [])
	if items.is_empty():
		var lbl := Label.new()
		lbl.text = "No purchase requests yet."
		_history_list.add_child(lbl)
		return

	for purchase in items:
		var row := Label.new()
		var status: String = str(purchase.get("status", "pending"))
		var color := Color.WHITE
		match status:
			"approved":
				color = Color(0.3, 0.85, 0.3)
			"rejected":
				color = Color(0.9, 0.3, 0.3)
			_:
				color = Color(0.9, 0.75, 0.2)
		row.text = "%s | %s coins | ₱%s | %s" % [
			purchase.get("package_name", ""),
			str(purchase.get("coin_amount", "")),
			str(purchase.get("amount_paid", "")),
			status.capitalize()
		]
		row.add_theme_color_override("font_color", color)
		row.autowrap_mode = TextServer.AUTOWRAP_WORD
		_history_list.add_child(row)

# ---------------- Submission ----------------

func _on_submit_pressed() -> void:
	if _selected_package.is_empty():
		_status_label.text = "Please select a coin package first."
		Toast.warn("Choose a coin package first.")
		return

	var amount_text = _amount_input.text.strip_edges()
	var reference_text = _reference_input.text.strip_edges()

	if amount_text == "" or not amount_text.is_valid_float():
		_status_label.text = "Enter a valid amount paid."
		Toast.warn("Enter the amount you paid.")
		return
	if reference_text == "":
		_status_label.text = "Enter your GCash reference number."
		Toast.warn("Enter your GCash reference number.")
		return


	_submit_button.disabled = true
	_status_label.text = "Submitting..."

	var res = await Api.submit_purchase(int(_selected_package.get("package_id")), float(amount_text), reference_text)

	_submit_button.disabled = false

	if res.get("ok", false):
		Sfx.play("buy")
		_status_label.text = "Submitted! Awaiting admin verification."
		_reference_input.text = ""
		Toast.success("Purchase submitted! Your coins arrive once an admin verifies the payment.")
		await _load_history()
		await _refresh_player_balance()
	else:
		var msg := String(res.get("error", "unknown error"))
		_status_label.text = "Failed: " + msg
		Toast.error(msg)
		
		
func _refresh_player_balance() -> void:
	var res = await Api.load_progress()
	if res.get("ok", false):
		var players = get_tree().get_nodes_in_group("player")
		if not players.is_empty():
			players[0].refresh_coin_balance(res.get("coin_balance", 0))
