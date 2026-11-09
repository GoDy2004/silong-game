class_name WaitingIndicator
extends Node2D

# ============================================================
# SILONG — "WAITING" BADGE
#
# A small badge above a tree while it is counting down: the growth wait
# on a watered sapling, or the wait for the first leaf / apple on a
# freshly watered mature tree. It shows the seconds remaining and a play
# glyph, because both of those waits can be skipped with a rewarded ad.
#
# Nothing to set up in the editor. Each tree script creates one in its
# _ready() with   add_child(WaitingIndicator.new())
#
# It asks its tree  is_waiting_for_time()  a few times a second, exactly
# the way WaterIndicator asks needs_water(), and shows or hides itself.
# A tree script without those methods is simply never shown, so this is
# safe to add to a tree that has not been updated.
#
# The first time any tree starts waiting, a one-off tip tells the player
# that ads skip the wait. It fires once per session, not once per tree,
# or every newly planted sapling would nag.
# ============================================================

## Height above the tree for each growth stage, in pixels. More negative
## sits higher. These are WaterIndicator's offsets shifted up a little so
## the two badges do not overlap when a tree is both thirsty and waiting
## (which should not happen, but art is art).
const STAGE_OFFSETS := {
	0: -12.0,
	1: -20.0,
	2: -20.0,
	3: -30.0,
	4: -39.0,
}
const OFFSET_Y := -88.0

const BOB_PIXELS := 2.0
const BOB_SPEED := 3.0
const CHECK_INTERVAL := 0.2

# ---- SIZE — these are the numbers to change ----------------------
#
# The badge is a Node2D, so it is drawn in WORLD space and the camera's
# zoom multiplies it. In a pixel-art game zoomed 3x or 4x, a 10 px label
# lands on screen at 30-40 px and swamps the tree it belongs to.
#
# So the badge measures the active Camera2D each frame and scales itself
# by 1 / zoom. Everything below is therefore in SCREEN pixels and stays
# that size however far the camera is zoomed in or out.
#
## Text height in screen pixels. 10 is small but legible on a phone;
## 14-16 if you want it bolder.
const FONT_SIZE := 12
## Overall multiplier on the whole badge. 1.0 = the sizes written here,
## 0.8 = a bit smaller, 1.3 = bigger. Change this first.
const SIZE_SCALE := 1.0
## false = show only the countdown ("8s"), which is much narrower.
## true = show what it is waiting for too ("First leaf 8s").
const SHOW_LABEL := true

const PAD_X := 5.0
const PAD_Y := 3.0

const C_PANEL := Color(0.10, 0.16, 0.12, 0.88)
const C_EDGE := Color(0.42, 0.78, 0.45, 0.95)
const C_TEXT := Color(0.93, 1.0, 0.93)
const C_PLAY := Color(0.55, 0.92, 0.58)

## Shown once per session, the first time any tree starts a countdown.
static var _tip_shown := false
const TIP_TEXT := "This tree is on a timer. Stand on it and watch a short ad to skip the wait."

var _tree: Node = null
var _font: Font = null
var _t := 0.0
var _check := 0.0
var _label := ""
var _seconds := 0
var _zoom := 1.0


func _ready() -> void:
	_tree = get_parent()
	z_index = 100
	# ThemeDB always has a fallback font, so there is nothing to import
	# and nothing to go missing on another machine.
	_font = ThemeDB.fallback_font
	visible = false
	_refresh()


func _process(delta: float) -> void:
	_t += delta
	_check += delta
	if _check >= CHECK_INTERVAL:
		_check = 0.0
		_refresh()
	if visible:
		_match_camera_zoom()
		position.y = _base_y() + sin(_t * BOB_SPEED) * BOB_PIXELS
		queue_redraw()


## Keeps the badge the same size on screen whatever the camera is doing.
## Without this the badge is drawn in world pixels and the camera zoom
## multiplies it, which is what made it enormous.
func _match_camera_zoom() -> void:
	var cam := get_viewport().get_camera_2d() if is_inside_tree() else null
	var z := 1.0
	if cam != null and cam.zoom.y > 0.001:
		z = cam.zoom.y
	if not is_equal_approx(z, _zoom):
		_zoom = z
	scale = Vector2.ONE * (SIZE_SCALE / _zoom)


func _base_y() -> float:
	var stage := 0
	if _tree != null and "current_stage" in _tree:
		stage = int(_tree.current_stage)
	return float(STAGE_OFFSETS.get(stage, OFFSET_Y))


func _refresh() -> void:
	# A tree script that predates this feature simply never shows a badge.
	if _tree == null or not is_instance_valid(_tree) \
			or not _tree.has_method("is_waiting_for_time"):
		visible = false
		return

	var waiting: bool = _tree.is_waiting_for_time()
	if waiting and not _tip_shown:
		_tip_shown = true
		_show_tip()

	visible = waiting
	if not waiting:
		return
	_match_camera_zoom()

	_seconds = int(ceil(_tree.waiting_seconds_left())) if _tree.has_method("waiting_seconds_left") else 0
	_label = _tree.waiting_label() if _tree.has_method("waiting_label") else ""
	position.y = _base_y()


func _show_tip() -> void:
	# Toast is an autoload; guard anyway so a scene opened on its own in
	# the editor does not crash on a missing singleton.
	var toast := get_node_or_null("/root/Toast")
	if toast != null and toast.has_method("show_message"):
		toast.show_message(TIP_TEXT)


func _draw() -> void:
	if _font == null:
		return
	var text := "%s  %ds" % [_label, _seconds] if (SHOW_LABEL and _label != "") else "%ds" % _seconds
	var size := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE)

	# play glyph + gap + text, inside a rounded-ish panel
	var glyph_w := 7.0
	var gap := 4.0
	var w := glyph_w + gap + size.x + PAD_X * 2.0
	var h := maxf(size.y, 10.0) + PAD_Y * 2.0
	var rect := Rect2(-w / 2.0, -h / 2.0, w, h)

	draw_rect(rect, C_PANEL, true)
	draw_rect(rect, C_EDGE, false, 1.0)

	# a small triangle, the universal "watch" mark
	var gx := rect.position.x + PAD_X
	var gy := 0.0
	draw_colored_polygon(PackedVector2Array([
		Vector2(gx, gy - 4.0),
		Vector2(gx + glyph_w, gy),
		Vector2(gx, gy + 4.0),
	]), C_PLAY)

	draw_string(_font,
		Vector2(gx + glyph_w + gap, gy + size.y * 0.35),
		text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, C_TEXT)
