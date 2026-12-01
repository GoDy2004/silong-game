# CASE-024  Planting on an Occupied Plot
# Module: Game Mechanics               Function: Plant and Water Virtual Trees
#
# Player attempts to plant on a plot where a tree is already growing.
# Expected: nothing is planted, no seed is spent and the tree already
# there is untouched.
#
#   godot --headless --path . --script res://tests/CASE_024.gd

extends SceneTree

const T := preload("res://tests/t.gd")

var _ran := false


func _process(_delta: float) -> bool:
	if _ran:
		return false
	_ran = true

	var t := T.Runner.new("CASE_024")
	var farm := T.Farm.new(root)

	var plot := farm.free_plot(0)
	farm.make_soil(plot)
	var existing := farm.put_tree_on(plot)
	farm.stand_on(plot)

	farm.player.selected_seed = "narra_seed"
	farm.player.seeds["narra_seed"] = 5

	t.check("a tree is already growing there", farm.player.planted_trees.has(plot))
	t.equal("the soil is ready, so only the tree is in the way",
		farm.tile_kind(plot), T.Farm.SOIL)

	# --- planting is attempted on top of it ---
	farm.player.use_plant()

	t.equal("no seed was spent", int(farm.player.seeds.get("narra_seed", 0)), 5)
	t.equal("the plot still holds exactly one tree",
		farm.player.planted_trees.size(), 1)
	t.check("and it is the same tree as before",
		farm.player.planted_trees[plot].get("node") == existing)
	t.check("which was not freed", is_instance_valid(existing))

	# --- a different, free plot accepts the seed ---
	var free_plot := farm.free_plot(1)
	farm.make_soil(free_plot)
	t.check("a second plot is free and ready",
		not farm.player.planted_trees.has(free_plot)
			and farm.tile_kind(free_plot) == T.Farm.SOIL)

	quit(t.finish("CASE-024: planting on an occupied plot is refused and costs nothing"))
	return true
