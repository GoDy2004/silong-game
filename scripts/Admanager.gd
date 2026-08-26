extends CanvasLayer

# ============================================================
# SILONG ADS — Rewarded ad manager
#
# Add as an autoload named "Ads" (after "Api").
#
# This is a MOCK ad provider: it shows a fake "Ad Playing..." countdown
# instead of a real video, so you can build and test the whole reward loop
# (eligibility, anti-cheat gate, rate limiting, reward granting) before
# wiring up a real ad network.
#
# TO SWAP IN A REAL AD SDK LATER:
#   Replace the body of _play_ad_creative() with your ad plugin's rewarded-ad
#   call (e.g. AdMob's show_rewarded_ad()). Everything else — eligibility
#   checks, server-side verification, reward granting — stays the same.
# ============================================================

const MOCK_AD_SECONDS := 5

var _overlay: Control
var _countdown_label: Label
var _skip_button: Button
var _showing := false


func _ready() -> void:
	layer = 30
	_build_overlay()


func _build_overlay() -> void:
	_overlay = ColorRect.new()
	_overlay.color = Color(0, 0, 0, 0.95)
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_overlay.visible = false
	add_child(_overlay)

	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_CENTER)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_overlay.add_child(vbox)

	var title := Label.new()
	title.text = "🎬 Ad Playing..."
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", Color.WHITE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)

	_countdown_label = Label.new()
	_countdown_label.add_theme_font_size_override("font_size", 20)
	_countdown_label.add_theme_color_override("font_color", Color.WHITE)
	_countdown_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_countdown_label)

	_skip_button = Button.new()
	_skip_button.text = "Skip"
	_skip_button.custom_minimum_size = Vector2(120, 44)
	_skip_button.disabled = true
	vbox.add_child(_skip_button)


## Full reward flow: checks eligibility with the server, plays the ad
## creative, then asks the server to grant the reward (server re-checks
## eligibility itself — this call is never trusted blindly).
## Returns { ok: bool, error: String (if not ok) }
func request_ad() -> Dictionary:
	if _showing:
		return {"ok": false, "error": "An ad is already playing."}

	var elig = await Api.check_ad_eligibility()
	if not elig.get("can_watch_ad", false):
		return {"ok": false, "error": _build_ineligible_reason(elig)}

	await _play_ad_creative()

	var res = await Api.watch_ad()
	if res.get("ok", false):
		return {"ok": true}
	else:
		return {"ok": false, "error": res.get("error", "Could not grant the ad reward.")}


func _build_ineligible_reason(elig: Dictionary) -> String:
	if elig.get("needs_gameplay_action", false):
		return "Play a bit first (water, sell, or collect leaves) before watching another ad."
	if int(elig.get("seconds_until_available", 0)) > 0:
		return "Please wait a bit before watching another ad."
	if int(elig.get("hourly_remaining", 1)) <= 0:
		return "Hourly ad limit reached. Try again later."
	if int(elig.get("daily_remaining", 1)) <= 0:
		return "Daily ad limit reached. Come back tomorrow."
	return "Ads aren't available right now."

func _play_ad_creative() -> void:
	_showing = true
	_overlay.visible = true
	_skip_button.disabled = true

	var remaining := MOCK_AD_SECONDS
	_countdown_label.text = "%d s" % remaining

	while remaining > 0:
		await get_tree().create_timer(1.0).timeout
		remaining -= 1
		_countdown_label.text = "%d s" % remaining if remaining > 0 else "Done!"

	_skip_button.disabled = false
	_countdown_label.text = "Done!"

	# Wait for the player to tap Skip/Close to dismiss (mirrors a real
	# rewarded ad's "close" button after the minimum watch time).
	await _skip_button.pressed

	_overlay.visible = false
	_showing = false
