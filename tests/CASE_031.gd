# CASE-031  The Merchant's Offer for a Mixed Basket
# Module: Game Mechanics               Function: Sell Leaves to NPC Merchant
#
# Player carrying both leaves and apples approaches the merchant and
# reads the offer.
# Expected: the offer names what is being carried and adds up to the
# right number of coins, with apples priced above leaves.
#
#   godot --headless --path . --script res://tests/CASE_031.gd

extends SceneTree

const T := preload("res://tests/t.gd")

var _ran := false


func _process(_delta: float) -> bool:
	if _ran:
		return false
	_ran = true

	var t := T.Runner.new("CASE_031")
	var farm := T.Farm.new(root)

	# prices as the server sends them, so the sum is not guesswork
	farm.player.seed_prices = {
		"narra_seed": {"leaf_value": 4},
		"tropical_almond_seed": {"leaf_value": 4},
		"apple_seed": {"leaf_value": 10},
	}

	farm.player.leaves_collected_by_type = {
		"narra_seed": 5,
		"tropical_almond_seed": 4,
		"apple_seed": 3,
	}
	farm.player.leaf_count = 12

	# --- what the merchant offers ---
	var total: int = farm.player._compute_sell_total()
	var wording: String = farm.player._describe_harvest()

	t.equal("five narra at 4, four almond at 4, three apples at 10", total, 66)
	t.check("an apple is worth more than a leaf",
		int(farm.player.seed_prices["apple_seed"]["leaf_value"])
			> int(farm.player.seed_prices["narra_seed"]["leaf_value"]))

	t.check("the offer says nine leaves, not two separate leaf lines  (got \"%s\")" % wording,
		wording.contains("9 leaves"))
	t.check("and three apples  (got \"%s\")" % wording,
		wording.contains("3 apples"))

	# --- a basket of one apple reads in the singular ---
	farm.player.leaves_collected_by_type = {"apple_seed": 1}
	var one: String = farm.player._describe_harvest()
	t.check("one apple is not written as \"1 apples\"  (got \"%s\")" % one,
		one.contains("1 apple") and not one.contains("1 apples"))
	t.equal("and it is offered at ten coins", farm.player._compute_sell_total(), 10)

	# --- an empty basket is worth nothing ---
	farm.player.leaves_collected_by_type = {}
	t.equal("an empty basket is worth nothing", farm.player._compute_sell_total(), 0)

	quit(t.finish("CASE-031: the merchant's offer names the basket and prices apples above leaves"))
	return true
