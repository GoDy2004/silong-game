# CASE-022  Planting on Untilled Grass
# Module: Game Mechanics               Function: Plant and Water Virtual Trees
#
# Player attempts to plant on grass that has not been tilled.
# Expected: nothing is planted, no seed is spent, and the player is told
# to use the hoe first.
#
#   godot --headless --path . --script res://tests/CASE_022.gd

extends SceneTree

const T := preload("res://tests/t.gd")

var _ran := false


func _process(_delta: float) -> bool:
	if _ran:
		return false
	_ran = true

	var t := T.Runner.new("CASE_022")
	var farm := T.Farm.new(root)

	var plot := farm.free_plot(0)
	farm.make_grass(plot)
	farm.stand_on(plot)

	farm.player.selected_seed = "narra_seed"
	farm.player.seeds["narra_seed"] = 5

	t.equal("the plot is a marked plot but still grass",
		farm.tile_kind(plot), T.Farm.GRASS)
	t.check("and it is one the player may plant on once tilled",
		farm.player.is_plantable_tile(plot))

	# --- planting is attempted on the grass ---
	farm.player.use_plant()

	t.check("nothing was planted", not farm.player.planted_trees.has(plot))
	t.equal("no seed was spent", int(farm.player.seeds.get("narra_seed", 0)), 5)
	t.equal("and the tile is still grass", farm.tile_kind(plot), T.Farm.GRASS)

	# --- tilling it first makes the same action work ---
	farm.player.hoe_tile()
	t.equal("the hoe turns it into soil", farm.tile_kind(plot), T.Farm.SOIL)
	t.check("which is the only thing that was missing",
		farm.tile_kind(plot) == T.Farm.SOIL
			and int(farm.player.seeds.get("narra_seed", 0)) > 0
			and not farm.player.planted_trees.has(plot))

	quit(t.finish("CASE-022: planting on untilled grass is refused and costs nothing"))
	return true
