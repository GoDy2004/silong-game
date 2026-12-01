# CASE-041  Skipping a Tree's Wait with a Rewarded Advertisement
# Module: Game Mechanics               Function: Watch Rewarded Advertisement
#
# Player watches a rewarded advertisement while standing on a tree that
# is waiting to grow.
# Expected: the wait is skipped and the tree moves on at once.
#
#   godot --headless --path . --script res://tests/CASE_041.gd

extends SceneTree

const T := preload("res://tests/t.gd")

var _ran := false


func _process(_delta: float) -> bool:
	if _ran:
		return false
	_ran = true

	var t := T.Runner.new("CASE_041")
	var farm := T.Farm.new(root)

	var plot := farm.free_plot(0)
	farm.make_soil(plot)
	var tree := farm.put_tree_on(plot)
	farm.stand_on(plot)

	# --- a young tree, watered, counting down to its next stage ---
	tree.is_fully_grown = false
	tree.current_stage = 0
	tree.water_tree()

	t.check("the tree is waiting for time to pass", tree.is_waiting_for_time())
	t.check("with seconds left on the clock", tree.waiting_seconds_left() > 0.0)
	t.equal("and the badge above it says so", tree.waiting_label(), "Growing")
	var stage_before: int = tree.current_stage

	# --- the advertisement is watched ---
	var skipped: bool = tree.apply_ad_boost()

	t.check("the wait was skipped", skipped)
	t.check("the tree is no longer waiting", not tree.is_waiting_for_time())
	t.check("it moved on a stage", tree.current_stage > stage_before)
	t.check("and the growth clock was stopped rather than left running",
		tree.growth_timer.is_stopped())

	# --- a tree waiting for its first leaf can be skipped the same way ---
	var second_plot := farm.free_plot(1)
	farm.make_soil(second_plot)
	var grown := farm.put_tree_on(second_plot)
	grown.is_fully_grown = true
	grown.water_tree()

	t.check("a grown tree waits for its first leaf", grown.is_warming_up)
	t.equal("and the badge says so", grown.waiting_label(), "First leaf")

	var skipped_leaf: bool = grown.apply_ad_boost()
	t.check("that wait is skipped too", skipped_leaf)
	t.check("and it starts dropping", not grown.leaf_timer.is_stopped())

	quit(t.finish("CASE-041: a rewarded advertisement skips what the tree is waiting on"))
	return true
