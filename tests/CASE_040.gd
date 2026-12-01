# CASE-040  The Sprint Runs Out While Still Moving
# Module: Game Mechanics               Function: Sprint
#
# The length of the sprint elapses while the player is still moving.
# Expected: the speed returns to normal without the player stopping, and
# the button starts recharging.
#
#   godot --headless --path . --script res://tests/CASE_040.gd

extends SceneTree

const T := preload("res://tests/t.gd")

var _ran := false
var _sprint_signal_states: Array = []


func _process(_delta: float) -> bool:
	if _ran:
		return false
	_ran = true

	var t := T.Runner.new("CASE_040")
	var farm := T.Farm.new(root)
	var p = farm.player

	p.sprint_changed.connect(_on_sprint_changed)

	# --- the player is sprinting and still walking ---
	p.start_sprint()
	p.velocity = Vector2(p.SPEED * p.SPRINT_MULTIPLIER, 0.0)

	t.check("the player is sprinting", p.is_sprinting())
	t.check("and is moving", p.velocity.length() > 0.0)
	t.equal("the panel was told the sprint began",
		_sprint_signal_states.size() > 0 and _sprint_signal_states[0], true)

	# --- the twenty seconds run out mid-stride. Both clocks move back
	#     together, because that is what twenty seconds passing does to
	#     them: the sprint ends and the full minute begins from there. ---
	p._sprint_until -= p.SPRINT_DURATION + 0.01
	p._sprint_ready_at -= p.SPRINT_DURATION + 0.01

	t.check("the sprint has ended", not p.is_sprinting())
	t.equal("with nothing left on it", p.sprint_seconds_left(), 0.0)

	# the watcher that notices this lives in _process rather than
	# _physics_process, so a tool animation cannot delay it
	p._process(0.016)

	t.check("the panel was told the sprint ended",
		_sprint_signal_states.size() >= 2 and _sprint_signal_states[1] == false)
	t.check("the player is still moving -- they were not stopped",
		p.velocity.length() > 0.0)

	# --- and the recharge is now running ---
	t.check("the button is recharging", not p.can_sprint())
	t.check("with time on the clock", p.sprint_cooldown_remaining() > 0.0)
	t.near("close to the full minute, since the recharge starts at the end",
		p.sprint_cooldown_remaining(), 60.0, 1.0)

	quit(t.finish("CASE-040: the sprint ends mid-stride and the recharge begins"))
	return true


func _on_sprint_changed(active: bool, _duration: float, _cooldown: float) -> void:
	_sprint_signal_states.append(active)
