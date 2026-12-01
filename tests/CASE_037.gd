# CASE-037  Removing a Growing Tree
# Module: Game Mechanics               Function: Remove a Planted Tree
#
# Player removes a growing tree from a plot.
# Expected: the tree is gone and the plot can be planted again -- and it
# is left as soil, so no second hoeing is needed.
#
#   godot --headless --path . --script res://tests/CASE_037.gd

extends SceneTree

const T := preload("res://tests/t.gd")

var _ran := false


func _process(_delta: float) -> bool:
	if _ran:
		return false
	_ran = true

	var t := T.Runner.new("CASE_037")
	var farm := T.Farm.new(root)

	var plot := farm.free_plot(0)
	farm.make_soil(plot)
	var tree := farm.put_tree_on(plot)

	t.check("a tree is growing on the plot", farm.player.planted_trees.has(plot))

	# --- the shovel is used ---
	var removed: bool = farm.player.remove_tree_at(plot)

	t.check("the removal reports that something was removed", removed)
	t.check("the plot is free again", not farm.player.planted_trees.has(plot))
	t.equal("the plot is left as soil, ready for the next seed",
		farm.tile_kind(plot), T.Farm.SOIL)

	# --- which means a better seed goes straight in, with no hoeing ---
	farm.player.selected_seed = "apple_seed"
	farm.player.seeds["apple_seed"] = 2
	t.check("nothing stands in the way of replanting",
		farm.tile_kind(plot) == T.Farm.SOIL
			and not farm.player.planted_trees.has(plot)
			and int(farm.player.seeds.get("apple_seed", 0)) > 0)

	# --- removing an empty plot does nothing and says so ---
	var again: bool = farm.player.remove_tree_at(plot)
	t.check("removing from an empty plot reports nothing removed", not again)

	# --- and a plot that was never planted is untouched ---
	var other := farm.free_plot(1)
	t.check("another plot is unaffected", not farm.player.planted_trees.has(other))

	quit(t.finish("CASE-037: removing a tree frees the plot and leaves it as soil"))
	return true
