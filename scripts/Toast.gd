extends Node

# ============================================================
# SILONG — TOAST MESSAGES
#
# Add as an AUTOLOAD named "Toast"
#   Project > Project Settings > Globals
#   Path: res://scripts/Toast.gd     Node Name: Toast
#
# WHY THIS EXISTS
#   The game had 51 print() calls reporting failures — "Not enough
#   coins", "Not a soil tile", "Ad limit reached". print() goes to the
#   Godot console, which a player on a phone can never see. So from the
#   player's side, tapping a button simply did nothing.
#
# USAGE
#   Toast.show_message("Tree planted!")          # neutral
#   Toast.success("Sold 12 leaves for 80 coins")
#   Toast.warn("You need 9,805 more coins")
#   Toast.error("Could not reach the server")
#
# Messages queue up, so several in a row are shown one after another
# instead of overwriting each other.
# ============================================================

const DISPLAY_TIME := 2.6     # seconds a message stays fully visible
const FADE_TIME := 0.35
const MAX_QUEUE := 5          # drop the oldest beyond this

const COLOR_INFO    := Color(0.19, 0.25, 0.20, 0.95)
const COLOR_SUCCESS := Color(0.16, 0.42, 0.22, 0.96)
const COLOR_WARN    := Color(0.55, 0.36, 0.08, 0.96)
const COLOR_ERROR   := Color(0.50, 0.17, 0.15, 0.96)

var _layer: CanvasLayer
var _box: PanelContainer
var _label: Label
var _style: StyleBoxFlat
var _queue: Array = []
var _showing := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()


func _build() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 200            # above the tutorial overlay (128)
	add_child(_layer)

	_box = PanelContainer.new()
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE   # never blocks a tap
	_box.modulate.a = 0.0

	_style = StyleBoxFlat.new()
	_style.bg_color = COLOR_INFO
	_style.corner_radius_top_left = 14
	_style.corner_radius_top_right = 14
	_style.corner_radius_bottom_right = 14
	_style.corner_radius_bottom_left = 14
	_style.content_margin_left = 20
	_style.content_margin_right = 20
	_style.content_margin_top = 12
	_style.content_margin_bottom = 12
	_style.shadow_size = 6
	_style.shadow_color = Color(0, 0, 0, 0.35)
	_box.add_theme_stylebox_override("panel", _style)
	_layer.add_child(_box)

	_label = Label.new()
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.custom_minimum_size = Vector2(320, 0)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", 16)
	_label.add_theme_color_override("font_color", Color(1, 0.98, 0.94))
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_child(_label)


# ---------------- Public API ----------------

func show_message(text: String, color: Color = COLOR_INFO) -> void:
	if text.strip_edges() == "":
		return
	_queue.append({"text": text, "color": color})
	while _queue.size() > MAX_QUEUE:
		_queue.pop_front()
	if not _showing:
		_run_queue()


func success(text: String) -> void:
	show_message(text, COLOR_SUCCESS)


func warn(text: String) -> void:
	_play("error")
	show_message(text, COLOR_WARN)


func error(text: String) -> void:
	_play("error")
	show_message(text, COLOR_ERROR)


## Sounds are optional — the game still runs if the Sfx autoload is missing.
func _play(sound_name: String) -> void:
	var sfx := get_node_or_null("/root/Sfx")
	if sfx != null and sfx.has_method("play"):
		sfx.play(sound_name)


## Convenience for API replies: shows the server's error message, or the
## given success text. Returns true if the call succeeded, so you can write
##     if Toast.from_result(res, "Sponsored!"): ...
func from_result(res: Dictionary, success_text: String = "") -> bool:
	if res.get("ok", false):
		if success_text != "":
			success(success_text)
		return true
	error(String(res.get("error", "Something went wrong. Please try again.")))
	return false


# ---------------- Internals ----------------

func _run_queue() -> void:
	_showing = true
	while not _queue.is_empty():
		var item: Dictionary = _queue.pop_front()
		await _present(item["text"], item["color"])
	_showing = false


func _present(text: String, color: Color) -> void:
	_label.text = text
	_style.bg_color = color

	# Let the container size itself to the text before positioning.
	await get_tree().process_frame
	_reposition()

	var tw := create_tween()
	tw.tween_property(_box, "modulate:a", 1.0, FADE_TIME)
	tw.tween_interval(DISPLAY_TIME)
	tw.tween_property(_box, "modulate:a", 0.0, FADE_TIME)
	await tw.finished


func _reposition() -> void:
	var vp := get_viewport().get_visible_rect().size
	# Bottom-centre, clear of the joystick and the action buttons.
	_box.position = Vector2(
		(vp.x - _box.size.x) * 0.5,
		vp.y * 0.72
	)


func _process(_delta: float) -> void:
	# Keep it centred if the window or orientation changes.
	if _box != null and _box.modulate.a > 0.0:
		_reposition()
