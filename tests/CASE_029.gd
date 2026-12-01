# CASE-029  Collecting a Fallen Apple
# Module: Game Mechanics               Function: Collect Leaves and Fruit
#
# Player taps an apple that has fallen from a fully grown apple tree.
# Expected: the apple is added under its own kind rather than counted as
# a leaf, because it is worth more when sold.
#
#   godot --headless --path . --script res://tests/CASE_029.gd

extends SceneTree

const T := preload("res://tests/t.gd")

var _ran := false


func _process(_delta: float) -> bool:
	if _ran:
		return false
	_ran = true

	var t := T.Runner.new("CASE_029")
	var farm := T.Farm.new(root)

	farm.player.leaf_count = 0
	farm.player.total_leaves_collected = 0
	farm.player.leaves_collected_by_type = {}

	# --- an apple is tapped ---
	farm.player.collect_leaf(1, "apple_seed")

	t.equal("the apple is in the basket", farm.player.leaf_count, 1)
	t.equal("recorded as an apple", int(farm.player.leaves_collected_by_type.get("apple_seed", 0)), 1)
	t.equal("and not as a leaf",
		int(farm.player.leaves_collected_by_type.get("narra_seed", 0)), 0)

	# --- a leaf as well, so the basket holds both ---
	farm.player.collect_leaf(1, "narra_seed")

	t.equal("the basket holds two things", farm.player.leaf_count, 2)
	t.equal("one apple", int(farm.player.leaves_collected_by_type.get("apple_seed", 0)), 1)
	t.equal("and one leaf", int(farm.player.leaves_collected_by_type.get("narra_seed", 0)), 1)

	# --- the two are described apart, which is what the merchant reads out ---
	var wording: String = farm.player._describe_harvest()
	t.check("the merchant's wording names both kinds  (got \"%s\")" % wording,
		wording.contains("apple") and wording.contains("leaf"))

	quit(t.finish("CASE-029: an apple is collected under its own kind, not as a leaf"))
	return true
