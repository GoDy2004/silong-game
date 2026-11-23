extends Control

# ============================================================
# SILONG — SETTINGS PANEL
#
# Attach to the ROOT node of Settings.tscn (the "Settings" Control).
# Needs the AudioSettings autoload, which holds and saves the volumes.
#
# WHAT IT DOES
#   Turns the two bars drawn in Settings.tscn into working volume
#   sliders -- drag or tap anywhere along a bar, and tap a speaker icon
#   to mute that one. Nothing in the scene is renamed or moved; this
#   script only reads the nodes that are already there and slides the
#   brown fill and its arrow along the track.
#
# WHY THE INPUT IS ALL HANDLED HERE, ON THE ROOT
#   A Control only gets gui_input while the pointer is inside it, so if
#   each bar listened for its own drags, sliding a finger a few pixels
#   above the bar would drop the drag mid-gesture -- which on a phone is
#   most drags. Every child is set to IGNORE instead and the root, which
#   covers the screen, handles press, drag and release in one place. A
#   drag then keeps following the finger anywhere on screen, the way a
#   slider should.
# ============================================================

## Rows in the scene: key -> path under this node.
const ROW_PATHS := {
	"music": "Panel/Music-volume",
	"sfx": "Panel/Sound-volume",
}

## The "sound is on" icon is called music-icon in one row and sound-icon
## in the other, so both names are tried.
const ON_ICON_NAMES := ["music-icon", "sound-icon"]
const OFF_ICON_NAMES := ["no-music_icon", "no-sound_icon"]

## Extra tap room around a bar, in pixels. The bar itself is 10px tall,
## which is far thinner than a fingertip.
const PAD_X := 6.0
const PAD_Y := 22.0

## A percentage beside each bar. Worth keeping on -- it is the only way
## to see at a glance that the slider is doing anything.
const SHOW_PERCENT := true

## The scene provides its own close button; this script never draws one.
## An earlier version added an X in the corner, which then appeared on top
## of the button already in Settings.tscn.
const CLOSE_BUTTON_NAME := "close-button"

var _rows := {}
var _dragging := ""
var _percent_labels := {}

# The two autoloads are looked up by path and held as plain Nodes rather
# than written as AudioSettings.x and Sfx.x. GDScript resolves an autoload
# name at COMPILE time, so a missing autoload is not a null to guard
# against -- it stops this whole file compiling with "Identifier not
# found", and the panel then does nothing at all. Going through a Node
# reference means a forgotten autoload costs a warning and a dead slider
# instead of a broken scene.
var _audio: Node = null
var _sfx: Node = null

## The close button belonging to the scene, if there is one.
var _close_button: BaseButton = null

## Remembers where a bar was before it was muted, so tapping the icon
## again puts it back rather than guessing.
var _pre_mute := {"music": 0.8, "sfx": 0.9}

## Guards against one tap being handled twice; see _begin_press.
const DUPLICATE_WINDOW := 0.05
const DUPLICATE_DISTANCE := 4.0
var _last_press_time := -1.0
var _last_press_pos := Vector2(-9999, -9999)


func _ready() -> void:
	_audio = get_node_or_null("/root/AudioSettings")
	_sfx = get_node_or_null("/root/Sfx")

	_collect_rows()
	_close_button = _find_close_button()

	# Let every press reach this node. See the note at the top of the file.
	var panel := get_node_or_null("Panel") as Control
	if panel:
		_make_transparent_to_input(panel)

	if SHOW_PERCENT:
		_build_percent_labels()
	_wire_close_button()

	if _audio:
		_audio.changed.connect(_on_audio_changed)
		_pre_mute["music"] = maxf(_audio.music_volume, 0.1)
		_pre_mute["sfx"] = maxf(_audio.sfx_volume, 0.1)
	else:
		_report_missing_audio()

	_refresh()

	# Hidden until the menu asks for it. Harmless if the scene is created
	# on demand, and stops the panel sitting over the farm at startup if
	# it is ever placed in game.tscn by hand.
	visible = false


# ---------------- Opening and closing ----------------

func open() -> void:
	_refresh()
	visible = true


func close() -> void:
	visible = false
	if _audio:
		_audio.save()


## Matches the Leaderboard and Achievements panels, which UIController
## opens the same way.
func toggle_panel() -> void:
	if visible:
		close()
	else:
		open()


# ---------------- Input ----------------

func _gui_input(event: InputEvent) -> void:
	# EVERY position below comes from the event itself, never from
	# get_local_mouse_position(). That reports where the pointer IS, which is
	# not where the tap happened: on a phone there is no pointer at all and
	# the emulated one sits wherever it was last left, so the bar jumped to
	# the wrong place or did not move. event.position is the point actually
	# touched, already in this control's coordinates.
	#
	# Touch events are handled as well as mouse events. The project sets
	# input_devices/pointing/emulate_touch_from_mouse, so a press arrives as
	# an InputEventScreenTouch as well as an InputEventMouseButton; handling
	# only the mouse meant a finger on the phone did nothing at all.
	_handle_pointer(event, event.position if "position" in event else Vector2.ZERO)


## Shared by this node and by a full-screen close button, which has to feed
## its presses back here rather than swallow them. "pos" is always in THIS
## control's coordinates, whoever received the event.
func _handle_pointer(event: InputEvent, pos: Vector2) -> void:
	if event is InputEventMouseButton:
		if event.button_index != MOUSE_BUTTON_LEFT:
			return
		if event.pressed:
			_begin_press(pos)
		else:
			_on_release()
		accept_event()

	elif event is InputEventScreenTouch:
		if event.pressed:
			_begin_press(pos)
		else:
			_on_release()
		accept_event()

	elif event is InputEventMouseMotion and _dragging != "":
		_apply_at(_dragging, pos)
		accept_event()

	elif event is InputEventScreenDrag and _dragging != "":
		_apply_at(_dragging, pos)
		accept_event()


## One physical tap can arrive twice, once as a mouse button and once as a
## screen touch, because the engine emulates each from the other. Moving a
## bar twice to the same place is harmless, but muting twice would toggle
## straight back and look like nothing happened, so a repeat of the same
## press within a few hundredths of a second is dropped.
func _begin_press(pos: Vector2) -> void:
	var now: float = Time.get_ticks_msec() / 1000.0
	if now - _last_press_time < DUPLICATE_WINDOW \
			and pos.distance_to(_last_press_pos) < DUPLICATE_DISTANCE:
		return
	_last_press_time = now
	_last_press_pos = pos
	_on_press(pos)

func _on_press(pos: Vector2) -> void:
	# An icon tap mutes or unmutes that row.
	for key in _rows.keys():
		var r: Dictionary = _rows[key]
		if _hit(r.get("icon_on"), 4.0, 4.0, pos) \
				or _hit(r.get("icon_off"), 4.0, 4.0, pos):
			_toggle_mute(key)
			return

	# Otherwise, a tap on or near a bar starts a drag.
	for key in _rows.keys():
		var r: Dictionary = _rows[key]
		if _hit(r.get("track"), PAD_X, PAD_Y, pos):
			_dragging = key
			_click()
			_apply_at(key, pos)
			return

	# A tap outside the window closes it, since the panel is modal.
	var panel := get_node_or_null("Panel") as Control
	if panel and not _hit(panel, 0.0, 0.0, pos):
		close()

func _on_release() -> void:
	if _dragging == "":
		return
	_dragging = ""
	# Written once per gesture rather than once per frame of the drag.
	if _audio:
		_audio.save()


## Moves a bar to wherever the finger is, given a point in this control's
## coordinates.
func _apply_at(key: String, pos: Vector2) -> void:
	var r: Dictionary = _rows.get(key, {})
	var track := r.get("track") as Control
	if track == null:
		return
	_set_volume(key, value_at(key, local_of(track, pos).x))


## A point given in this control's coordinates, expressed in another
## control's. Both rectangles are read in canvas space, so this stays
## correct wherever the panel sits and however the window is scaled.
func local_of(ctrl: Control, pos_in_self: Vector2) -> Vector2:
	if ctrl == null:
		return pos_in_self
	return pos_in_self + get_global_rect().position - ctrl.get_global_rect().position

func value_at(key: String, local_x: float) -> float:
	var r: Dictionary = _rows.get(key, {})
	var width: float = maxf(r.get("track_w", 1.0), 1.0)
	return clampf(local_x / width, 0.0, 1.0)


func _toggle_mute(key: String) -> void:
	_click()
	var current := _volume_of(key)
	if current > 0.001:
		_pre_mute[key] = current
		_set_volume(key, 0.0)
	else:
		_set_volume(key, _pre_mute.get(key, 0.6))


# ---------------- Reading and writing the volumes ----------------

func _volume_of(key: String) -> float:
	if _audio == null:
		return 0.0
	return _audio.music_volume if key == "music" else _audio.sfx_volume


func _set_volume(key: String, value: float) -> void:
	if _audio == null:
		# No autoload: still slide the bar so the panel is not visibly dead
		# while the warning in _ready explains why nothing is audible.
		_draw_row(key, value)
		return

	# AudioSettings emits "changed", which calls _refresh -- so the bars are
	# redrawn from the value that was actually stored, never from what this
	# script hoped would be stored.
	if key == "music":
		_audio.set_music_volume(value)
	else:
		_audio.set_sfx_volume(value)


## Named _new_* rather than _music/_sfx: _sfx is a member of this class
## (the Sfx autoload), and a parameter of the same name shadows it.
func _on_audio_changed(_new_music: float, _new_sfx: float) -> void:
	_refresh()


# ---------------- Drawing ----------------

func _refresh() -> void:
	for key in _rows.keys():
		_draw_row(key, _volume_of(key))


func _draw_row(key: String, value: float) -> void:
	var r: Dictionary = _rows.get(key, {})
	var track := r.get("track") as Control
	if track == null:
		return

	var width: float = r.get("track_w", 0.0)
	var filled: float = width * clampf(value, 0.0, 1.0)

	# Offsets rather than size/position, because every node in this scene
	# is laid out with offsets (layout_mode = 0) and mixing the two makes
	# the panel jump the first time the window is resized.
	var fill := r.get("fill") as Control
	if fill:
		fill.offset_left = track.offset_left
		fill.offset_right = track.offset_left + filled

	var arrow := r.get("arrow") as Control
	if arrow:
		var aw: float = r.get("arrow_w", 19.0)
		arrow.offset_left = track.offset_left + filled - aw * 0.5
		arrow.offset_right = arrow.offset_left + aw

	var muted: bool = value <= 0.001
	var icon_on := r.get("icon_on") as CanvasItem
	var icon_off := r.get("icon_off") as CanvasItem
	if icon_on:
		icon_on.visible = not muted
	if icon_off:
		icon_off.visible = muted

	var label := _percent_labels.get(key) as Label
	if label:
		label.text = "Off" if muted else "%d%%" % int(round(value * 100.0))


# ---------------- Scene setup ----------------

func _collect_rows() -> void:
	for key in ROW_PATHS.keys():
		var row := get_node_or_null(ROW_PATHS[key]) as Control
		if row == null:
			push_warning("Settings: no node at '%s'." % ROW_PATHS[key])
			continue

		var track := row.get_node_or_null("full-volume") as Control
		var fill := row.get_node_or_null("volume-control") as Control
		var arrow := row.get_node_or_null("volume-control-arrow") as Control
		if track == null or fill == null:
			push_warning("Settings: '%s' has no full-volume/volume-control."
				% ROW_PATHS[key])
			continue

		_rows[key] = {
			"row": row,
			"track": track,
			"fill": fill,
			"arrow": arrow,
			# Taken from the offsets, which are set in the .tscn and so are
			# correct immediately. A Control's size is only resolved after
			# the first layout pass, which has not run yet in _ready.
			"track_w": track.offset_right - track.offset_left,
			"arrow_w": (arrow.offset_right - arrow.offset_left) if arrow else 19.0,
			"icon_on": _first_child(row, ON_ICON_NAMES),
			"icon_off": _first_child(row, OFF_ICON_NAMES),
		}


## The tappable area of a node, in that node's own coordinates, grown by
## the padding. Split out from _pointer_in so the hit area can be checked
## against chosen points rather than wherever the pointer happens to be.
func hit_rect(c, pad_x: float, pad_y: float) -> Rect2:
	var ctrl := c as Control
	if ctrl == null:
		return Rect2()
	# Offsets again rather than size, for the reason given in _draw_row.
	var w: float = ctrl.offset_right - ctrl.offset_left
	var h: float = ctrl.offset_bottom - ctrl.offset_top
	return Rect2(Vector2.ZERO, Vector2(w, h)).grow_individual(pad_x, pad_y, pad_x, pad_y)


func _hit(c, pad_x: float, pad_y: float, pos_in_self: Vector2) -> bool:
	var ctrl := c as Control
	if ctrl == null:
		return false
	return hit_rect(ctrl, pad_x, pad_y).has_point(local_of(ctrl, pos_in_self))

func _first_child(parent: Node, names: Array) -> Control:
	for n in names:
		var c := parent.get_node_or_null(String(n)) as Control
		if c:
			return c
	return null


func _make_transparent_to_input(root: Control) -> void:
	# The scene's own close button is the one thing inside the panel that
	# must keep receiving presses.
	if root == _close_button:
		return
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in root.get_children():
		if child is Control:
			_make_transparent_to_input(child)


func _build_percent_labels() -> void:
	for key in _rows.keys():
		var r: Dictionary = _rows[key]
		var row := r["row"] as Control
		var track := r["track"] as Control

		var label := Label.new()
		label.name = "percent-label"
		# Just right of the bar, inside the row's own width.
		label.offset_left = track.offset_right + 6.0
		label.offset_right = label.offset_left + 64.0
		label.offset_top = track.offset_top - 14.0
		label.offset_bottom = track.offset_bottom + 14.0
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.add_theme_color_override("font_color",
			Color(0.2901961, 0.21960784, 0.15686275, 1))
		label.add_theme_font_size_override("font_size", 18)
		row.add_child(label)
		_percent_labels[key] = label


## Finds the close button the scene provides, wherever it sits.
func _find_close_button() -> BaseButton:
	var n := find_child(CLOSE_BUTTON_NAME, true, false)
	return n as BaseButton


## Wires whichever close button exists.
##
## There are two shapes a close button takes, and they need opposite
## treatment. A small X is just a button: connect "pressed" and be done.
## A full-screen one is a BACKDROP -- it sits behind the window so that a
## tap anywhere outside dismisses it -- and connecting "pressed" to close()
## would be wrong, because it also lies underneath the window, where it
## would swallow every drag of a volume bar and close the panel instead.
##
## So a backdrop is given gui_input rather than pressed: presses landing on
## the window are handed back to _handle_pointer, and only those landing
## outside reach the close. Which of the two it is, is decided by geometry
## rather than by a setting, so renaming or resizing the node in the editor
## cannot put the script out of step with the scene.
func _wire_close_button() -> void:
	if _close_button == null:
		push_warning("Settings: no node named \"%s\" in the scene, so the "
			% CLOSE_BUTTON_NAME + "panel can only be closed by tapping "
			+ "outside it.")
		return

	var panel := get_node_or_null("Panel") as Control
	if panel and _is_backdrop(_close_button, panel):
		_close_button.mouse_filter = Control.MOUSE_FILTER_STOP
		_close_button.gui_input.connect(_on_backdrop_input)
		# Its own "pressed" is deliberately left unconnected: it fires
		# wherever the tap landed, including on the bars.
	else:
		_close_button.pressed.connect(func():
			_click()
			close()
		)


## True when the button lies under the whole window, which is what makes it
## a backdrop rather than a control of its own.
func _is_backdrop(btn: Control, panel: Control) -> bool:
	return btn.get_global_rect().encloses(panel.get_global_rect())


func _on_backdrop_input(event: InputEvent) -> void:
	if _close_button == null:
		return
	var pos: Vector2 = event.position if "position" in event else Vector2.ZERO
	# Into this control's coordinates, which is what _handle_pointer expects.
	pos += _close_button.get_global_rect().position - get_global_rect().position
	_handle_pointer(event, pos)


## There are two quite different reasons /root/AudioSettings can be absent,
## and they need opposite remedies. Telling them apart matters: being sent
## to add an autoload that is already there wastes a great deal of time.
func _report_missing_audio() -> void:
	var key := "autoload/AudioSettings"
	if ProjectSettings.has_setting(key):
		var path := str(ProjectSettings.get_setting(key)).trim_prefix("*")
		push_error("Settings: AudioSettings IS registered as an autoload, so "
			+ "the autoload list is not the problem. No node exists at "
			+ "/root/AudioSettings, which means " + path + " FAILED TO "
			+ "COMPILE and the autoload was never created. Scroll to the TOP "
			+ "of the Output panel, at 0:00:00, for the parse error in that "
			+ "file -- that is the real fault.")
		_show_missing_autoload_banner(
			"AudioSettings failed to compile.\nSee the parse error at the top of Output.")
	else:
		push_error("Settings: AudioSettings is not registered as an autoload. "
			+ "Add it under Project Settings > Globals > Autoload: "
			+ "Path res://scripts/AudioSettings.gd, Node Name AudioSettings.")
		_show_missing_autoload_banner(
			"AudioSettings autoload is missing \u2014 the bars control nothing.\nProject Settings \u203a Globals \u203a Autoload")


## Says so on the panel itself. Without this the panel looks entirely
## healthy -- the bars move, the percentages change -- while nothing it
## does reaches the sound at all.
func _show_missing_autoload_banner(message: String) -> void:
	var panel := get_node_or_null("Panel") as Control
	if panel == null:
		return
	var width: float = panel.offset_right - panel.offset_left
	var height: float = panel.offset_bottom - panel.offset_top
	var l := Label.new()
	l.name = "missing-autoload-banner"
	l.text = message
	l.offset_left = 20.0
	l.offset_right = width - 20.0
	l.offset_top = height - 62.0
	l.offset_bottom = height - 10.0
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	# autowrap so the second line is never clipped on a narrow panel
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_color_override("font_color", Color(0.75, 0.05, 0.05))
	l.add_theme_font_size_override("font_size", 15)
	panel.add_child(l)


func _click() -> void:
	if _sfx:
		_sfx.play("click")
