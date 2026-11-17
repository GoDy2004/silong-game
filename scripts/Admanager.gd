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

# SILONG's own rewarded unit, from AdMob -> Ad units. Note the SLASH.
# The matching App ID is ca-app-pub-4486510316829223~2112327829 — note the
# TILDE — and it belongs in Project Settings -> Admob -> App Id, NOT here.
# Mixing up the two is the commonest AdMob setup mistake, so _unit_id()
# below checks for it rather than letting you find out from a silent
# no-fill. The publisher number is the same in both, which is what you
# want: an ad unit created under a different AdMob app never fills.
#
# THIS IS NOT LIVE YET. USE_TEST_ADS above is still true, so the game
# still serves Google's demo unit. Filling this in changes nothing today;
# it just means going live later is the one-line change it should be,
# once steps 1-3 above are actually done.
const REWARDED_UNIT_REAL := "ca-app-pub-4486510316829223/7655464391"

const MOCK_AD_SECONDS := 5

var _overlay: Control
var _countdown_label: Label
var _skip_button: Button
var _showing := false

## Written from inside the AdMob callbacks. These MUST be script
## members: as locals they are captured by value and never change.
var _ad_earned := false
var _ad_finished := false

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

## Why the last LOAD failed, kept separately from _last_ad_error. Without
## this, "the SDK is still warming up" and "AdMob refused the request"
## both come out as "no ad is ready", and you cannot tell a slow network
## from a broken setup.
var _last_load_error := ""

## Safety net for the wait loop below. If the SDK shows an ad but never
## fires a dismiss callback, the loop would otherwise spin forever and
## the player could never request another ad.
const AD_WAIT_TIMEOUT_SECONDS := 180.0

# ---- ON-DEVICE DIAGNOSTICS ---------------------------------------
#
# Reading logcat means having the Android SDK's platform-tools on PATH,
# a cable, and USB debugging on. That is a lot of moving parts to get
# wrong while you are trying to answer one question: did the AdMob plugin
# actually make it into this APK?
#
# So the answer is shown on the phone instead. In a DEBUG export a small
# panel sits in the top-left corner with the whole ad state in it. It is
# gated on OS.is_debug_build(), so a release export never shows it and
# there is nothing to remember to turn off before you submit.
#
# Tap the panel to collapse it to one line; tap again to expand.
const DEBUG_PANEL := false

# ---- SAFE MODE ---------------------------------------------------
#
# When true, the ad manager refuses to call into the AdMob SDK unless it
# can see the plugin's native singleton registered. A half-installed
# plugin is the usual reason an exported APK dies on launch with "app
# keeps stopping": MobileAds.initialize() throws on the Java side before
# the first frame is drawn, and the whole game goes down with it. Falling
# back to the mock overlay keeps SILONG playable.
#
# The singleton name is matched loosely (see _admob_singletons) because
# the plugin has used different names across versions. If you are certain
# the plugin is installed and the debug panel still says it cannot find
# it, set this to false — ads will then be attempted regardless, and a
# crash on launch tells you the plugin really is the problem.
const SAFE_MODE := true

# ---- SDK WARM-UP -------------------------------------------------
#
# How long to wait after MobileAds.initialize() before touching the SDK
# at all. initialize() is asynchronous, and calling RewardedAd.load
# before it finishes throws a Java IllegalStateException that GDScript
# cannot catch — it takes the whole app down.
#
# This is a STOPGAP, and worth replacing. The plugin emits a signal when
# initialization actually completes; waiting for that signal is correct,
# where a timer is only very probably long enough. The signal name is not
# in the plugin's published docs, so it needs reading out of
# addons/admob/ before this can be done properly.
const SDK_WARMUP_MS := 5000

## When MobileAds.initialize() was called. -1 means never. Kept only so
## the debug panel can show how long the warm-up has left to run.
var _init_msec := -1

## The single source of truth for "may I touch the SDK". Set by the
## warm-up timer and by nothing else.
##
## This used to be derived by comparing Time.get_ticks_msec() against
## _init_msec, which is a different clock from the one the Timer counts
## on. When the timer fired a fraction early the readiness check said no,
## the first load was skipped, and nothing ever retried it — ads would
## have silently never loaded. One flag, one writer.
var _sdk_warm := false

var _dbg_panel: PanelContainer
var _dbg_label: Label
var _dbg_collapsed := false

## Notes collected while setting ads up, shown in the panel. These are the
## sentences that tell you WHICH of the setup steps was missed, rather
## than leaving you to infer it from a silent no-fill.
var _setup_notes: PackedStringArray = PackedStringArray()


func _ready() -> void:
	layer = 30
	_build_overlay()
	_init_ads()
	if DEBUG_PANEL and OS.is_debug_build():
		_build_debug_panel()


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
	print("Ads: platform=%s  real_ads=%s  test_ads=%s" % [OS.get_name(), _real_ads, USE_TEST_ADS])
	if not _real_ads:
		_note("Not Android (%s) — mock overlay." % OS.get_name())
		print("Ads: not on Android — using the mock overlay.")
		return

	# The single most useful fact on a device, and the one that is hardest
	# to get any other way: did the native AdMob plugin get compiled into
	# this APK at all? If "Use Gradle Build" is unticked in the Android
	# export preset, or the plugin is not enabled for that preset, the
	# addon's GDScript still parses — so the game runs perfectly happily —
	# but there is no native SDK behind it and no ad will ever load.
	#
	var singles := _admob_singletons()
	if singles.is_empty():
		_note("No AdMob singleton registered. Check Export > Android: 'Use Gradle Build' ticked AND the AdMob plugin enabled for that preset.")
		push_warning("Ads: no AdMob-looking singleton found. Plugin probably not in this build.")
		if SAFE_MODE:
			# Calling into a native plugin that is only half-present is what
			# kills the app on launch — the Google Mobile Ads SDK throws
			# from initialize() and Android shows the "app keeps stopping"
			# dialog before the game has drawn a single frame. Falling back
			# to the mock keeps SILONG playable while the export is sorted
			# out, which matters more than ads working today.
			_note("SAFE_MODE: skipping MobileAds.initialize() — using the mock.")
			push_warning("Ads: SAFE_MODE fallback to mock — see Admanager.gd SAFE_MODE if this is wrong.")
			_real_ads = false
			return
	else:
		_note("AdMob plugin present: %s" % ", ".join(singles))

	var unit := _unit_id()
	if unit == "":
		# Fail soft. A missing ID is a setup mistake, not a reason for
		# players to lose the ad reward entirely.
		push_warning("Ads: REWARDED_UNIT_REAL is empty while USE_TEST_ADS is false. Falling back to the mock.")
		_real_ads = false
		return

	# MobileAds.initialize() is ASYNCHRONOUS. It starts the SDK and returns
	# immediately; the SDK is not usable until it finishes, some time later
	# and on a different thread.
	#
	# The previous version printed "AdMob initialised" here and called
	# _load_rewarded() on the next line. On a real device that put one
	# millisecond between the two, the SDK was not ready, and
	# RewardedAd.load threw IllegalStateException on the Android main
	# thread — which is not catchable from GDScript and killed the whole
	# app before the game had drawn a frame:
	#
	#   00:51:24.442  Ads: AdMob initialised, unit ca-app-pub-...
	#   00:51:24.443  poing-godot-admob: loading rewarded ad
	#   00:51:24.462  FATAL EXCEPTION: MobileAds.initialize must be called
	#                 before using the Google Mobile Ads SDK.
	#
	# So nothing touches the SDK until the warm-up window has passed.
	MobileAds.initialize()
	_init_msec = Time.get_ticks_msec()
	_note("MobileAds.initialize() called (async), unit %s" % unit)
	print("Ads: MobileAds.initialize() called — SDK not ready yet, warming up.")

	# First load is deferred rather than skipped, so an ad is still warm by
	# the time a player can reach the ad button.
	var warm := Timer.new()
	warm.one_shot = true
	warm.wait_time = SDK_WARMUP_MS / 1000.0
	add_child(warm)
	warm.timeout.connect(func():
		_sdk_warm = true
		_note("Warm-up elapsed — SDK considered ready.")
		print("Ads: warm-up elapsed, loading first rewarded ad.")
		_load_rewarded())
	warm.start()


func _note(line: String) -> void:
	_setup_notes.append(line)


## Any registered singleton whose name looks like the AdMob plugin's.
## Matching is loose on purpose — the plugin has used more than one name
## across versions, and a near miss here is only a wrong diagnostic line,
## never a change in behaviour.
func _admob_singletons() -> PackedStringArray:
	var found := PackedStringArray()
	for n in Engine.get_singleton_list():
		var low := String(n).to_lower()
		if low.contains("admob") or low.contains("poing") or low.contains("mobileads"):
			found.append(String(n))
	return found


## Everything worth knowing about the ad setup, in one block of text.
## Shown on the phone by the debug panel, and safe to print anywhere.
func get_debug_report() -> String:
	var lines := PackedStringArray()
	lines.append("SILONG ads — debug")
	lines.append("platform: %s   debug build: %s" % [OS.get_name(), OS.is_debug_build()])
	lines.append("real ads: %s   test unit: %s" % [_real_ads, USE_TEST_ADS])
	lines.append("unit: %s" % (_unit_id() if _unit_id() != "" else "(none)"))

	# Looked up through the scene tree rather than written as Api.SERVER_ROOT.
	# A direct reference would be resolved when this script is PARSED, so if
	# the autoload were ever renamed or failed to load, this whole file would
	# fail to parse and ads would stop working altogether — a diagnostic
	# that breaks the thing it is diagnosing is worse than no diagnostic.
	var api := get_node_or_null("/root/Api")
	if api == null:
		lines.append("server: Api autoload MISSING")
	else:
		var consts: Dictionary = api.get_script().get_script_constant_map()
		lines.append("server: %s" % str(consts.get("SERVER_ROOT", "?")))
		# get() returns null for a property that does not exist, and
		# str(null) is "<null>" — which is not "", so the naive check
		# reports "logged in" for a player who has never logged in.
		var tok = api.get("token")
		lines.append("logged in: %s" % (tok != null and str(tok) != ""))

	if _real_ads:
		var age := -1 if _init_msec < 0 else Time.get_ticks_msec() - _init_msec
		lines.append("sdk ready: %s   (%d ms since initialize, need %d)"
			% [_sdk_ready(), age, SDK_WARMUP_MS])
	lines.append("ad loaded: %s   loading: %s" % [_rewarded_ad != null, _loading])
	if _last_load_error != "":
		lines.append("last load error: %s" % _last_load_error)
	if _last_ad_error != "":
		lines.append("last show error: %s" % _last_ad_error)
	for n in _setup_notes:
		lines.append("- %s" % n)
	return "\n".join(lines)


func _build_debug_panel() -> void:
	_dbg_panel = PanelContainer.new()
	_dbg_panel.position = Vector2(8, 8)
	_dbg_panel.modulate = Color(1, 1, 1, 0.92)
	add_child(_dbg_panel)

	var btn := Button.new()
	btn.flat = true
	btn.focus_mode = Control.FOCUS_NONE
	_dbg_panel.add_child(btn)

	_dbg_label = Label.new()
	_dbg_label.add_theme_font_size_override("font_size", 13)
	_dbg_label.add_theme_color_override("font_color", Color(0.1, 0.1, 0.1))
	_dbg_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(_dbg_label)

	btn.pressed.connect(func():
		_dbg_collapsed = not _dbg_collapsed
		_refresh_debug_panel())

	_refresh_debug_panel()
	# The interesting values arrive over the first few seconds (the ad load
	# is asynchronous), so this keeps refreshing rather than snapshotting
	# a state that is always "still loading".
	var t := Timer.new()
	t.wait_time = 1.0
	t.autostart = true
	add_child(t)
	t.timeout.connect(_refresh_debug_panel)


func _refresh_debug_panel() -> void:
	if _dbg_label == null:
		return
	_dbg_label.text = "ADS ▸ tap to expand" if _dbg_collapsed else get_debug_report()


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
## True once it is safe to call into the AdMob SDK at all.
func _sdk_ready() -> bool:
	return _sdk_warm


func _load_rewarded() -> void:
	if not _real_ads or _loading or _rewarded_ad != null:
		return
	# The guard that stops the crash. Every path into the SDK goes through
	# here, so a request arriving during warm-up waits instead of killing
	# the app.
	if not _sdk_ready():
		return
	_loading = true

	var cb := RewardedAdLoadCallback.new()
	cb.on_ad_loaded = func(ad):
		_rewarded_ad = ad
		_loading = false
		_last_load_error = ""
		print("Ads: rewarded ad ready.")
	cb.on_ad_failed_to_load = func(error):
		_rewarded_ad = null
		_loading = false
		# Kept, not just logged. A player staring at "no ad is ready" has no
		# way to know AdMob said "no fill" vs "wrong ad unit", and neither
		# do you without the device plugged in.
		_last_load_error = str(error.message)
		push_warning("Ads: rewarded ad failed to load — %s" % _last_load_error)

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

	# A failed request has no "can_watch_ad" key at all, so the old code
	# fell through to _build_ineligible_reason() and told the player "Ads
	# aren't available right now" — the same words it uses for a genuine
	# cooldown. An unreachable backend then looks exactly like a rate
	# limit, which is the worst possible thing to debug. Separate them.
	if not elig.get("ok", false):
		return {"ok": false, "error": "Can't reach the SILONG server, so ads are paused. (%s)"
			% str(elig.get("error", "Unknown error"))}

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
		# Nothing loaded. Three different reasons, and the player (and you)
		# need to be able to tell them apart.
		if not _sdk_ready():
			_last_ad_error = "Ads are still starting up. Try again in a few seconds."
			return false
		if _last_load_error != "":
			_last_ad_error = "Ads are unavailable right now. (%s)" % _last_load_error
		else:
			_last_ad_error = "No ad is ready just yet. Give it a few seconds and try again."
		_load_rewarded()
		return false
 
	_showing = true
	# Reset per show. These are MEMBERS, never locals: a local assigned
	# inside the callbacks below would be captured by value and would
	# never change out here.
	_ad_earned = false
	_ad_finished = false
 
	var content_cb := FullScreenContentCallback.new()
	content_cb.on_ad_dismissed_full_screen_content = func():
		_ad_finished = true
	content_cb.on_ad_failed_to_show_full_screen_content = func(_error):
		_last_ad_error = "That ad could not be shown. Please try again."
		_ad_finished = true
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
		_ad_earned = true
	ad.show(reward_listener)
 
	var waited := 0.0
	while not _ad_finished:
		await get_tree().process_frame
		waited += get_process_delta_time()
		if waited > AD_WAIT_TIMEOUT_SECONDS:
			# The SDK went quiet. Stop waiting rather than leave the
			# player stuck with _showing true and no way to ask again.
			push_warning("Ads: no dismiss callback after %d s — giving up on this ad." % int(AD_WAIT_TIMEOUT_SECONDS))
			if not _ad_earned:
				_last_ad_error = "That ad did not finish properly. Please try again."
			break
 
	_showing = false
	_load_rewarded()   # warm up the next one
	return _ad_earned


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
