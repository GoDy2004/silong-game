# CASE-009  Timers Stopped on the Replaced Device
# Module: Registration and Login       Function: Single Device Session
#
# The same account is signed in on another device, so this device's
# session is replaced.
# Expected: the automatic save and the coin synchronisation stop here.
#
# If they kept running, this device would go on writing its own copy of
# the farm over the one the new device is saving, and whichever wrote
# last would win. The server refuses those requests (CASE-008), but the
# timers have to stop as well or every tick spams a failure.
#
#   godot --headless --path . --script res://tests/CASE_009.gd

extends SceneTree

const T := preload("res://tests/t.gd")

var _ran := false


func _process(_delta: float) -> bool:
	if _ran:
		return false
	_ran = true

	var t := T.Runner.new("CASE_009")
	var farm := T.Farm.new(root)
	var p = farm.player

	# the handler finds the player through this group, so the group
	# membership is part of what makes the stop work at all
	var in_group: Array = get_nodes_in_group("player")
	t.check("the player is in the group the handler looks in",
		in_group.has(p))

	t.check("the farm has an autosave timer", p.autosave_timer != null)
	t.check("and a coin synchronisation timer", p.coin_sync_timer != null)
	t.equal("the farm is saved every five seconds", p.AUTOSAVE_INTERVAL, 5.0)
	t.equal("and the coins are checked every five seconds", p.COIN_SYNC_INTERVAL, 5.0)

	p.autosave_timer.start()
	p.coin_sync_timer.start()
	t.check("both are running while the player is playing",
		not p.autosave_timer.is_stopped() and not p.coin_sync_timer.is_stopped())

	# --- the account is signed in elsewhere ---
	var ui := _find_ui_controller(farm.scene)
	t.check("the screen controller is in the scene", ui != null)

	if ui != null:
		ui._on_session_replaced("Someone signed in to this account on another device.")

		t.check("the automatic save has stopped", p.autosave_timer.is_stopped())
		t.check("the coin synchronisation has stopped", p.coin_sync_timer.is_stopped())

	quit(t.finish("CASE-009: a replaced session stops the autosave and coin timers"))
	return true


func _find_ui_controller(scene: Node) -> Node:
	for child in scene.get_children():
		var s = child.get_script()
		if s != null and str(s.resource_path).ends_with("UIController.gd"):
			return child
		var deeper := _find_ui_controller(child)
		if deeper != null:
			return deeper
	return null
