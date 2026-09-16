extends Node

## Owns weekly-task state for the currently logged-in player and talks to
## the backend (GET /api/game/weekly-tasks, POST /api/game/weekly-tasks/:id/claim).
## Add this as an autoload named "WeeklyTasks", AFTER "Api" in the autoload list.
##
## This script has NO visuals. Build your own look in WeeklyTaskUI.gd / its
## scene; that script listens to the signals below. Mirrors the
## NotificationManager.gd / NotificationUI.gd split already in this project.

signal panel_requested
signal tasks_updated(tasks: Array, week_start: String)
signal claim_result(success: bool, message: String, task_id)

var tasks: Array = []
var week_start: String = ""


## Called by a trigger (e.g. the WeeklyTask_Panel button) to open the panel.
## Also kicks off a fresh fetch so progress is up to date.
func open_panel() -> void:
	emit_signal("panel_requested")
	fetch_tasks()


func fetch_tasks() -> void:
	if not Api.is_logged_in():
		return
	var res = await Api.get_weekly_tasks()
	if res.get("ok", false):
		tasks = res.get("tasks", [])
		week_start = res.get("week_start", "")
		emit_signal("tasks_updated", tasks, week_start)
	else:
		push_warning("WeeklyTasks: failed to fetch tasks (%s)" % res.get("error", "unknown error"))
	
	
	
	


func claim_reward(task_id) -> void:
	var res = await Api.claim_task_reward(task_id)
	if res.get("ok", false):
		var msg = "Reward claimed! +%s coins, +%s points" % [
			str(res.get("coins_awarded", 0)), str(res.get("points_awarded", 0))
		]
		emit_signal("claim_result", true, msg, task_id)
		fetch_tasks()  # refresh so is_reward_claimed updates in the UI
	else:
		emit_signal("claim_result", false, res.get("error", "Failed to claim reward."), task_id)
	
	
	
