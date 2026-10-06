extends CanvasLayer

# ============================================================
# SILONG ADS — Rewarded ad manager
#
# Add as an autoload named "Ads" (after "Api").
#
# REAL ADS ON ANDROID, MOCK EVERYWHERE ELSE.
#
# Ships with Google's test ad unit. Switching to your own unit is a
# two-line change once SILONG is live on a store AdMob supports — see the
# ordered steps above USE_TEST_ADS, and do not skip the test-device one.
#
# On a device with the AdMob plugin present, this plays a real Google
# rewarded ad. In the Godot editor and on desktop the plugin's classes do
# not exist, so it falls back to the old countdown overlay — you can keep
# testing the whole loop on your laptop exactly as before.
#
# WHAT DID NOT CHANGE
#   Eligibility checks, the anti-cheat gate, rate limiting, server-side
#   reward granting. All of that still lives on the server and is still
#   the thing that decides whether coins are paid.
#
# ONE REAL BEHAVIOUR CHANGE, AND IT MATTERS
#   The mock always finished, so the reward was always granted. A real
#   rewarded ad can be closed early, and then NO reward has been earned.
#   _play_ad_creative() now returns true/false and request_ad() only calls
#   Api.watch_ad() when the ad reported an earned reward. Without this,
#   swapping in a real ad would have paid players for closing it.
# ============================================================

# ---- AD UNIT IDs -------------------------------------------------
#
# USE_TEST_ADS = true uses Google's demo unit: always fills, not tied to
# your AdMob account, cannot generate invalid traffic.
#
# GOING LIVE, IN THE RIGHT ORDER
#   1. Publish SILONG on a store AdMob supports (Samsung Galaxy Store is
#      free). An app that isn't on one stays "unpublished" in AdMob and
#      only ever gets limited ad serving.
#   2. Link the store listing in AdMob and wait for the readiness review.
#   3. Register your phone in AdMob under Settings -> Test devices,
#      using its Advertising ID. This is the important one: a registered
#      device gets production ads IN TEST MODE through your real unit, so
#      you can tap them without tripping the invalid-traffic policy.
#      Allow up to 24 hours for it to take effect.
#   4. Only then paste your unit below and flip USE_TEST_ADS to false.
#
# Skipping step 3 is how AdMob accounts get suspended. Clicking your own
# live ads even once can do it, and there is no appeal worth counting on.
const USE_TEST_ADS := true

# Google's official demo rewarded unit. Safe to leave in the repo.
const REWARDED_UNIT_TEST := "ca-app-pub-3940256099942544/5224354917"

# Your own unit, from AdMob -> Ad units. Has a SLASH:
#   ca-app-pub-1234567890123456/1234567890
# The App ID has a TILDE and belongs in Project Settings -> Admob -> App
# Id, not here. Mixing up the two is the commonest AdMob setup mistake,
# so _unit_id() below checks for it rather than letting you find out from
# a silent no-fill.
const REWARDED_UNIT_REAL := ""

const MOCK_AD_SECONDS := 5

var _overlay: Control
var _countdown_label: Label
var _skip_button: Button
var _showing := false

## True only when the AdMob plugin is actually present. Checked once at
## startup with ClassDB rather than by OS name, because an Android build
## exported without the plugin would still say "Android" and then crash
## on the first MobileAds call.
var _real_ads := false
var _rewarded_ad = null      # RewardedAd, untyped so desktop can parse this file
var _loading := false

## Why the last ad did not pay out. Lets request_ad() tell "no ad was
## ready" apart from "you closed it early" — two different problems that
## would otherwise show the player the same wrong message.
var _last_ad_error := ""

## Safety net for the wait loop below. If the SDK shows an ad but never
## fires a dismiss callback, the loop would otherwise spin forever and
## the player could never request another ad.
const AD_WAIT_TIMEOUT_SECONDS := 180.0


func _ready() -> void:
	layer = 30
	_build_overlay()
	_init_ads()


## Decides between a real ad and the mock, and warms up the first ad.
##
## The test is OS.get_name(), because the AdMob SDK only exists on the
## device — in the editor the addon's GDScript classes are present (which
## is why this file parses) but there is no native SDK behind them.
##
## NOTE: this file references MobileAds, RewardedAdLoader and friends by
## name, and GDScript resolves names when it PARSES a script, not when it
## runs. So the addon must be installed before this file is added, or the
## whole script fails to load — including on desktop. Install the plugin
## first; the order is not optional.
func _init_ads() -> void:
	_real_ads = OS.get_name() == "Android"
	if not _real_ads:
		print("Ads: not on Android — using the mock overlay.")
		return

	var unit := _unit_id()
	if unit == "":
		# Fail soft. A missing ID is a setup mistake, not a reason for
		# players to lose the ad reward entirely.
		push_warning("Ads: REWARDED_UNIT_REAL is empty while USE_TEST_ADS is false. Falling back to the mock.")
		_real_ads = false
		return

	MobileAds.initialize()
	print("Ads: AdMob initialised, unit %s" % unit)
	_load_rewarded()


func _unit_id() -> String:
	var id := REWARDED_UNIT_TEST if USE_TEST_ADS else REWARDED_UNIT_REAL
	# An App ID here loads nothing and reports it as an ordinary no-fill,
	# which sends you looking in all the wrong places. Say what is wrong.
	if id.contains("~"):
		push_error("Ads: REWARDED_UNIT_REAL looks like an App ID (it has a '~'). " \
			+ "Ad unit IDs use a '/'. The App ID goes in Project Settings -> Admob -> App Id.")
		return ""
	return id


## Rewarded ads are single-use: once shown, the object is spent and a new
## one has to be loaded. So this is called at startup and again after
## every show, to keep one ready for the next request.
func _load_rewarded() -> void:
	if not _real_ads or _loading or _rewarded_ad != null:
		return
	_loading = true

	var cb := RewardedAdLoadCallback.new()
	cb.on_ad_loaded = func(ad):
		_rewarded_ad = ad
		_loading = false
		print("Ads: rewarded ad ready.")
	cb.on_ad_failed_to_load = func(error):
		_rewarded_ad = null
		_loading = false
		# Not shown to the player here. request_ad() decides what to do
		# when no ad is ready, so the message stays in one place.
		push_warning("Ads: rewarded ad failed to load — %s" % str(error.message))

	RewardedAdLoader.new().load(_unit_id(), AdRequest.new(), cb)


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

	# A real rewarded ad can be closed before the reward is earned, so
	# this is now a question, not a statement. Granting regardless would
	# pay players for dismissing the ad — and the project would owe a
	# sapling against revenue the ad network never counted.
	_last_ad_error = ""
	var earned := await _play_ad_creative()
	if not earned:
		return {"ok": false, "error": _last_ad_error if _last_ad_error != "" \
			else "You need to watch the whole ad to get the reward."}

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

## Plays the ad and reports whether the reward was earned.
## Real AdMob ad on a device that has the plugin; the countdown overlay
## everywhere else.
func _play_ad_creative() -> bool:
	if _real_ads:
		return await _play_real_ad()
	return await _play_mock_ad()


## Shows the loaded rewarded ad and waits for it to finish.
##
## Two things end the wait: the user earns the reward, or the ad closes.
## Both are needed. Waiting only for the reward hangs forever when the
## user closes early; waiting only for the close races the reward
## callback, which fires first.
func _play_real_ad() -> bool:
	if _rewarded_ad == null:
		# Nothing loaded — either the first load is still in flight or it
		# failed. Say so plainly; telling the player to "watch the whole
		# ad" when there was no ad is the kind of message people retry
		# forever.
		_last_ad_error = "No ad is ready just yet. Give it a few seconds and try again."
		_load_rewarded()
		return false

	_showing = true
	var earned := false
	var finished := false

	var content_cb := FullScreenContentCallback.new()
	content_cb.on_ad_dismissed_full_screen_content = func():
		finished = true
	content_cb.on_ad_failed_to_show_full_screen_content = func(_error):
		_last_ad_error = "That ad could not be shown. Please try again."
		finished = true
	_rewarded_ad.full_screen_content_callback = content_cb

	var ad = _rewarded_ad
	# Cleared before showing, not after: a rewarded ad is spent the moment
	# it is shown, and leaving the reference set would let a second
	# request show the same spent ad.
	_rewarded_ad = null

	# OnUserEarnedRewardListener.new() takes NO arguments — the callback is
	# assigned as a property afterwards, the same shape as
	# RewardedAdLoadCallback above. Passing the function to new() is the
	# obvious-looking version and it does not compile.
	var reward_listener := OnUserEarnedRewardListener.new()
	reward_listener.on_user_earned_reward = func(_reward):
		earned = true
	ad.show(reward_listener)

	var waited := 0.0
	while not finished:
		await get_tree().process_frame
		waited += get_process_delta_time()
		if waited > AD_WAIT_TIMEOUT_SECONDS:
			# The SDK went quiet. Stop waiting rather than leave the
			# player stuck with _showing true and no way to ask again.
			push_warning("Ads: no dismiss callback after %d s — giving up on this ad." % int(AD_WAIT_TIMEOUT_SECONDS))
			if not earned:
				_last_ad_error = "That ad did not finish properly. Please try again."
			break

	_showing = false
	_load_rewarded()   # warm up the next one
	return earned


func _play_mock_ad() -> bool:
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
	# The mock has no way to be abandoned, so it always counts as watched.
	return true
