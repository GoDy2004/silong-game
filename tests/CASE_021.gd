# CASE-021  Planting a Seed on Prepared Soil
# Module: Game Mechanics               Function: Plant and Water Virtual Trees
#
# Player plants on prepared soil while holding at least one of the
# selected seed.
# Expected: a tree appears on the plot and one seed is taken from the
# inventory.
#
# use_plant() waits for the planting animation before the tree appears,
# so this test waits for it too.
#
#   godot --headless --path . --script res://tests/CASE_021.gd

extends SceneTree

const T := preload("res://tests/t.gd")

var _ran := false


func _process(_delta: float) -> bool:
	if _ran:
		return false
	_ran = true
	_run()
	return false


func _run() -> void:
	var t := T.Runner.new("CASE_021")
	var farm := T.Farm.new(root)

	var plot := farm.free_plot(0)
	farm.make_soil(plot)
	farm.stand_on(plot)

	farm.player.selected_seed = "narra_seed"
	farm.player.seeds["narra_seed"] = 5

	t.equal("the plot is prepared soil", farm.tile_kind(plot), T.Farm.SOIL)
	t.check("the plot is free", not farm.player.planted_trees.has(plot))
	t.equal("and the player is holding five seeds",
		int(farm.player.seeds.get("narra_seed", 0)), 5)

	# --- the seed is planted ---
	await farm.player.use_plant()

	t.check("a tree is now recorded on the plot",
		farm.player.planted_trees.has(plot))

	var planted: Dictionary = farm.player.planted_trees.get(plot, {})
	t.equal("it is the seed that was selected", planted.get("seed_type", ""), "narra_seed")
	t.check("and a real tree node was placed on the farm",
		planted.get("node") != null and is_instance_valid(planted.get("node")))

	t.equal("one seed was taken from the inventory",
		int(farm.player.seeds.get("narra_seed", 0)), 4)

	# --- the tree starts unwatered, which is what CASE-025 then does ---
	var tree = planted.get("node")
	t.check("the new tree has not been watered yet", not tree.is_watered)
	t.check("so it is waiting for water", tree.needs_water())

	quit(t.finish("CASE-021: planting on prepared soil places a tree and spends one seed"))
