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
	"upload_button":    "Panel/Scroll/Content/UploadReceiptButton",
	"receipt_preview":  "Panel/Scroll/Content/ReceiptPreview",
	"receipt_status":   "Panel/Scroll/Content/ReceiptStatus",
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
var _upload_button: Button
var _receipt_preview: TextureRect
var _receipt_status: Label

## Set once the receipt has been uploaded and read. A purchase cannot be
## submitted without it.
var _receipt_id := -1
var _receipt_amount := -1.0
var _scanning := false
var _file_dialog: FileDialog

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
	_upload_button.pressed.connect(_on_upload_pressed)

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
	_upload_button = _find("upload_button")
	_receipt_preview = _find("receipt_preview")
	_receipt_status = _find("receipt_status")
	_receipt_preview.visible = _receipt_id > 0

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

	_gcash_label.text = "1. Choose a package below.\n2. Send the payment via GCash to:\n%s\n%s\n3. Upload a screenshot of your GCash receipt — the reference number fills in by itself." % [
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
	# A receipt already read keeps the amount it shows; otherwise the
	# package price is the expected amount.
	if _receipt_amount <= 0.0:
		_amount_input.text = str(pkg.get("price", ""))
	_status_label.text = "Selected: %s" % pkg.get("package_name", "")
	_check_amount_against_package()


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
	if _receipt_id <= 0:
		_status_label.text = "Upload your GCash receipt first."
		Toast.warn("Upload a screenshot of your GCash receipt first.")
		return
	if reference_text == "":
		_status_label.text = "Enter your GCash reference number."
		Toast.warn("Enter your GCash reference number.")
		return

	_submit_button.disabled = true
	_status_label.text = "Submitting..."

	var res = await Api.submit_purchase(int(_selected_package.get("package_id")), float(amount_text), reference_text, _receipt_id)

	_submit_button.disabled = false

	if res.get("ok", false):
		_status_label.text = "Submitted! Awaiting admin verification."
		_reference_input.text = ""
		_clear_receipt()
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



# ---------------- GCash receipt upload (OCR auto-fill) ----------------
#
# The player picks a screenshot of their GCash receipt. It is shrunk and
# re-encoded here (a phone screenshot can be several MB), sent to the
# server, and read with OCR. The reference number and amount it finds are
# filled into the form. Both stay editable in case OCR misread something;
# the admin is told if the player changed the reference.

const RECEIPT_MAX_WIDTH := 1400   # plenty for OCR, keeps the upload small
const RECEIPT_MIN_WIDTH := 900    # small screenshots read better enlarged

func _on_upload_pressed() -> void:
	if _scanning:
		return
	if DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE):
		# The phone's own picker (Android/iOS) or the desktop file dialog.
		# Android filters by MIME type; desktops by extension.
		var filters := PackedStringArray(["image/*"]) if OS.get_name() == "Android" \
			else PackedStringArray(["*.png, *.jpg, *.jpeg, *.webp ; Images"])
		DisplayServer.file_dialog_show(
			"Choose your GCash receipt", OS.get_system_dir(OS.SYSTEM_DIR_PICTURES), "",
			false, DisplayServer.FILE_DIALOG_MODE_OPEN_FILE, filters, _on_native_file_chosen)
	else:
		_open_fallback_dialog()


func _on_native_file_chosen(status: bool, paths: PackedStringArray, _filter_index: int) -> void:
	if status and not paths.is_empty():
		# The dialog may answer from outside the main loop; continue there.
		_upload_receipt.call_deferred(paths[0])


func _open_fallback_dialog() -> void:
	if _file_dialog == null:
		_file_dialog = FileDialog.new()
		_file_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
		_file_dialog.access = FileDialog.ACCESS_FILESYSTEM
		_file_dialog.use_native_dialog = false
		_file_dialog.title = "Choose your GCash receipt"
		_file_dialog.filters = PackedStringArray(["*.png, *.jpg, *.jpeg, *.webp ; Images"])
		_file_dialog.current_dir = OS.get_system_dir(OS.SYSTEM_DIR_PICTURES)
		_file_dialog.file_selected.connect(_upload_receipt)
		_ui.add_child(_file_dialog)
	_file_dialog.popup_centered_ratio(0.8)


func _upload_receipt(path: String) -> void:
	var raw := FileAccess.get_file_as_bytes(path)
	if raw.is_empty():
		_set_receipt_status("Could not open that image. Try another screenshot.", Color(0.9, 0.3, 0.3))
		Toast.error("Could not open that image.")
		return

	var image := Image.new()
	if _decode_image(raw, image) != OK:
		_set_receipt_status("Please choose a PNG or JPG screenshot.", Color(0.9, 0.3, 0.3))
		Toast.warn("Please choose a PNG or JPG screenshot of the receipt.")
		return

	# Resize to a width OCR reads well, and re-encode as JPEG.
	var w := image.get_width()
	var h := image.get_height()
	if w > RECEIPT_MAX_WIDTH:
		image.resize(RECEIPT_MAX_WIDTH, int(h * float(RECEIPT_MAX_WIDTH) / w), Image.INTERPOLATE_LANCZOS)
	elif w < RECEIPT_MIN_WIDTH:
		image.resize(RECEIPT_MIN_WIDTH, int(h * float(RECEIPT_MIN_WIDTH) / w), Image.INTERPOLATE_CUBIC)
	image.convert(Image.FORMAT_RGB8)
	var upload := image.save_jpg_to_buffer(0.9)

	_receipt_preview.texture = ImageTexture.create_from_image(image)
	_receipt_preview.visible = true
	_receipt_id = -1
	_receipt_amount = -1.0

	_scanning = true
	_upload_button.disabled = true
	_submit_button.disabled = true
	_upload_button.text = "Reading receipt..."
	_set_receipt_status("Reading your receipt, please wait...", Color(0.9, 0.85, 0.5))

	var res = await Api.scan_receipt(upload)

	_scanning = false
	_upload_button.disabled = false
	_submit_button.disabled = false
	_upload_button.text = "Change Receipt"

	if not res.get("ok", false):
		_receipt_preview.visible = false
		_upload_button.text = "Upload GCash Receipt"
		var msg := String(res.get("error", "Could not upload the receipt."))
		_set_receipt_status(msg, Color(0.9, 0.3, 0.3))
		Toast.error(msg)
		return

	_receipt_id = int(res.get("receipt_id", -1))

	var ref = res.get("reference_display", null)
	var notes: Array[String] = []
	if ref != null and String(ref) != "":
		_reference_input.text = String(ref)
		notes.append("Reference number filled in from your receipt. Please check it matches.")
	else:
		_reference_input.text = ""
		_reference_input.grab_focus()

	var amount = res.get("amount", null)
	if amount != null:
		_receipt_amount = float(amount)
		_amount_input.text = _money(_receipt_amount)

	for w_text in res.get("warnings", []):
		notes.append(String(w_text))

	var has_problem := ref == null or not (res.get("warnings", []) as Array).is_empty()
	_set_receipt_status("\n".join(notes), Color(0.9, 0.75, 0.2) if has_problem else Color(0.4, 0.85, 0.4))
	_check_amount_against_package()

	if ref != null:
		Toast.success("Receipt read! Reference number filled in.")
	else:
		Toast.warn("Couldn't read the reference — please type it from your receipt.")


## Warns, without blocking, when the receipt amount is not the package price.
func _check_amount_against_package() -> void:
	if _receipt_amount <= 0.0 or _selected_package.is_empty():
		return
	var price := float(_selected_package.get("price", 0))
	if absf(price - _receipt_amount) > 0.009:
		_set_receipt_status("Your receipt shows ₱%s but %s costs ₱%s. Check that you picked the right package." % [
			_money(_receipt_amount), _selected_package.get("package_name", "this package"), _money(price)
		], Color(0.9, 0.75, 0.2))


func _clear_receipt() -> void:
	_receipt_id = -1
	_receipt_amount = -1.0
	_receipt_preview.texture = null
	_receipt_preview.visible = false
	_upload_button.text = "Upload GCash Receipt"
	_set_receipt_status("", Color.WHITE)


func _set_receipt_status(text: String, color: Color) -> void:
	_receipt_status.text = text
	_receipt_status.add_theme_color_override("font_color", color)


func _money(v: float) -> String:
	return ("%.2f" % v) if absf(v - roundf(v)) > 0.001 else str(int(roundf(v)))
