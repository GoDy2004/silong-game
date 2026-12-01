# CASE-018  Preparing Soil on a Farm Plot
# Module: Game Mechanics               Function: Prepare Soil with the Hoe
#
# Player uses the hoe while standing on one of the marked planting plots.
# Expected: the grass becomes soil and the plot is ready for a seed.
#
#   godot --headless --path . --script res://tests/CASE_018.gd

extends SceneTree

const T := preload("res://tests/t.gd")

var _ran := false


func _process(_delta: float) -> bool:
	if _ran:
		return false
	_ran = true

	var t := T.Runner.new("CASE_018")
	var farm := T.Farm.new(root)

	t.check("the game scene loads with a player on it", farm.player != null)
	t.equal("the farm has eighteen marked plots",
		farm.player.get_plantable_tiles().size(), 18)

	var plot := farm.free_plot(0)
	farm.make_grass(plot)
	farm.stand_on(plot)

	t.check("the plot is one of the marked ones", farm.player.is_plantable_tile(plot))
	t.equal("and it is grass to begin with", farm.tile_kind(plot), T.Farm.GRASS)

	# --- the hoe is used ---
	farm.player.hoe_tile()

	t.equal("the grass has become soil", farm.tile_kind(plot), T.Farm.SOIL)

	# --- which is what the plant tool is waiting for ---
	farm.player.seeds["narra_seed"] = 3
	farm.player.selected_seed = "narra_seed"
	t.check("the plot is now ready for a seed",
		farm.tile_kind(plot) == T.Farm.SOIL
			and not farm.player.planted_trees.has(plot)
			and int(farm.player.seeds.get("narra_seed", 0)) > 0)

	# --- hoeing the same plot again leaves it as it is ---
	farm.player.hoe_tile()
	t.equal("hoeing soil again changes nothing", farm.tile_kind(plot), T.Farm.SOIL)

	quit(t.finish("CASE-018: the hoe turns a marked plot from grass into soil"))
	return true
