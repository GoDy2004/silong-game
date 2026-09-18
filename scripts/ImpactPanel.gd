extends Panel

# ============================================================
# SILONG — MY IMPACT PANEL
#
# Shows how close the player is to sponsoring their next real sapling,
# and lets them sponsor one when they can afford it.
#
# Requires the "Toast" autoload for on-screen messages. Without it the
# player taps Sponsor, nothing happens, and they have no idea why.
#
# The Sponsor button is connected in game.tscn, not in code.
# ============================================================

## Kept so the panel can tell the player exactly how short they are.
var _coins_per_sapling := 0
var _progress_to_next := 0
var _sponsoring := false


func _ready() -> void:
	ImpactManager.progress_updated.connect(_on_progress_updated)
	ImpactManager.refresh_progress()

	# NOTE: SponsorButton is already wired in game.tscn to
	# _on_sponsor_button_pressed. Do NOT connect it again here — it would
	# fire twice and sponsor two saplings per tap.

	var close_btn := get_node_or_null("CloseButton")
	if close_btn != null and close_btn is Button:
		close_btn.pressed.connect(func(): visible = false)


## Connected from game.tscn (SponsorButton -> pressed). The scene was
## already pointing at this name; the method simply never existed, which
## is why Godot logged an error and the button appeared dead.
func _on_sponsor_button_pressed() -> void:
	if _sponsoring:
		return

	if not Api.is_logged_in():
		Toast.warn("Log in to sponsor a sapling.")
		return

	# Check locally first so the player gets an instant, specific answer
	# instead of waiting on a round trip just to be told no.
	if _coins_per_sapling > 0 and _progress_to_next < _coins_per_sapling:
		var short := _coins_per_sapling - _progress_to_next
		Toast.warn("Not enough coins yet — you need %s more to sponsor a sapling." % _commas(short))
		return

	_sponsoring = true
	$SponsorButton.disabled = true

	var res = await ImpactManager.sponsor_sapling(1)

	_sponsoring = false
	$SponsorButton.disabled = false

	if res.get("ok", false):
		Toast.success("Sapling sponsored! An NGO partner will plant it for real.")
		return

	# The backend sends required + current when funds are short, so use
	# them for a precise message rather than a generic failure.
	if res.has("required") and res.has("current"):
		var missing := int(res["required"]) - int(res["current"])
		Toast.warn("Not enough coins yet — you need %s more to sponsor a sapling." % _commas(missing))
	else:
		Toast.error(String(res.get("error", "Could not sponsor right now. Check your connection.")))


func _on_progress_updated(data: Dictionary) -> void:
	_coins_per_sapling = int(data.get("coins_per_sapling", 0))
	_progress_to_next = int(data.get("progress_to_next_sapling", 0))

	$ProgressBar.value = data.get("progress_percent", 0)
	$ProgressLabel.text = "%d / %d coins" % [_progress_to_next, _coins_per_sapling]
	$StatsLabel.text = "Saplings sponsored: %d" % data.get("total_saplings_sponsored", 0)

	# Dim the button when it can't do anything, so the UI reads honestly.
	$SponsorButton.disabled = _coins_per_sapling > 0 and _progress_to_next < _coins_per_sapling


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
