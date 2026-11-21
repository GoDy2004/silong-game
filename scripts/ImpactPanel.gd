extends Panel

# ============================================================
# SILONG — MY IMPACT PANEL
#
# Shows how close the player is to sponsoring a real sapling, and lets
# them sponsor one once they can afford it.
#
# TWO THINGS WERE BROKEN
#
# 1. The bar never moved. refresh_progress() ran once at startup, so
#    "15 / 10000 coins" was frozen from the moment the game loaded.
#    It now updates live — player.gd tells ImpactManager whenever the
#    coin count changes, and the numbers are recalculated locally using
#    the same formula the server uses.
#
# 2. The Sponsor button appeared dead. game.tscn connects it to
#    _on_sponsor_button_pressed, which did not exist, so Godot logged an
#    error and nothing happened. That method now exists here.
#
# NOTE: the button is wired in game.tscn. Do NOT connect it again in
# code — it would fire twice and spend 20,000 coins per tap.
#
# Requires the "Toast" autoload for on-screen messages.
# ============================================================

var _coins_per_sapling := 12000
var _progress_to_next := 0
var _can_afford := 0
var _sponsoring := false

## How many saplings the platform's recorded revenue can still pay for.
## -1 means the server did not tell us, in which case the panel behaves
## exactly as it did before and lets the server decide.
var _saplings_available := -1


func _ready() -> void:
	ImpactManager.progress_updated.connect(_on_progress_updated)
	ImpactManager.refresh_progress()

	var close_btn := get_node_or_null("CloseButton")
	if close_btn != null and close_btn is Button:
		close_btn.pressed.connect(func(): visible = false)


## Connected from game.tscn (SponsorButton -> pressed).
func _on_sponsor_button_pressed() -> void:
	if _sponsoring:
		return

	if not Api.is_logged_in():
		Toast.warn("Log in to sponsor a sapling.")
		return

	# Answer instantly instead of making the player wait for a round trip
	# just to be told no.
	if _can_afford < 1:
		var short := _coins_per_sapling - _progress_to_next
		Toast.warn("Not enough coins yet — you need %s more to sponsor a sapling." % _commas(short))
		return

	# The player has the coins, but the platform has no funded tree left to
	# give. Worth saying plainly: this is not their fault and nothing they
	# do in the game will change it, so "try again later" is the honest
	# instruction rather than "earn more coins".
	if _saplings_available == 0:
		Toast.warn("Every funded sapling is claimed right now. More open up as SILONG receives support.")
		return

	_sponsoring = true
	$SponsorButton.disabled = true

	var res = await ImpactManager.sponsor_sapling(1)

	_sponsoring = false

	if res.get("ok", false):
		Toast.success("Sapling sponsored! An NGO partner will plant it for real.")
	elif String(res.get("code", "")) == "FUNDING_LIMIT":
		# Another player claimed the last funded tree between our refresh
		# and this request. The server's message already names how many are
		# left, so it is shown as written.
		_saplings_available = int(res.get("saplings_available", 0))
		Toast.warn(String(res.get("error", "No funded saplings left right now.")))
		ImpactManager.refresh_progress()
	elif res.has("required") and res.has("current"):
		var missing := int(res["required"]) - int(res["current"])
		Toast.warn("Not enough coins yet — you need %s more to sponsor a sapling." % _commas(missing))
	else:
		Toast.error(String(res.get("error", "Could not sponsor right now. Check your connection.")))

	# _on_progress_updated re-evaluates the button state from fresh data.


func _on_progress_updated(data: Dictionary) -> void:
	_coins_per_sapling = maxi(1, int(data.get("coins_per_sapling", 12000)))
	_progress_to_next = int(data.get("progress_to_next_sapling", 0))
	_can_afford = int(data.get("can_afford_saplings", 0))
	_saplings_available = int(data.get("saplings_available", -1))

	var bar := get_node_or_null("ProgressBar") as ProgressBar
	var progress_label := get_node_or_null("ProgressLabel") as Label
	var stats_label := get_node_or_null("StatsLabel") as Label
	var sponsor_btn := get_node_or_null("SponsorButton") as Button

	if bar != null:
		bar.min_value = 0
		bar.max_value = 100
		# A player holding 20,000 coins has 0 remainder, but can sponsor 2.
		# Showing 0% there would read as no progress at all.
		bar.value = 100 if _can_afford >= 1 else int(data.get("progress_percent", 0))

	if progress_label != null:
		if _can_afford >= 1 and _saplings_available == 0:
			progress_label.text = "Ready — waiting for funding"
		elif _can_afford >= 1:
			progress_label.text = "Ready! %d sapling%s available" % [
				_can_afford, "" if _can_afford == 1 else "s"
			]
		else:
			progress_label.text = "%s / %s coins" % [
				_commas(_progress_to_next), _commas(_coins_per_sapling)
			]

	if stats_label != null:
		stats_label.text = "Saplings sponsored: %d" % int(data.get("total_saplings_sponsored", 0))

	# Dim the button when it can't do anything, so the UI reads honestly.
	# Two separate reasons it may be unusable: the player has too few coins,
	# or the platform has no funded tree left.
	if sponsor_btn != null and not _sponsoring:
		var usable := _can_afford >= 1 and _saplings_available != 0
		sponsor_btn.disabled = not usable
		sponsor_btn.modulate = Color(1, 1, 1, 1) if usable else Color(1, 1, 1, 0.55)


## 9805 -> "9,805"
func _commas(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	var count := 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		count += 1
		if count % 3 == 0 and i > 0:
			out = "," + out
	return out
