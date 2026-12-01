# CASE-027  A Tree Left Unwatered Runs Dry
# Module: Game Mechanics               Function: Plant and Water Virtual Trees
#
# A planted tree is left unwatered beyond the period after which its
# water runs out.
# Expected: it stops producing and has to be watered again before it
# gives anything further.
#
#   godot --headless --path . --script res://tests/CASE_027.gd

extends SceneTree

const T := preload("res://tests/t.gd")

var _ran := false


func _process(_delta: float) -> bool:
	if _ran:
		return false
	_ran = true

	var t := T.Runner.new("CASE_027")
	var farm := T.Farm.new(root)

	var plot := farm.free_plot(0)
	farm.make_soil(plot)
	var tree := farm.put_tree_on(plot)

	# a fully grown tree that has just been watered and is dropping leaves
	tree.is_fully_grown = true
	tree.water_tree()
	tree.is_warming_up = false
	tree.start_dropping_leaves()

	t.check("the tree is watered", tree.is_watered)
	t.check("and it is dropping leaves", not tree.leaf_timer.is_stopped())
	t.check("so it does not need water yet", not tree.needs_water())
	t.equal("the water lasts five minutes",
		tree.WATER_DECAY_SECONDS, 300.0)

	# --- the five minutes elapse with nobody watering it ---
	tree._on_water_decay_timeout()

	t.check("the tree has run dry", not tree.is_watered)
	t.check("it has stopped dropping leaves", tree.leaf_timer.is_stopped())
	t.check("and it is asking to be watered", tree.needs_water())
	t.check("it is still fully grown -- it did not shrink back",
		tree.is_fully_grown)

	# --- watering it again starts it off once more ---
	tree.water_tree()
	t.check("watering it again revives it", tree.is_watered)
	t.check("and it no longer needs water", not tree.needs_water())
	t.check("the five minutes start over", not tree.water_decay_timer.is_stopped())

	quit(t.finish("CASE-027: a tree left unwatered stops producing until it is watered again"))
	return true
