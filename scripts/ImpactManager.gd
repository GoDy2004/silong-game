extends Node

# ============================================================
# SILONG — IMPACT MANAGER
#
# Autoload named "ImpactManager".
#
# WHY THIS CHANGED
#   refresh_progress() was only called once, in ImpactPanel._ready().
#   So the "15 / 10000 coins" bar was a snapshot from the moment the game
#   loaded — selling leaves, buying coins or sponsoring never moved it.
#
#   It now keeps the conversion rate cached and recalculates progress
#   LOCALLY whenever the player's coin balance changes, using exactly the
#   same formula as the server:
#
#       progress_to_next = balance % coins_per_sapling
#       percent          = progress_to_next / coins_per_sapling * 100
#       can_afford       = floor(balance / coins_per_sapling)
#
#   That means the bar tracks the coin counter in real time with no API
#   spam. The server is still the source of truth for the sapling total
#   and the rate — refresh_progress() pulls those.
# ============================================================

signal progress_updated(data: Dictionary)

var progress_data : Dictionary = {}

## Cached from the server so local recalculation is possible.
var coins_per_sapling : int = 12000
var total_saplings_sponsored : int = 0
var _has_server_data : bool = false

## How many saplings the platform's recorded revenue can still pay for.
## -1 means the server has not told us yet, and the panel then behaves as
## it did before and lets the server decide.
var saplings_available : int = -1
var funds_available_php : float = 0.0


## Pulls authoritative numbers from the backend. Call on login, and after
## anything that changes the sapling total.
func refresh_progress() -> void:
	if not Api.is_logged_in():
		return

	var res = await Api.get_conversion_progress()
	if res.get("ok", false):
		progress_data = res
		coins_per_sapling = int(res.get("coins_per_sapling", 12000))
		total_saplings_sponsored = int(res.get("total_saplings_sponsored", 0))
		saplings_available = int(res.get("saplings_available", -1))
		funds_available_php = float(res.get("funds_available_php", 0.0))
		_has_server_data = true
		progress_updated.emit(progress_data)
	else:
		print("Could not load conversion progress: ", res.get("error", "unknown error"))


## Recalculates the bar from a coin balance without touching the network.
## Called by player.gd whenever the HUD coin count changes, so the panel
## stays in step with what the player can see.
func update_from_coins(coins: int) -> void:
	if coins_per_sapling <= 0:
		coins_per_sapling = 12000

	var progress_to_next : int = coins % coins_per_sapling
	var can_afford : int = int(floor(float(coins) / float(coins_per_sapling)))

	# saplings_available and funds_available_php are carried through from
	# the last server refresh. This dictionary used to be built from scratch
	# without them, so the panel forgot how many trees were funded every
	# time the coin counter moved -- which is every few seconds while
	# collecting leaves.
	progress_data = {
		"coin_balance": coins,
		"coins_per_sapling": coins_per_sapling,
		"progress_to_next_sapling": progress_to_next,
		"progress_percent": int(round(float(progress_to_next) / float(coins_per_sapling) * 100.0)),
		"can_afford_saplings": can_afford,
		"total_saplings_sponsored": total_saplings_sponsored,
		"saplings_available": saplings_available,
		"funds_available_php": funds_available_php,
		"ok": true
	}
	progress_updated.emit(progress_data)


## Spends coins on real saplings for the chosen project. On success the server totals are
## re-pulled, since the sapling count and balance both moved.
func sponsor_sapling(count: int, project_id: int) -> Dictionary:
	var res = await Api.convert_coins_to_saplings(count, project_id)
	if res.get("ok", false):
		await refresh_progress()
	return res


## How many whole saplings the given balance can sponsor right now.
func saplings_affordable(coins: int) -> int:
	if coins_per_sapling <= 0:
		return 0
	return int(floor(float(coins) / float(coins_per_sapling)))
