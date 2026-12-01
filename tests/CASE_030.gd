# CASE-030  A Grown Tree Drops Again on Its Own
# Module: Game Mechanics               Function: Collect Leaves and Fruit
#
# A fully grown tree is left alone for longer than the interval between
# drops.
# Expected: another leaf appears beneath it without the player doing
# anything.
#
#   godot --headless --path . --script res://tests/CASE_030.gd

extends SceneTree

const T := preload("res://tests/t.gd")

var _ran := false


func _process(_delta: float) -> bool:
	if _ran:
		return false
	_ran = true

	var t := T.Runner.new("CASE_030")
	var farm := T.Farm.new(root)

	var plot := farm.free_plot(0)
	farm.make_soil(plot)
	var tree := farm.put_tree_on(plot)

	tree.is_fully_grown = true
	tree.water_tree()
	tree.is_warming_up = false
	tree.start_dropping_leaves()

	t.equal("a leaf is due every ten seconds", tree.LEAF_INTERVAL, 10.0)
	t.equal("and the tree's own timer is set to that",
		tree.leaf_timer.wait_time, tree.LEAF_INTERVAL)
	t.check("the timer is running", not tree.leaf_timer.is_stopped())
	t.check("and it keeps running rather than firing once",
		not tree.leaf_timer.one_shot)

	var leaves_before := _loose_leaves(farm)

	# --- ten seconds pass with nobody touching the tree ---
	tree._on_leaf_timer_timeout()

	var leaves_after := _loose_leaves(farm)
	t.equal("a leaf has appeared beneath the tree", leaves_after, leaves_before + 1)

	# --- and again on the next interval ---
	tree._on_leaf_timer_timeout()
	t.equal("and another on the one after that", _loose_leaves(farm), leaves_before + 2)

	# --- a watering buys five minutes of this, so thirty leaves ---
	t.equal("which comes to thirty leaves per watering",
		int(tree.WATER_DECAY_SECONDS / tree.LEAF_INTERVAL), 30)

	quit(t.finish("CASE-030: a watered, grown tree drops another leaf on its own"))
	return true


## Counts the loose leaf nodes lying on the farm.
func _loose_leaves(farm) -> int:
	var n := 0
	for child in farm.scene.get_children():
		if child.get_script() != null and str(child.get_script().resource_path).contains("eaf"):
			n += 1
		elif child.name.to_lower().contains("leaf") or child.name.to_lower().contains("apple"):
			n += 1
	return n
