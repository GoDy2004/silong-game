# CASE-026  Watering a Plot With Nothing Planted
# Module: Game Mechanics               Function: Plant and Water Virtual Trees
#
# Player attempts to water a plot where nothing is planted.
# Expected: nothing happens and the player is told to stand on one of
# their trees.
#
#   godot --headless --path . --script res://tests/CASE_026.gd

extends SceneTree

const T := preload("res://tests/t.gd")

var _ran := false


func _process(_delta: float) -> bool:
	if _ran:
		return false
	_ran = true

	var t := T.Runner.new("CASE_026")
	var farm := T.Farm.new(root)

	var empty_plot := farm.free_plot(0)
	farm.make_soil(empty_plot)
	farm.stand_on(empty_plot)

	t.check("the plot is prepared but empty",
		not farm.player.planted_trees.has(empty_plot))

	# --- the watering can is used on the empty plot ---
	farm.player.use_water()

	t.check("the watering did not start", not farm.player.is_watering)
	t.check("nothing was planted by the attempt",
		not farm.player.planted_trees.has(empty_plot))
	t.equal("and no tree anywhere was watered by it",
		farm.player.planted_trees.size(), 0)

	# --- bare grass outside the plots is the same ---
	var outside := farm.tile_outside_the_plots()
	farm.stand_on(outside)
	farm.player.use_water()
	t.check("watering outside the farm does nothing either",
		not farm.player.is_watering)

	# --- a plot with a tree on it is what the can is for ---
	var planted_plot := farm.free_plot(1)
	farm.make_soil(planted_plot)
	var tree := farm.put_tree_on(planted_plot)
	t.check("the tree starts unwatered", not tree.is_watered)
	t.check("and a tree on the plot is what watering looks for",
		farm.player.planted_trees.has(planted_plot))

	quit(t.finish("CASE-026: watering an empty plot does nothing at all"))
	return true
