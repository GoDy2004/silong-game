# CASE-038  Sprinting While the Button Is Ready
# Module: Game Mechanics               Function: Sprint
#
# Player taps the sprint button while it is ready.
# Expected: the player moves faster for the length of the sprint and the
# button begins recharging.
#
#   godot --headless --path . --script res://tests/CASE_038.gd

extends SceneTree

const T := preload("res://tests/t.gd")

var _ran := false


func _process(_delta: float) -> bool:
	if _ran:
		return false
	_ran = true

	var t := T.Runner.new("CASE_038")
	var farm := T.Farm.new(root)
	var p = farm.player

	t.check("the button is ready to begin with", p.can_sprint())
	t.check("and the player is not sprinting", not p.is_sprinting())

	# --- the button is tapped ---
	var started: bool = p.start_sprint()

	t.check("the sprint starts", started)
	t.check("the player is now sprinting", p.is_sprinting())
	t.equal("a sprint lasts twenty seconds", p.SPRINT_DURATION, 20.0)
	t.near("with the full twenty seconds left at the moment it starts",
		p.sprint_seconds_left(), 20.0, 0.5)

	t.equal("the sprint multiplies the walking speed by 1.75",
		p.SPRINT_MULTIPLIER, 1.75)
	t.check("so the sprinting speed is faster than walking",
		p.SPEED * p.SPRINT_MULTIPLIER > p.SPEED)

	# --- and the button is no longer ready ---
	t.check("the button cannot be tapped again", not p.can_sprint())

	# the recharge is timed from when the sprint ENDS, so the real gap
	# between two sprints is the full minute rather than forty seconds
	t.equal("the recharge lasts a minute", p.SPRINT_COOLDOWN, 60.0)
	t.near("and it is counted from the end of the sprint, not the start",
		p._sprint_ready_at - p._sprint_until, 60.0, 0.001)

	quit(t.finish("CASE-038: tapping sprint speeds the player up and starts the recharge"))
	return true
