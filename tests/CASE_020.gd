# CASE-020  Using the Hoe Where a Tree Is Growing
# Module: Game Mechanics               Function: Prepare Soil with the Hoe
#
# Player uses the hoe on a plot where a tree is already growing.
# Expected: the plot is left as it is and the tree is unharmed.
#
#   godot --headless --path . --script res://tests/CASE_020.gd

extends SceneTree

const T := preload("res://tests/t.gd")

var _ran := false


func _process(_delta: float) -> bool:
	if _ran:
		return false
	_ran = true

	var t := T.Runner.new("CASE_020")
	var farm := T.Farm.new(root)

	var plot := farm.free_plot(0)
	farm.make_soil(plot)
	var tree := farm.put_tree_on(plot)
	farm.stand_on(plot)

	t.check("a tree is growing on the plot", farm.player.planted_trees.has(plot))
	t.check("the tree node is in the scene", is_instance_valid(tree))
	var stage_before: int = tree.current_stage

	# --- the hoe is used on the occupied plot ---
	farm.player.hoe_tile()

	t.equal("the plot is still soil, not reset to grass",
		farm.tile_kind(plot), T.Farm.SOIL)
	t.check("the tree is still recorded on the plot",
		farm.player.planted_trees.has(plot))
	t.check("the tree node was not freed", is_instance_valid(tree))
	t.equal("and its growth was not set back", tree.current_stage, stage_before)

	# --- the plot is still occupied as far as planting is concerned ---
	farm.player.seeds["narra_seed"] = 3
	farm.player.selected_seed = "narra_seed"
	var seeds_before: int = int(farm.player.seeds.get("narra_seed", 0))
	farm.player.use_plant()
	t.equal("and no seed is spent trying to plant over it",
		int(farm.player.seeds.get("narra_seed", 0)), seeds_before)

	quit(t.finish("CASE-020: hoeing an occupied plot leaves the plot and the tree alone"))
	return true
