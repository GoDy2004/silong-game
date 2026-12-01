# INT-006  Game Mechanics  →  Tree Growth
# Process: Player completes a rewarded advertisement
#
# Expected: the remaining wait is cleared and the tree continues towards
# being ready to harvest.
#
# THE SEAM. The advertisement belongs to the reward system and the
# countdown to the tree. They meet at apply_ad_boost(): the reward system
# does not reach into the tree's timers itself, it asks the tree to skip
# whatever it is waiting on, and the tree decides what that means. A tree
# waiting to grow skips a stage; a grown tree waiting for its first leaf
# starts dropping. This test drives both through the same call.
#
#   godot --headless --path . --script res://tests/INT_006.gd

extends SceneTree

const T := preload("res://tests/t.gd")

var _ran := false


func _process(_delta: float) -> bool:
	if _ran:
		return false
	_ran = true

	var t := T.Runner.new("INT_006")
	var farm := T.Farm.new(root)

	# ---------- a young tree, watered, counting down ----------
	var plot := farm.free_plot(0)
	farm.make_soil(plot)
	var tree := farm.put_tree_on(plot)
	tree.is_fully_grown = false
	tree.current_stage = 0
	tree.water_tree()

	t.check("the tree is waiting on the clock", tree.is_waiting_for_time())
	t.check("with time still to run", tree.waiting_seconds_left() > 0.0)
	t.equal("and the badge above it says so", tree.waiting_label(), "Growing")

	var stage_before: int = tree.current_stage

	# ---------- the advertisement finishes ----------
	var skipped: bool = tree.apply_ad_boost()

	# ---------- THE HAND-OFF ----------
	t.check("the reward system is told the skip was applied", skipped)
	t.check("the wait is cleared", not tree.is_waiting_for_time())
	t.equal("nothing is left on the clock", tree.waiting_seconds_left(), 0.0)

	# ---------- and the tree carried on rather than stopping ----------
	t.check("the tree advanced a stage", tree.current_stage > stage_before)
	t.check("the countdown it was running was stopped, not left behind",
		tree.growth_timer.is_stopped())

	# Each stage is paid for with its own watering: growing clears the
	# flag, whether the stage was reached by waiting or by skipping. So
	# the advertisement buys the player the TIME, not the water -- it
	# cannot be used to grow a tree nobody tends.
	t.check("the tree needs watering again for the stage after this one",
		tree.needs_water())
	t.check("which is the same rule as when the wait is simply sat out",
		not tree.is_watered)

	# ---------- a grown tree waiting for its first leaf, same call ----------
	var second := farm.free_plot(1)
	farm.make_soil(second)
	var grown := farm.put_tree_on(second)
	grown.is_fully_grown = true
	grown.water_tree()

	t.check("a grown tree waits for its first leaf", grown.is_warming_up)
	t.equal("with its own badge", grown.waiting_label(), "First leaf")

	t.check("the same call skips that wait too", grown.apply_ad_boost())
	t.check("and it starts dropping leaves", not grown.leaf_timer.is_stopped())
	t.check("so it is no longer waiting", not grown.is_waiting_for_time())

	# ---------- nothing to skip, nothing given ----------
	var third := farm.free_plot(2)
	farm.make_soil(third)
	var idle := farm.put_tree_on(third)
	idle.is_fully_grown = false
	idle.is_watered = false

	t.check("an unwatered tree is waiting on the player, not the clock",
		not idle.is_waiting_for_time())
	t.check("so the advertisement skips nothing", not idle.apply_ad_boost())

	quit(t.finish("INT-006: a rewarded advertisement clears the wait and the tree carries on"))
	return true
