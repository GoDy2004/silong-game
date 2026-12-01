# CASE-028  Collecting a Fallen Leaf
# Module: Game Mechanics               Function: Collect Leaves and Fruit
#
# Player taps a leaf that has fallen from a fully grown tree.
# Expected: the leaf is added to the basket and the count on screen goes
# up by one.
#
#   godot --headless --path . --script res://tests/CASE_028.gd

extends SceneTree

const T := preload("res://tests/t.gd")

var _ran := false


func _process(_delta: float) -> bool:
	if _ran:
		return false
	_ran = true

	var t := T.Runner.new("CASE_028")
	var farm := T.Farm.new(root)

	farm.player.leaf_count = 0
	farm.player.total_leaves_collected = 0
	farm.player.leaves_collected_by_type = {}

	t.equal("the basket starts empty", farm.player.leaf_count, 0)

	# --- a leaf is tapped ---
	farm.player.collect_leaf(1, "narra_seed")

	t.equal("the basket holds one leaf", farm.player.leaf_count, 1)
	t.equal("the lifetime total went up too",
		farm.player.total_leaves_collected, 1)
	t.equal("and it is recorded under the tree it came from",
		int(farm.player.leaves_collected_by_type.get("narra_seed", 0)), 1)

	# --- a handful more ---
	for i in 4:
		farm.player.collect_leaf(1, "narra_seed")

	t.equal("five leaves in the basket", farm.player.leaf_count, 5)
	t.equal("five under that tree type",
		int(farm.player.leaves_collected_by_type.get("narra_seed", 0)), 5)

	# --- a leaf from a different kind of tree is kept apart ---
	farm.player.collect_leaf(1, "tropical_almond_seed")
	t.equal("the basket holds six in all", farm.player.leaf_count, 6)
	t.equal("with the new one under its own tree type",
		int(farm.player.leaves_collected_by_type.get("tropical_almond_seed", 0)), 1)
	t.equal("and the first type untouched",
		int(farm.player.leaves_collected_by_type.get("narra_seed", 0)), 5)

	quit(t.finish("CASE-028: tapping a fallen leaf adds it to the basket"))
	return true
