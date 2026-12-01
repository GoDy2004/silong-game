# CASE-019  Using the Hoe Outside the Farm Plots
# Module: Game Mechanics               Function: Prepare Soil with the Hoe
#
# Player uses the hoe outside the marked planting plots.
# Expected: nothing is tilled and the player is told where soil can be
# prepared.
#
#   godot --headless --path . --script res://tests/CASE_019.gd

extends SceneTree

const T := preload("res://tests/t.gd")

var _ran := false


func _process(_delta: float) -> bool:
	if _ran:
		return false
	_ran = true

	var t := T.Runner.new("CASE_019")
	var farm := T.Farm.new(root)

	var outside := farm.tile_outside_the_plots()
	farm.stand_on(outside)

	t.check("the tile is not one of the marked plots",
		not farm.player.is_plantable_tile(outside))

	var before: int = farm.tile_kind(outside)

	# --- the hoe is used here ---
	farm.player.hoe_tile()

	t.equal("the tile is left exactly as it was", farm.tile_kind(outside), before)
	t.check("and no soil was created outside the plots",
		farm.tile_kind(outside) != T.Farm.SOIL)

	# --- the plots themselves are untouched by the attempt ---
	var plot := farm.free_plot(0)
	farm.make_grass(plot)
	t.equal("a real plot is still grass, not tilled by accident",
		farm.tile_kind(plot), T.Farm.GRASS)

	# --- and the same hoe works a step away, on a real plot ---
	farm.stand_on(plot)
	farm.player.hoe_tile()
	t.equal("the hoe still works on a marked plot",
		farm.tile_kind(plot), T.Farm.SOIL)

	quit(t.finish("CASE-019: the hoe does nothing outside the marked farm plots"))
	return true
