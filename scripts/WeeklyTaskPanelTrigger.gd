extends Button

# Attach this to CanvasLayer/WeeklyTask_Panel/Button in game.tscn.
# Instantiates WeeklyTaskUI.tscn (your own custom-designed scene) and opens it.
#
# Requires:
#   - "Api" and "WeeklyTasks" autoloads set up
#     (Project Settings > Autoload > WeeklyTaskManager.gd named "WeeklyTasks")
#   - WeeklyTaskUI.tscn to exist at the path below (adjust if you put it
#     somewhere else)

const WEEKLY_TASK_UI_SCENE := "res://scenes/WeeklyTaskUI.tscn"

var _panel_instance: Control = null

func _ready() -> void:
	pressed.connect(_on_pressed)

func _on_pressed() -> void:
	if not has_node("/root/WeeklyTasks"):
		print("WeeklyTasks autoload not found — add WeeklyTaskManager.gd as an autoload named 'WeeklyTasks'.")
		return

	if _panel_instance == null or not is_instance_valid(_panel_instance):
		var scene := load(WEEKLY_TASK_UI_SCENE)
		if scene == null:
			print("Could not load %s — build WeeklyTaskUI.tscn first (see WeeklyTaskUI.gd header for the required node names)." % WEEKLY_TASK_UI_SCENE)
			return
		_panel_instance = scene.instantiate()
		get_tree().current_scene.add_child(_panel_instance)

	_panel_instance.open_panel()
