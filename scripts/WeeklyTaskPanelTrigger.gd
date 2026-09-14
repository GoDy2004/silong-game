extends Button

# Attach to CanvasLayer/WeeklyTask_Panel/Button in game.tscn.
#
# WeeklyTaskUI.tscn is already instanced in game.tscn at
# CanvasLayer/WeeklyTaskUI, so this trigger REUSES that node instead of
# instantiating a second copy. A second copy would connect to the
# WeeklyTasks signals a second time, causing every task row to be built
# twice and claim requests to fire twice.
#
# If the node isn't found in the scene, it falls back to instantiating one.

const WEEKLY_TASK_UI_SCENE := "res://scenes/WeeklyTaskUI.tscn"
const IN_SCENE_PATH := "/root/Game/CanvasLayer/WeeklyTaskUI"

var _panel: Control = null


func _ready() -> void:
	pressed.connect(_on_pressed)


func _on_pressed() -> void:
	if not has_node("/root/WeeklyTasks"):
		print("WeeklyTasks autoload not found — add WeeklyTaskManager.gd as an autoload named 'WeeklyTasks'.")
		return

	if _panel == null or not is_instance_valid(_panel):
		_panel = get_node_or_null(IN_SCENE_PATH)

	if _panel == null:
		var scene := load(WEEKLY_TASK_UI_SCENE)
		if scene == null:
			print("Could not load %s" % WEEKLY_TASK_UI_SCENE)
			return
		_panel = scene.instantiate()
		get_tree().current_scene.add_child(_panel)

	# toggle_panel() lets the same button open and close the panel.
	if _panel.has_method("toggle_panel"):
		_panel.toggle_panel()
	else:
		_panel.open_panel()
