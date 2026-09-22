extends Node

## Owns notification state for the currently logged-in player and keeps it in
## sync with the backend (GET /api/game/notifications, PATCH .../read).
## Add this script as an autoload named "NotificationManager", AFTER "Api"
## in the autoload list (order matters for singleton lookups).

signal notifications_updated(notifications: Array, unread_count: int)

var notifications: Array = []
var unread_count: int = 0

const POLL_INTERVAL_SECONDS := 30.0

var _timer: Timer


func _ready() -> void:
	_timer = Timer.new()
	_timer.wait_time = POLL_INTERVAL_SECONDS
	_timer.autostart = true
	_timer.one_shot = false
	add_child(_timer)
	_timer.timeout.connect(fetch_notifications)


func fetch_notifications() -> void:
	if not Api.is_logged_in():
		return

	var previous_unread := unread_count

	var res = await Api.get_notifications(30)
	if res.get("ok", false) and res.has("notifications"):
		notifications = res.notifications
		unread_count = int(res.get("unread_count", 0))
		# Something new arrived while the player was playing (an achievement,
		# an approved payment, a sapling planted) — make a sound so they look.
		if unread_count > previous_unread:
			var sfx := get_node_or_null("/root/Sfx")
			if sfx != null and sfx.has_method("play"):
				sfx.play("notify")
		emit_signal("notifications_updated", notifications, unread_count)
	else:
		push_warning("NotificationManager: failed to fetch notifications (%s)" % res.get("error", "unknown error"))


func mark_read(notification_id) -> void:
	if not Api.is_logged_in():
		return

	# Optimistic local update so the UI feels instant.
	for n in notifications:
		if str(n.get("notification_id")) == str(notification_id):
			if not bool(n.get("is_read")):
				unread_count = max(0, unread_count - 1)
			n["is_read"] = 1

	emit_signal("notifications_updated", notifications, unread_count)
	await Api.mark_notification_read(notification_id)


func mark_all_read() -> void:
	if not Api.is_logged_in():
		return

	for n in notifications:
		n["is_read"] = 1
	unread_count = 0

	emit_signal("notifications_updated", notifications, unread_count)
	await Api.mark_all_notifications_read()
