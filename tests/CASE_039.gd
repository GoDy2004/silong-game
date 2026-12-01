# CASE-039  Tapping Sprint While It Is Recharging
# Module: Game Mechanics               Function: Sprint
#
# Player taps the sprint button while it is still recharging.
# Expected: nothing happens and the time remaining is shown.
#
#   godot --headless --path . --script res://tests/CASE_039.gd

extends SceneTree

const T := preload("res://tests/t.gd")

var _ran := false


func _process(_delta: float) -> bool:
	if _ran:
		return false
	_ran = true

	var t := T.Runner.new("CASE_039")
	var farm := T.Farm.new(root)
	var p = farm.player

	p.start_sprint()
	t.check("the player is sprinting", p.is_sprinting())

	# --- tapped again while still running ---
	var again: bool = p.start_sprint()
	t.check("a second tap during the sprint does nothing", not again)

	# --- twenty seconds pass, so the sprint ends and the recharge begins.
	#     Both clocks are moved back together, which is what the passing of
	#     time does to them; moving only one would invent a state the game
	#     never reaches. ---
	p._sprint_until -= p.SPRINT_DURATION + 0.01
	p._sprint_ready_at -= p.SPRINT_DURATION + 0.01

	t.check("the sprint has ended", not p.is_sprinting())
	t.check("but the button is still recharging", not p.can_sprint())

	# --- tapped during the recharge ---
	var during: bool = p.start_sprint()
	t.check("a tap during the recharge does nothing", not during)
	t.check("the player did not start sprinting", not p.is_sprinting())

	# --- and the bar has something to draw ---
	var left: float = p.sprint_cooldown_remaining()
	t.check("there is time remaining to show  (got %.1f s)" % left, left > 0.0)
	t.check("which is no more than the full minute", left <= p.SPRINT_COOLDOWN)
	t.equal("and the bar knows the full length to draw against",
		p.sprint_cooldown_total(), 60.0)

	# --- once the minute runs out the button comes back ---
	p._sprint_ready_at -= p.SPRINT_COOLDOWN + 0.01
	t.check("the button is ready again", p.can_sprint())
	t.equal("with nothing left on the clock", p.sprint_cooldown_remaining(), 0.0)
	t.check("and it works", p.start_sprint())

	quit(t.finish("CASE-039: the sprint button does nothing while it is recharging"))
	return true
