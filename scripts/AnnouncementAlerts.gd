extends Node

# ============================================================
# SILONG — PHONE NOTIFICATION FOR ADMIN ANNOUNCEMENTS
#
# When an admin posts an announcement with "send to players" ticked, the
# backend already writes a notification row for every player. This script
# watches for those arriving and raises a notification in the phone's tray,
# so the player sees it without having to open the notifications panel.
#
# SETUP
#   Project > Project Settings > Autoload > add this script, name it
#   "AnnouncementAlerts". It must come AFTER "NotificationManager" in the
#   list, because it connects to that singleton's signal on ready.
#
# REQUIRES the free "Notification Scheduler" plugin, the same one
# TreeReminder.gd uses. Without it (in the editor on a PC, for instance)
# this script quietly does nothing, so it is safe to add now.
#
# ------------------------------------------------------------
# WHAT THIS CAN AND CANNOT DO -- worth understanding before you demo it
#
# These are LOCAL notifications. The game has to be running (foreground or
# backgrounded) for NotificationManager's 30-second poll to see the new
# announcement and raise the tray message. Android will display it even
# when SILONG is in the background.
#
# If the app is FULLY CLOSED, nothing arrives until the player next opens
# it -- then it appears on the first poll. Delivering to a closed app needs
# real push, which means Firebase Cloud Messaging plus a server that sends
# to it. That is a much larger piece of work and is not what this is.
# ------------------------------------------------------------

## Notification ids are reused in a rotating block so a burst of
## announcements doesn't stack up dozens of tray entries forever.
const CHANNEL_ID := "silong_announcements"
const ID_BASE := 200
const ID_SLOTS := 5

## Announcements seen before this script started are NOT re-announced --
## otherwise every launch would replay old news. Only rows that appear
## while the game is running raise a notification.
var _known_ids := {}
var _primed := false
var _slot := 0

var _scheduler: Node = null
var _ready_to_use := false


func _ready() -> void:
	# Connect regardless of platform so the editor still logs what it would
	# have shown -- useful when testing announcements on a PC.
	var nm := get_node_or_null("/root/NotificationManager")
	if nm == null:
		push_warning("AnnouncementAlerts: NotificationManager autoload not found; announcements will not raise phone notifications.")
		return
	nm.notifications_updated.connect(_on_notifications_updated)

	if OS.get_name() != "Android" and OS.get_name() != "iOS":
		return   # editor / desktop: no tray to post to

	_scheduler = _new_plugin_object("NotificationScheduler") as Node
	if _scheduler == null:
		push_warning("AnnouncementAlerts: Notification Scheduler plugin not installed; announcements will not raise phone notifications.")
		return
	add_child(_scheduler)

	if _scheduler.has_signal("initialization_completed") and _scheduler.has_method("initialize"):
		_scheduler.call("initialize")
		var timer := get_tree().create_timer(3.0)
		await _first_of(_scheduler.initialization_completed, timer.timeout)
	elif _scheduler.has_method("initialize"):
		_scheduler.call("initialize")

	_create_channel()
	_ready_to_use = true


## Called every time NotificationManager finishes a poll.
func _on_notifications_updated(notifications: Array, _unread_count: int) -> void:
	# First callback after launch only records what already existed, so old
	# announcements are not replayed as if they were new.
	if not _primed:
		for n in notifications:
			_known_ids[str(n.get("notification_id"))] = true
		_primed = true
		return

	# Oldest first, so a batch arrives in the order it was posted.
	var fresh: Array = []
	for n in notifications:
		var nid := str(n.get("notification_id"))
		if _known_ids.has(nid):
			continue
		_known_ids[nid] = true
		if _is_announcement(n) and not bool(n.get("is_read", false)):
			fresh.append(n)
	fresh.reverse()

	for n in fresh:
		_announce(n)


## The backend's notification "type" has varied across versions, so this
## accepts any of the spellings rather than failing silently on a rename.
func _is_announcement(n: Dictionary) -> bool:
	var t := String(n.get("type", "")).to_lower()
	return t in ["announcement", "announcements", "admin_announcement"]


func _announce(n: Dictionary) -> void:
	var title := String(n.get("title", "")).strip_edges()
	if title == "":
		title = "SILONG announcement"
	var body := String(n.get("message", n.get("body", ""))).strip_edges()
	if body == "":
		body = "Open SILONG to read it."

	if not _ready_to_use:
		# Editor / plugin missing: say what would have been shown, so this
		# can be tested without building an APK.
		print("[AnnouncementAlerts] would notify: %s — %s" % [title, body])
		return

	# delay 0 means "show now".
	_schedule(ID_BASE + _slot, title, body, 0)
	_slot = (_slot + 1) % ID_SLOTS


# ---------------- plugin glue (mirrors TreeReminder.gd) ----------------

func _schedule(id: int, title: String, content: String, delay_seconds: int) -> void:
	var data = _new_plugin_object("NotificationData")
	if data == null:
		return
	data.call("set_id", id)
	data.call("set_channel_id", CHANNEL_ID)
	data.call("set_title", title)
	data.call("set_content", content)
	data.call("set_delay", delay_seconds)
	_scheduler.call("cancel", id)       # replace, never stack duplicates
	_scheduler.call("schedule", data)


func _create_channel() -> void:
	var channel = _new_plugin_object("NotificationChannel")
	if channel == null or not _scheduler.has_method("create_notification_channel"):
		return
	channel.call("set_id", CHANNEL_ID)
	channel.call("set_name", "Announcements")
	channel.call("set_description", "News and updates from the SILONG team")
	var importance = _enum_value("NotificationChannel", "Importance", "HIGH")
	if importance == null:
		importance = _enum_value("NotificationChannel", "Importance", "DEFAULT")
	if importance != null and channel.has_method("set_importance"):
		channel.call("set_importance", importance)
	_scheduler.call("create_notification_channel", channel)


func _find_class_path(cls: String) -> String:
	for info in ProjectSettings.get_global_class_list():
		if info.get("class", "") == cls:
			return info.get("path", "")
	return ""


func _new_plugin_object(cls: String) -> Object:
	var path := _find_class_path(cls)
	if path == "":
		return null
	# loaded, not script: every Object already has a "script" property and
	# a local of that name shadows it.
	var loaded = load(path)
	return loaded.new() if loaded != null else null


func _enum_value(cls: String, enum_name: String, key: String):
	var path := _find_class_path(cls)
	if path == "":
		return null
	var loaded = load(path)
	if loaded == null:
		return null
	var consts: Dictionary = loaded.get_script_constant_map()
	var e = consts.get(enum_name)
	if typeof(e) == TYPE_DICTIONARY:
		return e.get(key)
	return null


## Waits for whichever of two signals fires first.
func _first_of(a: Signal, b: Signal) -> void:
	var done := [false]
	var finish := func(_x = null): done[0] = true
	a.connect(finish, CONNECT_ONE_SHOT)
	b.connect(finish, CONNECT_ONE_SHOT)
	while not done[0]:
		await get_tree().process_frame
