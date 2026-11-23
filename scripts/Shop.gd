extends CanvasLayer

# ============================================================
# SILONG SHOP — Buy Coins via GCash
#
# The panel used to be built node by node in this file. It now lives in
# res://scenes/ShopPanel.tscn so it can be opened in the editor and
# designed, and this script only fills it in and reacts to it.
#
# SETUP:
#   Project > Project Settings > Autoload > add this script, name it
#   "Shop". Nothing else changes — ShopPanelTrigger.gd and anything else
#   that calls Shop.open_shop() carries on working.
#
# FOR WHOEVER IS DESIGNING THE PANEL
#   Open res://scenes/ShopPanel.tscn and restyle anything you like:
#   colours, fonts, sizes, backgrounds, where things sit. Two rules:
#
#   1. Do not RENAME or DELETE the nodes listed in NODES below. The
#      script finds them by those names. Moving them around in the tree
#      is fine as long as the path in NODES is updated to match.
#
#   2. PackageRowTemplate and HistoryRowTemplate are hidden on purpose.
#      They are the stencils: the script copies one per coin package and
#      one per past request. Style the template and every row that the
#      game creates from it changes with it. Leave them hidden.
#
#   If a node is missing the game says exactly which path it could not
#   find, in the Output panel, instead of failing silently.
# ============================================================

const PANEL_SCENE := "res://scenes/ShopPanel.tscn"

## Logical name -> path inside ShopPanel.tscn. This is the only place
## that knows the shape of the scene.
const NODES := {
	"panel":            "Panel",
	"backdrop":         "Backdrop",
	"close_button":     "Panel/Scroll/Content/Header/CloseButton",
	"gcash_label":      "Panel/Scroll/Content/GcashLabel",
	"qr_rect":          "Panel/Scroll/Content/QrRect",
	"package_list":     "Panel/Scroll/Content/PackageList",
	"package_template": "Panel/Scroll/Content/PackageList/PackageRowTemplate",
	"amount_input":     "Panel/Scroll/Content/AmountInput",
	"reference_input":  "Panel/Scroll/Content/ReferenceInput",
	"submit_button":    "Panel/Scroll/Content/SubmitButton",
	"status_label":     "Panel/Scroll/Content/StatusLabel",
	"history_list":     "Panel/Scroll/Content/HistoryList",
	"history_template": "Panel/Scroll/Content/HistoryList/HistoryRowTemplate",
}

var _packages: Array = []
var _gcash_info: Dictionary = {}
var _selected_package: Dictionary = {}

var _ui: Control                      # the instantiated ShopPanel.tscn
var _package_list: VBoxContainer
var _package_template: Button
var _history_list: VBoxContainer
var _history_template: Label
var _amount_input: LineEdit
var _reference_input: LineEdit
var _status_label: Label
var _qr_rect: TextureRect
var _gcash_label: Label
var _submit_button: Button

var _ready_to_use := false


func _ready() -> void:
	layer = 20
	_build_panel()


# ---------------- Loading the scene ----------------

func _build_panel() -> void:
	if not ResourceLoader.exists(PANEL_SCENE):
		push_error("SILONG shop: %s is missing. The shop cannot open." % PANEL_SCENE)
		return

	var scene := load(PANEL_SCENE)
	if scene == null:
		push_error("SILONG shop: could not load %s." % PANEL_SCENE)
		return

	_ui = scene.instantiate()
	_ui.visible = false
	add_child(_ui)

	if not _bind_nodes():
		return

	# Connected here rather than saved in the scene, so the designer can
	# move or restyle the buttons without touching any signal wiring.
	_find("close_button").pressed.connect(close_shop)
	_submit_button.pressed.connect(_on_submit_pressed)

	var backdrop := _find("backdrop") as ColorRect
	if backdrop != null:
		backdrop.mouse_filter = Control.MOUSE_FILTER_STOP

	# A click on the panel itself must not reach the backdrop behind it.
	var panel := _find("panel") as Control
	if panel != null:
		panel.mouse_filter = Control.MOUSE_FILTER_STOP

	_ready_to_use = true


func _find(key: String) -> Node:
	if _ui == null:
		return null
	return _ui.get_node_or_null(NODES[key])


## Fetches every node the script needs and names the ones it cannot find,
## so a rename in the editor produces a clear message rather than a crash
## the first time somebody opens the shop.
func _bind_nodes() -> bool:
	var missing: Array[String] = []
	for key in NODES.keys():
		if _find(key) == null:
			missing.append("%s  (looked for: %s)" % [key, NODES[key]])

	if not missing.is_empty():
		push_error("SILONG shop: %s is missing these nodes — update NODES in Shop.gd:\n  %s"
			% [PANEL_SCENE, "\n  ".join(missing)])
		return false

	_package_list = _find("package_list")
	_package_template = _find("package_template")
	_history_list = _find("history_list")
	_history_template = _find("history_template")
	_amount_input = _find("amount_input")
	_reference_input = _find("reference_input")
	_submit_button = _find("submit_button")
	_status_label = _find("status_label")
	_qr_rect = _find("qr_rect")
	_gcash_label = _find("gcash_label")

	# The stencils never show themselves, whatever the scene says.
	_package_template.visible = false
	_history_template.visible = false
	return true


# ---------------- Open / close ----------------

func open_shop() -> void:
	if not _ready_to_use:
		Toast.error("The shop screen could not be loaded.")
		return
	if not Api.is_logged_in():
		Toast.warn("Log in to buy coins.")
		return
	_ui.visible = true
	_ui.move_to_front()
	_status_label.text = ""
	await _load_packages()
	await _load_history()
	await _refresh_player_balance()


func close_shop() -> void:
	if _ui != null:
		_ui.visible = false


# ---------------- Data loading ----------------

## Removes everything the last open added, leaving the hidden stencil.
func _clear_rows(list: Node, template: Node) -> void:
	for c in list.get_children():
		if c != template:
			c.queue_free()


## Copies a stencil so each row carries whatever styling the template has.
func _row_from(template: Control, list: Node) -> Control:
	var row := template.duplicate() as Control
	row.visible = true
	list.add_child(row)
	return row


func _load_packages() -> void:
	_clear_rows(_package_list, _package_template)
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
		var empty_row := _row_from(_package_template, _package_list) as Button
		empty_row.text = "No coin packages available right now."
		empty_row.disabled = true
		empty_row.toggle_mode = false
		return

	for pkg in _packages:
		var row := _row_from(_package_template, _package_list) as Button
		row.toggle_mode = true
		row.button_group = _get_package_button_group()
		row.text = "%s — %s coins — ₱%s" % [pkg.get("package_name", ""), str(pkg.get("coin_amount", 0)), str(pkg.get("price", 0))]
		row.pressed.connect(_on_package_selected.bind(pkg))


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
	if _decode_image(body, image) != OK:
		push_warning("Shop: the GCash QR served from %s is not a PNG, JPEG "
			% full_url + "or WebP image, so it cannot be shown. The number "
			+ "and name above it are unaffected.")
		return

	var tex := ImageTexture.create_from_image(image)
	_qr_rect.texture = tex
	_qr_rect.visible = true


## Chooses the decoder from the file's own first bytes.
##
## This used to call load_png_from_buffer() first and fall back to JPEG if
## it failed. The server sends a JPEG, so every visit to the shop logged
## four decoder errors -- "Not a PNG file", ERR_FILE_CORRUPT and two more --
## before the fallback quietly succeeded. The QR appeared correctly, but the
## Output panel read as though something were badly wrong.
func _decode_image(body: PackedByteArray, image: Image) -> int:
	if body.size() < 12:
		return ERR_FILE_CORRUPT

	# PNG .... 89 50 4E 47
	if body[0] == 0x89 and body[1] == 0x50 and body[2] == 0x4E and body[3] == 0x47:
		return image.load_png_from_buffer(body)

	# JPEG ... FF D8 FF
	if body[0] == 0xFF and body[1] == 0xD8 and body[2] == 0xFF:
		return image.load_jpg_from_buffer(body)

	# WebP ... "RIFF" then "WEBP" at offset 8
	if body[0] == 0x52 and body[1] == 0x49 and body[2] == 0x46 and body[3] == 0x46 \
			and body[8] == 0x57 and body[9] == 0x45 \
			and body[10] == 0x42 and body[11] == 0x50:
		return image.load_webp_from_buffer(body)

	return ERR_FILE_UNRECOGNIZED


func _load_history() -> void:
	_clear_rows(_history_list, _history_template)

	var res = await Api.get_purchase_status()
	var items: Array = res.get("items", [])
	if items.is_empty():
		var empty_row := _row_from(_history_template, _history_list) as Label
		empty_row.text = "No purchase requests yet."
		return

	for purchase in items:
		var row := _row_from(_history_template, _history_list) as Label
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
