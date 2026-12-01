extends ScrollContainer
## Attach this to the TaskScroll node.
##
## Why this exists: a ScrollContainer only scrolls by touch when the drag
## reaches it through gui_input. Every PanelContainer, MarginContainer,
## HBoxContainer and Button inside the list defaults to MOUSE_FILTER_STOP, so
## the drag is eaten by the row and the list never moves. Setting them all to
## PASS fixes the scrolling but makes the Reward button fire at the end of a
## swipe instead.
##
## So the drag is handled here in _input(), which runs before any GUI picking.
## The row keeps its normal mouse filters, taps still work, and once a swipe
## passes the threshold the event is marked handled so no button goes off.

## How far the finger must travel before it counts as a scroll and not a tap.
@export var drag_threshold: float = 8.0
## Multiplies the scroll speed. Raise it if the list still feels sluggish.
@export var drag_speed: float = 1.0
## Momentum after the finger lifts. 0 disables the glide.
@export var inertia: float = 0.92
## Makes the scrollbar wide enough to grab with a thumb.
@export var scrollbar_width: int = 18

var _tracking := false
var _last_pos := Vector2.ZERO
var _travelled := 0.0
var _velocity := 0.0

func _ready() -> void:
	# A sideways wobble during a vertical swipe should not steal the gesture.
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	clip_contents = true

	var bar := get_v_scroll_bar()
	if bar != null:
		bar.custom_minimum_size.x = scrollbar_width

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return

	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			if get_global_rect().has_point(touch.position):
				_tracking = true
				_last_pos = touch.position
				_travelled = 0.0
				_velocity = 0.0
		else:
			# If this was a swipe rather than a tap, swallow the release so the
			# Reward button underneath the finger does not fire.
			if _tracking and _travelled > drag_threshold:
				get_viewport().set_input_as_handled()
			_tracking = false

	elif event is InputEventScreenDrag and _tracking:
		var drag := event as InputEventScreenDrag
		var delta := drag.position.y - _last_pos.y
		_last_pos = drag.position
		_travelled += absf(delta)
		_scroll_by(delta)
		if _travelled > drag_threshold:
			_velocity = -_local_delta(delta)
			get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	# Glide to a stop after the finger lifts.
	if _tracking or absf(_velocity) < 1.0:
		_velocity = 0.0
		return
	scroll_vertical += int(round(_velocity))
	_velocity *= inertia

# Screen pixels are not content pixels: this node sits under two scaled parents,
# so the finger's movement has to be divided by the scale it is drawn at.
func _local_delta(screen_delta: float) -> float:
	var scale_y: float = get_global_transform().get_scale().y
	if is_zero_approx(scale_y):
		scale_y = 1.0
	return (screen_delta / scale_y) * drag_speed

func _scroll_by(screen_delta: float) -> void:
	scroll_vertical -= int(round(_local_delta(screen_delta)))
