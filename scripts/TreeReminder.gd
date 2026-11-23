extends Node

# ============================================================
# SILONG — PHONE REMINDERS ("Your trees need water!")
#
# Shows a notification on the player's phone AFTER they leave the game,
# even when the app is fully closed. When they come back, pending
# reminders are cancelled so they never get a stale one.
#
# HOW IT WORKS
#   These are LOCAL notifications: when the player leaves, the game asks
#   Android to show a message at a set time. Android shows it even if
#   SILONG is closed or the phone restarted. No server, no internet and
#   no Firebase needed.
#
# REQUIRES the free "Notification Scheduler" plugin (see setup guide).
# Without it (e.g. in the Godot editor on your PC) this script does
# nothing, so it's safe to add now.
#
# SETUP
#   1. Open game.tscn > Add Child Node > Node > rename TreeReminder.
#   2. Drag this script onto it.
#   3. For your defense demo, tick "Demo Mode" in the Inspector so the
#      reminder arrives 1 minute after closing instead of 2 hours.
# ============================================================

## Minutes after leaving before the "trees need water" reminder.
@export var thirsty_delay_minutes := 120
## Hours after leaving before the "come back" reminder.
@export var comeback_delay_hours := 24
## Demo: reminders arrive after 60 s / 120 s instead.
@export var demo_mode := false
## Android drawable name for the status-bar icon. Android REFUSES a
## notification whose small icon doesn't resolve — and the plugin's
## receiver CRASHES the app when that happens, so this must be right.
## Type the name only: no "res://", no ".png", no spaces.
@export var small_icon_name := "ic_silong_notification"
## Diagnostic. ON uses "splash_drawable", a drawable Godot's own Android
## template always ships. If reminders work with this ON but fail with it
## OFF, your ic_silong_notification.png never made it into the build.
@export var use_builtin_test_icon := false
## Shows on-screen messages about what the reminder system is doing.
## Leave ON while testing on the phone, turn OFF before the final build.
@export var debug_toasts := true
## Fires a test notification this many seconds after the game starts,
## WITHOUT needing to close the app. 0 = off. Try 15 while testing.
@export var test_after_seconds := 0

const CHANNEL_ID := "silong_reminders"
const ID_THIRSTY := 101
const ID_COMEBACK := 102

var _scheduler: Node = null
var _ready_to_use := false
var _scheduled := false


## Prints to the Godot console AND shows a toast on the phone, because on
## a phone the console is invisible — which is why a silent failure here
## is so hard to chase.
func _say(text: String) -> void:
	print("[TreeReminder] ", text)
	if debug_toasts:
		var t := get_node_or_null("/root/Toast")
		if t != null and t.has_method("show_message"):
			t.show_message("Reminder: " + text)


func _ready() -> void:
	if OS.get_name() != "Android" and OS.get_name() != "iOS":
		return   # editor / desktop: nothing to do

	_scheduler = _new_plugin_object("NotificationScheduler") as Node
	if _scheduler == null:
		_say("plugin NOT found (is it enabled in Project Settings > Plugins?)")
		return
	add_child(_scheduler)
	_say("plugin found")

	if _scheduler.has_signal("initialization_completed") and _scheduler.has_method("initialize"):
		_scheduler.call("initialize")
		# Don't hang forever if the signal never comes.
		var timer := get_tree().create_timer(3.0)
		await _first_of(Signal(_scheduler, "initialization_completed"), timer.timeout)
	elif _scheduler.has_method("initialize"):
		_scheduler.call("initialize")

	_create_channel()
	await _ask_permission()
	_ready_to_use = true

	# The player is in the game right now, so clear anything pending.
	_cancel_all()
	_say("ready")

	# Optional: prove the whole chain works without closing the app.
	if test_after_seconds > 0:
		_schedule(999, "SILONG test", "If you can read this, reminders work.", test_after_seconds)
		_say("test notification in %ds" % test_after_seconds)


# ---------------- Leaving / returning ----------------

func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_CLOSE_REQUEST:
			_schedule_all()
		NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_APPLICATION_FOCUS_IN:
			_cancel_all()


func _exit_tree() -> void:
	# Logging out or changing scene also counts as leaving.
	_schedule_all()


func _schedule_all() -> void:
	if not _ready_to_use or _scheduled:
		return
	# Scheduling into a denied permission is not harmful, but it makes the
	# game believe it is reminding people when it is not - and that would
	# quietly overstate the feature in the evaluation.
	if permission_state == "denied":
		_say("skipping reminders - notifications are turned off")
		return
	_scheduled = true

	var tree_count := 0
	var thirsty := 0
	var player: Node = null
	if is_inside_tree():
		player = get_tree().get_first_node_in_group("player")
	if player != null and "planted_trees" in player:
		for data in player.planted_trees.values():
			var node = data.get("node")
			if node != null and is_instance_valid(node):
				tree_count += 1
				if node.has_method("needs_water") and node.needs_water():
					thirsty += 1

	var thirsty_delay := 60 if demo_mode else thirsty_delay_minutes * 60
	var comeback_delay := 120 if demo_mode else comeback_delay_hours * 3600

	_say("leaving — %d trees, %d thirsty" % [tree_count, thirsty])

	if tree_count > 0:
		var body := "Your trees need water! Come back and water them so they keep growing."
		if thirsty > 0:
			body = "%d of your trees are thirsty! Water them to keep the leaves falling." % thirsty
		_schedule(ID_THIRSTY, "Your trees need water 💧", body, thirsty_delay)
	else:
		_schedule(ID_THIRSTY, "Your farm is waiting 🌱", "Plant a seed today. Every tree brings a real sapling closer!", thirsty_delay)

	_schedule(ID_COMEBACK, "SILONG misses you 🌳", "Your weekly tasks are waiting. You play, we plant!", comeback_delay)
	_say("scheduled in %ds" % thirsty_delay)


func _cancel_all() -> void:
	_scheduled = false
	if not _ready_to_use:
		return
	for id in [ID_THIRSTY, ID_COMEBACK]:
		_scheduler.call("cancel", id)


# ---------------- Plugin calls ----------------

func _schedule(id: int, title: String, content: String, delay_seconds: int) -> void:
	var data = _new_plugin_object("NotificationData")
	if data == null:
		_say("NotificationData class missing — plugin version mismatch")
		return
	data.call("set_id", id)
	data.call("set_channel_id", CHANNEL_ID)
	data.call("set_title", title)
	data.call("set_content", content)
	data.call("set_delay", delay_seconds)
	# Strip whitespace/newlines and any path or extension someone pasted in.
	# A stray space makes Android's getIdentifier() return 0, which means
	# "no icon", which makes the plugin's receiver throw and kill the app.
	var icon := _clean_icon_name()
	if icon != "" and data.has_method("set_small_icon_name"):
		data.call("set_small_icon_name", icon)
		_say("icon [%s]" % icon)   # brackets make hidden spaces visible
	elif icon == "":
		_say("no small icon set — Android will drop the notification")
	_scheduler.call("cancel", id)       # replace, never stack duplicates
	_scheduler.call("schedule", data)


func _create_channel() -> void:
	var channel = _new_plugin_object("NotificationChannel")
	if channel == null or not _scheduler.has_method("create_notification_channel"):
		return
	channel.call("set_id", CHANNEL_ID)
	channel.call("set_name", "Tree reminders")
	channel.call("set_description", "Reminds you when your trees need water")
	var importance = _enum_value("NotificationChannel", "Importance", "DEFAULT")
	if importance != null and channel.has_method("set_importance"):
		channel.call("set_importance", importance)
	_scheduler.call("create_notification_channel", channel)


const POST_NOTIF := "android.permission.POST_NOTIFICATIONS"


## Where the notification permission actually stands. Readable from
## anywhere, so the game can tell the player why reminders are silent
## instead of guessing.
##   "unknown"      - not checked yet
##   "not required" - Android 12 or lower: the permission does not exist
##   "granted"      - the player allowed notifications
##   "denied"       - the player refused, or the system never asked
var permission_state : String = "unknown"


## True when the permission is in place, or not needed on this Android.
func has_permission() -> bool:
	# The plugin knows the Android version and answers "true" on versions
	# below 13, where POST_NOTIFICATIONS does not exist at all. Prefer it.
	if _scheduler != null and _scheduler.has_method("has_post_notifications_permission"):
		return bool(_scheduler.call("has_post_notifications_permission"))
	# Fall back to Godot's own list, which only ever contains runtime
	# permissions the player has actually granted.
	return POST_NOTIF in OS.get_granted_permissions()


## Android 13 (API 33) made notifications a runtime permission. On
## Android 12 and lower there is NO such permission and notifications are
## allowed by default, which is why a clean install can show no prompt at
## all and still deliver reminders. That is correct behaviour, not a bug,
## and the state below records which case this device is in.
##
## The previous version fired the request and moved on without ever
## checking the answer, so a refusal looked identical to a grant and the
## game went on scheduling reminders Android was silently dropping.
func _ask_permission() -> void:
	if OS.get_name() != "Android":
		permission_state = "not required"
		return

	if has_permission():
		# Either granted, or this Android has no such permission.
		permission_state = "granted" if POST_NOTIF in OS.get_granted_permissions() \
			else "not required"
		_say("notifications allowed (%s)" % permission_state)
		return

	_say("asking for notification permission")
	if _scheduler != null and _scheduler.has_method("request_post_notifications_permission"):
		_scheduler.call("request_post_notifications_permission")
	else:
		# Godot's own request works without the plugin and shows the same
		# system dialog.
		OS.request_permission(POST_NOTIF)

	# The dialog is answered by the player, so the result is not ready on
	# the next line. Re-check for a few seconds rather than assuming.
	for _i in range(20):
		await get_tree().create_timer(0.5).timeout
		if has_permission():
			permission_state = "granted"
			_say("notification permission granted")
			return

	permission_state = "denied"
	_say("notifications are OFF - reminders will not appear")


## Turns whatever is in the Inspector into a bare Android drawable name.
## "  res://assets/ic_silong_notification.png " -> "ic_silong_notification"
func _clean_icon_name() -> String:
	if use_builtin_test_icon:
		return "splash_drawable"
	var n := small_icon_name.strip_edges()
	n = n.replace("\n", "").replace("\t", "").replace("\r", "")
	if n.contains("/"):
		n = n.get_file()
	if n.contains("."):
		n = n.get_basename()
	return n.strip_edges()


# ---------------- Helpers ----------------
# The plugin's classes are looked up by name at runtime so this script
# still compiles when the plugin isn't installed.

func _find_class_path(cls: String) -> String:
	# 1. registered class_name (how the plugin normally exposes these)
	for info in ProjectSettings.get_global_class_list():
		if info.get("class", "") == cls:
			return info.get("path", "")

	# 2. fall back to hunting through addons/, in case this version of the
	#    plugin ships the scripts without a class_name.
	var dir := DirAccess.open("res://addons")
	if dir == null:
		return ""
	for folder in dir.get_directories():
		for candidate in [
			"res://addons/%s/%s.gd" % [folder, cls],
			"res://addons/%s/scripts/%s.gd" % [folder, cls],
			"res://addons/%s/src/%s.gd" % [folder, cls],
		]:
			if ResourceLoader.exists(candidate):
				return candidate
	return ""


func _new_plugin_object(cls: String) -> Object:
	# Some builds register the scheduler as an engine singleton instead.
	if cls == "NotificationScheduler" and Engine.has_singleton(cls):
		return Engine.get_singleton(cls)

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
	var finish := func(): done[0] = true
	a.connect(finish, CONNECT_ONE_SHOT)
	b.connect(finish, CONNECT_ONE_SHOT)
	while not done[0]:
		await get_tree().process_frame
