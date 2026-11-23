extends Control

# ============================================================
# SILONG WEEKLY TASKS UI
#
# Attach to the root Control of WeeklyTaskUI.tscn.
#
# Reads these by path (no "%" unique names needed):
#   Background/TaskScroll/TaskList                      (VBoxContainer)
#   Background/TaskScroll/TaskList/Task1                (row template)
#   Background/Weekly-Progress/Label                    ("1 / 10")
#   Background/Weekly-Progress/achievement-record_1     (bar background)
#   Background/Weekly-Progress/achievement-record_2     (bar fill)
#
# Task1 is the TEMPLATE for every row, so your styling is reused for
# real server data. Task2 and Task3 are mock-ups and get removed.
#
# OPTIONAL nodes, found automatically by name anywhere in the scene:
#   CloseButton (Button), StatusLabel (Label), WeekLabel (Label)
#
# ROWS SHOW THE OBJECTIVE, NOT THE NAME.
#   The player sees "Collect 100 leaves", not "Leaf Collector".
#   It uses the task's description from the database; if that's blank it
#   builds a sentence from task_type + target_amount, so a task is never
#   shown as a bare name.
# ============================================================

@onready var _task_list: VBoxContainer = get_node_or_null("Background/TaskScroll/TaskList")
@onready var _summary_label: Label = get_node_or_null("Background/Weekly-Progress/Label")
@onready var _bar_bg: Panel = get_node_or_null("Background/Weekly-Progress/achievement-record_1")
@onready var _bar_fill: Panel = get_node_or_null("Background/Weekly-Progress/achievement-record_2")

var _close_button: BaseButton
var _status_label: Label
var _week_label: Label
var _row_template: PanelContainer


func _ready() -> void:
	if _task_list == null:
		push_error("WeeklyTaskUI: could not find Background/TaskScroll/TaskList — check the scene layout.")
		return

	_close_button = _find_close_button()
	_status_label = find_child("StatusLabel", true, false) as Label
	_week_label = find_child("WeekLabel", true, false) as Label

	_row_template = _task_list.get_node_or_null("Task1") as PanelContainer
	if _row_template != null:
		_task_list.remove_child(_row_template)
	for c in _task_list.get_children():
		c.queue_free()

	_wire_close_button()

	hide()

	WeeklyTasks.tasks_updated.connect(_on_tasks_updated)
	WeeklyTasks.claim_result.connect(_on_claim_result)


func _exit_tree() -> void:
	if _row_template != null and not _row_template.is_inside_tree():
		_row_template.queue_free()
		_row_template = null


# ---------------- The close button ----------------

## Looked for under several names. The scene calls it "close-button"; this
## script used to look only for "CloseButton", found nothing, and so the
## button sat there doing nothing at all.
const CLOSE_BUTTON_NAMES := ["close-button", "CloseButton", "Close", "close"]

func _find_close_button() -> BaseButton:
	for n: String in CLOSE_BUTTON_NAMES:
		var found := find_child(n, true, false) as BaseButton
		if found != null:
			return found
	return null


## Wires whichever close button the scene has.
##
## The one in WeeklyTaskUI.tscn is nearly the size of the screen and lies
## BEHIND the panel, which makes it a backdrop: it is there so that a tap
## away from the window dismisses it. Connecting "pressed" straight to
## close_panel() would be wrong, because Background is a TextureRect and a
## TextureRect passes clicks through by default -- so tapping the header,
## the progress bar or any empty part of the panel would reach the backdrop
## and shut the panel while the player was reading it.
##
## A backdrop therefore closes only on taps that land outside the panel.
## A close button small enough not to enclose the panel is an ordinary
## button and is wired to "pressed" as usual.
func _wire_close_button() -> void:
	if _close_button == null:
		push_warning("WeeklyTaskUI: no close button found under any of %s."
			% str(CLOSE_BUTTON_NAMES))
		return

	var bg := get_node_or_null("Background") as Control
	if bg != null and _close_button.get_global_rect().encloses(bg.get_global_rect()):
		_close_button.mouse_filter = Control.MOUSE_FILTER_STOP
		_close_button.gui_input.connect(_on_backdrop_input)
	else:
		_close_button.pressed.connect(_on_close_pressed)


func _on_close_pressed() -> void:
	if has_node("/root/Sfx"):
		Sfx.play("click")
	close_panel()


func _on_backdrop_input(event: InputEvent) -> void:
	if _close_button == null:
		return
	# Annotated, not inferred: "pressed" is not a property of InputEvent, so
	# the expression is a Variant and ":=" has nothing to infer from -- which
	# stops the whole file compiling.
	var is_press: bool = false
	if event is InputEventMouseButton:
		is_press = event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	elif event is InputEventScreenTouch:
		is_press = event.pressed
	if not is_press:
		return

	var bg := get_node_or_null("Background") as Control
	if bg != null:
		# Where the tap landed, in the panel's own coordinates.
		var pos: Vector2 = event.position if "position" in event else Vector2.ZERO
		pos += _close_button.get_global_rect().position
		if bg.get_global_rect().has_point(pos):
			return      # on the window itself: leave it open
	_on_close_pressed()


# ---------------- Open / close ----------------

func open_panel() -> void:
	if not Api.is_logged_in():
		return
	if _status_label != null:
		_status_label.text = ""
	show()
	move_to_front()
	WeeklyTasks.fetch_tasks()


func close_panel() -> void:
	hide()


func toggle_panel() -> void:
	if visible:
		close_panel()
	else:
		open_panel()


# ---------------- Objective text ----------------

## What the player actually reads on the row.
func _objective_text(task: Dictionary) -> String:
	var desc := String(task.get("description", "")).strip_edges()
	if desc != "":
		return desc
	return _auto_objective(task)


## Fallback when a task has no description saved, so the player never
## sees a bare name like "Leaf Collector" with no idea what to do.
func _auto_objective(task: Dictionary) -> String:
	var target: int = maxi(1, int(task.get("target_amount", 1)))
	var t := String(task.get("task_type", ""))

	match t:
		"collect_leaves":
			return "Collect %d leaves from your trees" % target
		"sell_leaves":
			return "Sell %d leaves to the merchant" % target
		"water_trees":
			return "Water your trees %d times" % target
		"plant_trees":
			return "Plant %d trees" % target
		"watch_ads":
			return "Watch %d rewarded ads" % target
		"sponsor_sapling":
			return "Sponsor %d real sapling%s" % [target, "" if target == 1 else "s"]
		"earn_coins":
			return "Earn %d coins" % target
		"complete_tasks":
			return "Complete %d weekly tasks" % target
		_:
			# Unknown type — fall back to the name rather than showing nothing.
			return String(task.get("title", "Weekly task"))


# ---------------- Rendering ----------------

func _on_tasks_updated(tasks: Array, week_start: String) -> void:
	if _task_list == null:
		return

	if _week_label != null:
		_week_label.text = "Week of %s" % week_start

	for c in _task_list.get_children():
		c.queue_free()

	if tasks.is_empty():
		var empty := Label.new()
		empty.text = "No weekly tasks available right now."
		_task_list.add_child(empty)
		_update_summary(tasks)
		return

	for task in tasks:
		var row := _build_task_row(task)
		if row != null:
			_task_list.add_child(row)

	_update_summary(tasks)


func _build_task_row(task: Dictionary) -> Control:
	if _row_template == null:
		return _build_fallback_row(task)

	var row := _row_template.duplicate() as PanelContainer
	row.visible = true

	var name_label := row.find_child("TaskName", true, false) as Label
	var reward_btn := row.find_child("Reward", true, false) as Button
	var award_label := row.find_child("awardlabel", true, false) as Label
	var state_label := row.find_child("rewardlabel", true, false) as Label

	var progress := _task_progress(task)
	var target: int = maxi(1, int(task.get("target_amount", 1)))
	var is_completed := bool(task.get("is_completed", false))
	var is_claimed := bool(task.get("is_reward_claimed", false))

	if name_label != null:
		# The objective, not the task's name.
		name_label.text = _objective_text(task)
		name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	if award_label != null:
		award_label.text = _reward_text(task)

	if state_label != null:
		if is_claimed:
			state_label.text = "CLAIMED"
		elif is_completed:
			state_label.text = "CLAIM"
		else:
			state_label.text = "%d / %d" % [progress, target]

	if reward_btn != null:
		# for background sa button and corner radius
		var state_colors = {
			"normal": Color("#be8c60"),   # Main button color
			"hover": Color("#a55539"),    # Slightly lighter on hover
			"pressed": Color("d7a77dff"),  # Slightly darker when clicked
			"disabled": Color("a16a35ff")  # Muted color when disabled
		}

		for state in state_colors.keys():
			var base_style = reward_btn.get_theme_stylebox(state)
			var style: StyleBoxFlat
			
			if base_style is StyleBoxFlat:
				style = base_style.duplicate()
			else:
				style = StyleBoxFlat.new()
				# Optional: add padding so text isn't cramped
				style.content_margin_left = 16
				style.content_margin_right = 16
				style.content_margin_top = 8
				style.content_margin_bottom = 8
			
			style.bg_color = state_colors[state]
			style.set_corner_radius_all(12)
			reward_btn.add_theme_stylebox_override(state, style)
				
		if is_claimed:
			reward_btn.disabled = true
			reward_btn.modulate = Color(1, 1, 1, 0.45)
		elif is_completed:
			reward_btn.disabled = false
			reward_btn.modulate = Color(1, 1, 1, 1)
			reward_btn.pressed.connect(
				_on_claim_pressed.bind(task.get("task_id"), reward_btn, state_label)
			)
		else:
			reward_btn.disabled = true
			reward_btn.modulate = Color(1, 1, 1, 0.7)

	return row


func _build_fallback_row(task: Dictionary) -> Control:
	var row := PanelContainer.new()
	var box := VBoxContainer.new()
	row.add_child(box)

	var title := Label.new()
	title.text = "%s  —  %d / %d" % [
		_objective_text(task),
		_task_progress(task),
		maxi(1, int(task.get("target_amount", 1)))
	]
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(title)

	var reward := Label.new()
	reward.text = _reward_text(task)
	box.add_child(reward)

	if bool(task.get("is_completed", false)) and not bool(task.get("is_reward_claimed", false)):
		var btn := Button.new()
		btn.text = "Claim"
		btn.pressed.connect(_on_claim_pressed.bind(task.get("task_id"), btn, null))
		box.add_child(btn)

	return row


func _task_progress(task: Dictionary) -> int:
	var raw = task.get("progress")
	return 0 if raw == null else int(raw)


func _reward_text(task: Dictionary) -> String:
	var bits: Array[String] = []
	if int(task.get("reward_coins", 0)) > 0:
		bits.append("+%d coins" % int(task.get("reward_coins", 0)))
	if int(task.get("reward_points", 0)) > 0:
		bits.append("+%d pts" % int(task.get("reward_points", 0)))
	if bits.is_empty():
		return "No reward"
	return " ".join(bits)


func _update_summary(tasks: Array) -> void:
	var total := tasks.size()
	var done := 0
	for t in tasks:
		if bool(t.get("is_completed", false)):
			done += 1

	if _summary_label != null:
		_summary_label.text = "%d / %d" % [done, total]

	if _bar_bg == null or _bar_fill == null:
		return

	var inset: float = _bar_fill.position.x - _bar_bg.position.x
	var full_width: float = _bar_bg.size.x - inset * 2.0
	var ratio: float = 0.0 if total == 0 else float(done) / float(total)
	var width: float = maxf(full_width * ratio, _bar_fill.size.y)
	_bar_fill.size = Vector2(width, _bar_fill.size.y)


# ---------------- Claiming ----------------

func _on_claim_pressed(task_id, button: Button, state_label: Label) -> void:
	Sfx.play("click")
	button.disabled = true
	if state_label != null:
		state_label.text = "..."
	if _status_label != null:
		_status_label.text = "Claiming..."
	WeeklyTasks.claim_reward(task_id)


func _on_claim_result(_success: bool, message: String, _task_id) -> void:
	Sfx.play("claim" if _success else "error")
	if _status_label != null:
		_status_label.text = message
	else:
		print("Weekly task: ", message)
