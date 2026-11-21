extends Control

# ============================================================
# SILONG — SPRINT BUTTON
#
# ATTACH THIS to a node YOU add inside game.tscn's CanvasLayer, the same
# way ShovelButton.gd is attached. It is NOT an autoload -- an autoload
# would follow the player onto the intro and login screens.
#
# WHAT NODE TO USE
#   Any Control. TextureButton is easiest if you have sprint art;
#   a plain Button works too and will show its own text.
#
# WHAT IT DOES
#   Tap to run faster for a while. While the sprint is running the button
#   shows the seconds left. Once it ends the button dims and counts the
#   cooldown down, then comes back by itself.
#
# NEEDS
#   * the "player" group (player.gd already joins it)
#   * the sprint functions added to player.gd by the patch in this batch
#   * the "Toast" autoload (only for the "not ready yet" message)
#
# OPTIONAL CHILD NODES -- add either, both, or neither:
#   Label      named "TimerLabel"  -> shows the countdown
#   TextureProgressBar or ProgressBar named "Fill" -> fills as it recharges
# ============================================================

## Dim the button while it is recharging.
@export var dim_while_cooling: bool = true
## How transparent it goes while recharging (1.0 = no change).
@export var cooling_alpha: float = 0.45
## Tell the player how long is left when they tap too early.
@export var toast_when_not_ready: bool = true

var _player: Node = null
var _label: Label = null
var _fill: Range = null
var _was_ready := true


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	gui_input.connect(_on_gui_input)

	# A Button or TextureButton emits "pressed" of its own; wire that up so
	# the script works on either, while a plain Control falls back to the
	# gui_input above.
	#
	# Checked with has_signal() rather than "if self is BaseButton". This
	# script declares "extends Control", so GDScript types self as a
	# Control; BaseButton is BELOW Control, and the compiler rejects the
	# downcast outright rather than deferring it to runtime. That is a
	# parse error, which stops the whole script loading -- the button then
	# attaches but does nothing at all.
	if has_signal("pressed"):
		connect("pressed", _try_sprint)

	_label = get_node_or_null("TimerLabel") as Label
	_fill = get_node_or_null("Fill") as Range

	# The player may not exist yet on the first frame of the scene.
	await get_tree().process_frame
	_find_player()


func _find_player() -> void:
	var players := get_tree().get_nodes_in_group("player")
	if players.is_empty():
		push_warning("SprintButton: no node in the \"player\" group. The button will do nothing.")
		return
	_player = players[0]
	if not _player.has_method("start_sprint"):
		push_warning("SprintButton: player.gd has no start_sprint(). Apply the sprint patch from this batch.")
		_player = null


func _on_gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.pressed:
		_try_sprint()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_try_sprint()


func _try_sprint() -> void:
	if _player == null:
		_find_player()
		if _player == null:
			return

	if _player.start_sprint():
		return

	if toast_when_not_ready and not _player.is_sprinting():
		var left := int(ceil(_player.sprint_cooldown_remaining()))
		if left > 0:
			Toast.warn("Sprint is recharging — %ds left." % left)


func _process(_delta: float) -> void:
	if _player == null:
		return

	var sprinting: bool = _player.is_sprinting()
	var cooling: float = _player.sprint_cooldown_remaining()
	var ready_now: bool = _player.can_sprint()

	if _label != null:
		if sprinting:
			_label.text = "%ds" % int(ceil(_player.sprint_seconds_left()))
		elif cooling > 0.0:
			_label.text = "%ds" % int(ceil(cooling))
		else:
			_label.text = ""

	if _fill != null:
		# Full when ready, empties and refills as the cooldown runs down.
		_fill.min_value = 0.0
		_fill.max_value = 1.0
		if sprinting:
			_fill.value = 1.0
		elif _player.sprint_cooldown_total() > 0.0:
			_fill.value = 1.0 - (cooling / _player.sprint_cooldown_total())
		else:
			_fill.value = 1.0

	if dim_while_cooling:
		modulate.a = 1.0 if (sprinting or ready_now) else cooling_alpha

	# A small nudge the moment it becomes usable again.
	if ready_now and not _was_ready:
		var t := create_tween()
		t.tween_property(self, "scale", Vector2(1.12, 1.12), 0.10)
		t.tween_property(self, "scale", Vector2.ONE, 0.10)
	_was_ready = ready_now
