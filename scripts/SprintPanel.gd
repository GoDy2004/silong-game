extends Control

# ============================================================
# SILONG — SPRINT PANEL
#
# HOW TO ADD IT (one node, one script)
#   1. Open game.tscn.
#   2. Right-click the CanvasLayer that holds the HUD -> Add Child Node ->
#      Control. Name it SprintPanel.
#   3. Attach this script to it. Save and run.
#
#   Nothing else. Leave the Control at its default size and position; this
#   script places itself in the bottom-right corner and draws its own
#   button, label and cooldown bar.
#
# IF YOU HAVE YOUR OWN ARTWORK
#   Put a TextureButton (or Button) inside SprintPanel before running. Any
#   BaseButton found as a child is used as-is and nothing is drawn over it.
#   Children named TimerLabel and Fill are used for the countdown and the
#   cooldown bar if you add them; otherwise they are created.
#
# WHY A PANEL THAT BUILDS ITSELF
#   The previous version was a bare script meant to be attached to a button
#   you created yourself. If that button was never made, nothing appeared
#   and there was no error to explain why -- which is exactly what happened.
#   A node that draws itself cannot fail that way.
# ============================================================

## Where the button sits and how big it is. Measured from the bottom-right
## corner of the screen, so it stays put on any size of phone.
const BUTTON_SIZE := Vector2(128.0, 128.0)
const MARGIN := Vector2(34.0, 34.0)

## Colours taken from the Settings panel so the HUD stays of a piece.
const GREEN := Color(0.47843137, 0.7176471, 0.4392157, 1.0)
const DARK := Color(0.24705882, 0.31764707, 0.29803923, 1.0)
const CREAM := Color(0.9490196, 1.0, 0.7411765, 1.0)
const BROWN := Color(0.45395988, 0.2508379, 0.0629607, 1.0)

var _player: Node = null
var _button: BaseButton = null
var _label: Label = null
var _fill: Range = null
var _last_text := ""


func _ready() -> void:
	# A Control under a Node2D is drawn in WORLD space and ends up
	# somewhere off screen, which looks identical to "the button never
	# appeared". Worth saying out loud rather than leaving to puzzle over.
	if not (get_parent() is CanvasLayer):
		push_error("SprintPanel must be a child of a CanvasLayer. Under a "
			+ "Node2D it is drawn in world space and will not be visible. "
			+ "Move it under the HUD CanvasLayer in game.tscn.")

	_place_self()
	_button = _find_or_make_button()
	_label = _find_or_make_label()
	_fill = _find_or_make_fill()

	_button.pressed.connect(_on_pressed)

	# The player is not in the tree on the very first frame of the scene.
	await get_tree().process_frame
	_find_player()


func _place_self() -> void:
	# Only positioned if it has been left at its defaults. A panel the
	# designer has deliberately placed is not moved.
	if size != Vector2.ZERO and position != Vector2.ZERO:
		return
	set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	offset_left = -(BUTTON_SIZE.x + MARGIN.x)
	offset_top = -(BUTTON_SIZE.y + MARGIN.y + 18.0)
	offset_right = -MARGIN.x
	offset_bottom = -MARGIN.y
	mouse_filter = Control.MOUSE_FILTER_IGNORE   # the button takes the taps


func _find_or_make_button() -> BaseButton:
	for c in get_children():
		if c is BaseButton:
			return c

	var b := Button.new()
	b.name = "SprintButton"
	b.text = "SPRINT"
	b.set_anchors_preset(Control.PRESET_FULL_RECT)
	b.offset_bottom = -18.0          # room for the cooldown bar beneath
	b.mouse_filter = Control.MOUSE_FILTER_STOP
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 20)
	b.add_theme_color_override("font_color", CREAM)
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	b.add_theme_color_override("font_disabled_color", Color(0.80, 0.84, 0.76, 0.55))
	for state in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(state, _box(state))
	add_child(b)
	return b


func _box(state: String) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = GREEN
	if state == "pressed":
		sb.bg_color = GREEN.darkened(0.18)
	elif state == "disabled":
		sb.bg_color = GREEN.darkened(0.45)
		sb.bg_color.a = 0.65
	sb.border_color = DARK
	sb.set_border_width_all(6)
	sb.set_corner_radius_all(24)
	return sb


func _find_or_make_label() -> Label:
	var existing := get_node_or_null("TimerLabel") as Label
	if existing:
		return existing
	var l := Label.new()
	l.name = "TimerLabel"
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.offset_top = BUTTON_SIZE.y * 0.5
	l.offset_bottom = -18.0
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", 17)
	l.add_theme_color_override("font_color", CREAM)
	add_child(l)
	return l


func _find_or_make_fill() -> Range:
	var existing := get_node_or_null("Fill") as Range
	if existing:
		return existing
	var pb := ProgressBar.new()
	pb.name = "Fill"
	pb.show_percentage = false
	pb.min_value = 0.0
	pb.max_value = 1.0
	pb.value = 1.0
	pb.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	pb.offset_top = -12.0
	pb.offset_bottom = 0.0
	pb.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var bg := StyleBoxFlat.new()
	bg.bg_color = DARK
	bg.set_corner_radius_all(6)
	var fg := StyleBoxFlat.new()
	fg.bg_color = BROWN
	fg.set_corner_radius_all(6)
	pb.add_theme_stylebox_override("background", bg)
	pb.add_theme_stylebox_override("fill", fg)
	add_child(pb)
	return pb


func _find_player() -> void:
	var players := get_tree().get_nodes_in_group("player")
	if players.is_empty():
		push_warning("SprintPanel: nothing is in the \"player\" group, so the "
			+ "button has nothing to drive. It will keep looking.")
		return
	_player = players[0]
	if not _player.has_method("start_sprint"):
		push_error("SprintPanel: the player has no start_sprint(). Apply the "
			+ "updated player.gd from this batch.")
		_player = null


func _on_pressed() -> void:
	if _player == null:
		_find_player()
		if _player == null:
			return

	if _player.start_sprint():
		_pop()
		return

	# Refused: say why rather than appearing to be broken.
	var left: float = _player.sprint_cooldown_remaining()
	var toast := get_node_or_null("/root/Toast")
	if toast and left > 0.0:
		toast.info("Sprint ready in %ds" % int(ceil(left)))


func _pop() -> void:
	var t := create_tween()
	t.tween_property(self, "scale", Vector2(1.08, 1.08), 0.08)
	t.tween_property(self, "scale", Vector2.ONE, 0.10)


func _process(_delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		_player = null
		# Scene changes replace the player, so keep looking rather than
		# giving up after the first frame.
		if Engine.get_process_frames() % 30 == 0:
			_find_player()
		return

	var sprinting: bool = _player.is_sprinting()
	var ready_now: bool = _player.can_sprint()
	var text := ""
	var fill_value := 1.0

	if sprinting:
		var left: float = _player.sprint_seconds_left()
		text = "%ds" % int(ceil(left))
		fill_value = left / maxf(_player.SPRINT_DURATION, 0.001)
	elif not ready_now:
		var cd: float = _player.sprint_cooldown_remaining()
		text = "%ds" % int(ceil(cd))
		var total: float = _player.sprint_cooldown_total()
		fill_value = 1.0 - (cd / maxf(total, 0.001))

	if _button:
		_button.disabled = not ready_now and not sprinting
	if _label and text != _last_text:
		_last_text = text
		_label.text = text
	if _fill:
		_fill.value = clampf(fill_value, 0.0, 1.0)
