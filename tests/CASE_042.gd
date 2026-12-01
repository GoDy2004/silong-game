# CASE-042  Requesting an Advertisement with Nothing to Skip
# Module: Game Mechanics               Function: Watch Rewarded Advertisement
#
# Player requests an advertisement while standing on a tree that has
# nothing left to skip.
# Expected: nothing is skipped and the player is not told that something
# was -- the tree can finish its countdown while the advertisement is
# still playing, and claiming a reward that was not given would be worse
# than giving none.
#
#   godot --headless --path . --script res://tests/CASE_042.gd

extends SceneTree

const T := preload("res://tests/t.gd")

var _ran := false


func _process(_delta: float) -> bool:
	if _ran:
		return false
	_ran = true

	var t := T.Runner.new("CASE_042")
	var farm := T.Farm.new(root)

	var plot := farm.free_plot(0)
	farm.make_soil(plot)
	var tree := farm.put_tree_on(plot)
	farm.stand_on(plot)

	# --- a tree that has not been watered is waiting for the player, not
	#     for the clock ---
	tree.is_fully_grown = false
	tree.is_watered = false

	t.check("the tree is not waiting on time", not tree.is_waiting_for_time())
	t.equal("so there is no countdown to show", tree.waiting_seconds_left(), 0.0)
	t.equal("and no badge above it", tree.waiting_label(), "")

	var stage_before: int = tree.current_stage
	var skipped: bool = tree.apply_ad_boost()

	t.check("nothing was skipped", not skipped)
	t.equal("the tree did not jump a stage", tree.current_stage, stage_before)
	t.check("and it still has not been watered", not tree.is_watered)

	# --- a tree that finished its countdown while the advertisement was
	#     still playing is the same case ---
	tree.is_fully_grown = true
	tree.is_warming_up = false
	tree.is_watered = false

	t.check("a finished tree is not waiting either", not tree.is_waiting_for_time())
	t.check("so the advertisement skips nothing", not tree.apply_ad_boost())

	# --- while a tree that IS waiting still gets its skip ---
	tree.is_fully_grown = false
	tree.current_stage = 0
	tree.water_tree()
	t.check("a waiting tree can still be skipped", tree.apply_ad_boost())

	quit(t.finish("CASE-042: an advertisement on a tree with nothing to skip gives nothing"))
	return true
