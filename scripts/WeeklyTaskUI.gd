extends Control

# ============================================================
# SILONG WEEKLY TASKS UI (scene-based, design-your-own-layout)
#
# Attach this script to the root Control of WeeklyTaskUI.tscn.
# It only needs these unique-named nodes to exist SOMEWHERE in your
# scene (any layout/theme/position — use the editor's "Access as Unique
# Name" (%) toggle on each node, right-click > Access as Unique Name):
#
#   %WeeklyTaskBackdrop  (Control)  - dims/blocks the screen behind the panel
#   %CloseButton         (Button)
#   %WeekLabel           (Label)    - e.g. "Week of 2026-08-10"
#   %TaskList            (VBoxContainer, usually inside a ScrollContainer)
#   %StatusLabel         (Label)    - feedback after claiming a reward
#
# HOW TO OPEN THIS SCENE FROM ELSEWHERE (e.g. from a trigger button):
#   var panel = preload("res://scenes/WeeklyTaskUI.tscn").instantiate()
#   get_tree().current_scene.add_child(panel)
#   panel.open_panel()
#
# (See WeeklyTaskPanelTrigger.gd for a ready-made trigger you can attach
# to the existing "Button" under CanvasLayer/WeeklyTask_Panel in game.tscn.)
# ============================================================

@onready var _backdrop: Control = %WeeklyTaskBackdrop
@onready var _close_button: Button = %CloseButton
@onready var _week_label: Label = %WeekLabel
@onready var _task_list: VBoxContainer = %TaskList
@onready var _status_label: Label = %StatusLabel

func _ready() -> void:
	_backdrop.visible = false
	_close_button.pressed.connect(close_panel)

	WeeklyTasks.tasks_updated.connect(_on_tasks_updated)
	WeeklyTasks.claim_result.connect(_on_claim_result)

# ---------------- Open / close ----------------

func open_panel() -> void:
	if not Api.is_logged_in():
		return
	_backdrop.visible = true
	_status_label.text = ""
	WeeklyTasks.fetch_tasks()

func close_panel() -> void:
	_backdrop.visible = false

# ---------------- Rendering ----------------

func _on_tasks_updated(tasks: Array, week_start: String) -> void:
	_week_label.text = "Week of %s" % week_start

	for c in _task_list.get_children():
		c.queue_free()

	if tasks.is_empty():
		var lbl := Label.new()
		lbl.text = "No weekly tasks available right now."
		_task_list.add_child(lbl)
		return

	for task in tasks:
		_task_list.add_child(_build_task_row(task))

func _build_task_row(task: Dictionary) -> Control:
	var row := PanelContainer.new()

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	row.add_child(vbox)

	var title := Label.new()
	title.text = task.get("title", "")
	title.add_theme_font_size_override("font_size", 16)
	vbox.add_child(title)

	var desc := Label.new()
	desc.text = task.get("description", "")
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD
	vbox.add_child(desc)

	var progress: int = int(task.get("progress", 0)) if task.get("progress") != null else 0
	var target: int = int(task.get("target_amount", 1))
	var is_completed: bool = bool(task.get("is_completed", false))
	var is_claimed: bool = bool(task.get("is_reward_claimed", false))

	var progress_bar := ProgressBar.new()
	progress_bar.min_value = 0
	progress_bar.max_value = target
	progress_bar.value = progress
	progress_bar.show_percentage = false
	vbox.add_child(progress_bar)

	var progress_label := Label.new()
	progress_label.text = "%d / %d" % [progress, target]
	vbox.add_child(progress_label)

	var reward_row := HBoxContainer.new()
	vbox.add_child(reward_row)

	var reward_label := Label.new()
	var reward_bits: Array = []
	if int(task.get("reward_coins", 0)) > 0:
		reward_bits.append("%d coins" % int(task.get("reward_coins", 0)))
	if int(task.get("reward_points", 0)) > 0:
		reward_bits.append("%d points" % int(task.get("reward_points", 0)))
	reward_label.text = "Reward: " + ", ".join(reward_bits) if not reward_bits.is_empty() else "No reward"
	reward_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reward_row.add_child(reward_label)

	var claim_button := Button.new()
	if is_claimed:
		claim_button.text = "Claimed"
		claim_button.disabled = true
	elif is_completed:
		claim_button.text = "Claim"
		claim_button.disabled = false
		claim_button.pressed.connect(_on_claim_pressed.bind(task.get("task_id"), claim_button))
	else:
		claim_button.text = "In Progress"
		claim_button.disabled = true
	reward_row.add_child(claim_button)

	return row

func _on_claim_pressed(task_id, button: Button) -> void:
	button.disabled = true
	_status_label.text = "Claiming..."
	WeeklyTasks.claim_reward(task_id)

func _on_claim_result(_success: bool, message: String, _task_id) -> void:
	_status_label.text = message
	# tasks_updated (triggered by WeeklyTasks.fetch_tasks() inside claim_reward)
	# will rebuild the rows and correctly re-lock/disable the claimed one.
