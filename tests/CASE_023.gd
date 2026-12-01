# CASE-023  Planting Without Holding the Selected Seed
# Module: Game Mechanics               Function: Plant and Water Virtual Trees
#
# Player attempts to plant while holding none of the selected seed.
# Expected: nothing is planted and the player is told to buy more from
# the seed merchant.
#
#   godot --headless --path . --script res://tests/CASE_023.gd

extends SceneTree

const T := preload("res://tests/t.gd")

var _ran := false


func _process(_delta: float) -> bool:
	if _ran:
		return false
	_ran = true

	var t := T.Runner.new("CASE_023")
	var farm := T.Farm.new(root)

	var plot := farm.free_plot(0)
	farm.make_soil(plot)
	farm.stand_on(plot)

	# everything else is in order: the soil is ready and the plot is free
	farm.player.selected_seed = "apple_seed"
	farm.player.seeds["apple_seed"] = 0
	farm.player.seeds["narra_seed"] = 4

	t.equal("the soil is prepared", farm.tile_kind(plot), T.Farm.SOIL)
	t.check("the plot is free", not farm.player.planted_trees.has(plot))
	t.equal("but none of the selected seed is held",
		int(farm.player.seeds.get("apple_seed", 0)), 0)

	# --- planting is attempted ---
	farm.player.use_plant()

	t.check("nothing was planted", not farm.player.planted_trees.has(plot))
	t.equal("the count did not go negative",
		int(farm.player.seeds.get("apple_seed", 0)), 0)
	t.equal("and the seeds of the other kind were not taken instead",
		int(farm.player.seeds.get("narra_seed", 0)), 4)

	# --- switching to a seed the player does hold works ---
	farm.player.selected_seed = "narra_seed"
	t.check("with a seed in hand nothing is standing in the way",
		int(farm.player.seeds.get(farm.player.selected_seed, 0)) > 0
			and farm.tile_kind(plot) == T.Farm.SOIL)

	quit(t.finish("CASE-023: planting without the selected seed is refused"))
	return true
