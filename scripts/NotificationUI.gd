extends Control

## Attached to CanvasLayer/NotificationUI in game.tscn.
## Renders the bell button + unread badge + dropdown list, driven entirely
## by NotificationManager's state. Notification rows are built at runtime
## so no per-item scene nodes are needed.

@onready var notif_button: Button = $NotifButton
@onready var badge_label: Label = $NotifButton/BadgeLabel
@onready var notif_panel: Panel = $NotifPanel
@onready var list_container: VBoxContainer = $NotifPanel/ScrollContainer/List
@onready var close_button: Button = $NotifPanel/Header/CloseButton
@onready var mark_all_button: Button = $NotifPanel/Header/MarkAllButton


func _ready() -> void:
	notif_panel.visible = false

	notif_button.pressed.connect(_on_bell_pressed)
	close_button.pressed.connect(_on_close_pressed)
	mark_all_button.pressed.connect(_on_mark_all_pressed)

	NotificationManager.notifications_updated.connect(_on_notifications_updated)

	_update_badge(NotificationManager.unread_count)
	_rebuild_list(NotificationManager.notifications)

	# Kick off a fetch as soon as the game scene (and this UI) is ready.
	NotificationManager.fetch_notifications()


func _on_bell_pressed() -> void:
	notif_panel.visible = not notif_panel.visible
	if notif_panel.visible:
		NotificationManager.fetch_notifications()


func _on_close_pressed() -> void:
	notif_panel.visible = false


func _on_mark_all_pressed() -> void:
	NotificationManager.mark_all_read()


func _on_notifications_updated(notifications: Array, unread_count: int) -> void:
	_update_badge(unread_count)
	_rebuild_list(notifications)


func _update_badge(count: int) -> void:
	badge_label.visible = count > 0
	badge_label.text = str(count) if count <= 99 else "99+"


func _rebuild_list(notifications: Array) -> void:
	for child in list_container.get_children():
		child.queue_free()

	if notifications.is_empty():
		var empty_label := Label.new()
		empty_label.text = "No notifications yet."
		empty_label.modulate = Color(1, 1, 1, 0.6)
		empty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		list_container.add_child(empty_label)
		return

	for n in notifications:
		list_container.add_child(_build_notification_row(n))


func _build_notification_row(n: Dictionary) -> Control:
	var row := PanelContainer.new()
	var style := StyleBoxFlat.new()
	# is_read comes from the backend as JSON (parsed to float 0.0/1.0) for
	# fetched notifications, but as a plain int (0/1) after our own optimistic
	# local updates in NotificationManager. bool() safely handles both.
	var is_read: bool = bool(n.get("is_read"))
	style.bg_color = Color(1, 1, 1, 0.05) if is_read else Color(0.3, 0.65, 0.35, 0.22)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	style.corner_radius_top_left = 6
	style.corner_radius_top_right = 6
	style.corner_radius_bottom_right = 6
	style.corner_radius_bottom_left = 6
	row.add_theme_stylebox_override("panel", style)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 2)
	row.add_child(vbox)

	var title_label := Label.new()
	title_label.text = _icon_for_type(str(n.get("type", ""))) + " " + str(n.get("title", ""))
	title_label.add_theme_font_size_override("font_size", 14)
	title_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	vbox.add_child(title_label)

	var message_label := Label.new()
	message_label.text = str(n.get("message", ""))
	message_label.add_theme_font_size_override("font_size", 12)
	message_label.modulate = Color(1, 1, 1, 0.85)
	message_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	vbox.add_child(message_label)

	var time_label := Label.new()
	time_label.text = str(n.get("created_at", "")).substr(0, 16).replace("T", "  ")
	time_label.add_theme_font_size_override("font_size", 10)
	time_label.modulate = Color(1, 1, 1, 0.5)
	vbox.add_child(time_label)

	if not is_read:
		var mark_button := Button.new()
		mark_button.text = "Mark as read"
		mark_button.add_theme_font_size_override("font_size", 10)
		var notif_id = n.get("notification_id")
		mark_button.pressed.connect(func(): NotificationManager.mark_read(notif_id))
		vbox.add_child(mark_button)

	return row


func _icon_for_type(type: String) -> String:
	match type:
		"announcement":
			return "📢"
		"achievement_unlocked":
			return "🏆"
		"badge_earned":
			return "🎖️"
		"rank_up":
			return "⭐"
		"weekly_task_completed":
			return "✅"
		"purchase_approved":
			return "💰"
		"purchase_rejected":
			return "⚠️"
		"sponsorship_completed":
			return "🌱"
		_:
			return "🔔"
