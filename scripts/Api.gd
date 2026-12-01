extends Node

# ============================================================
# SILONG API CLIENT
# Talks to the SILONG website backend (Node/Express + MySQL).
#
# SETUP:
#   Project > Project Settings > Autoload > add this script,
#   name it "Api" (must match this name, other scripts call Api.xxx)
# ============================================================

# ------------------------------------------------------------
# WHERE THE BACKEND LIVES — change this ONE line per environment.
#
#   Editor, backend on the same PC ... "http://127.0.0.1:5000"
#   Phone via Wi-Fi / hotspot ........ "http://192.168.137.1:5000"   
#   Deployed ......................... "https://your-app.up.railway.app"
#
# An exported APK CANNOT use 127.0.0.1 — on a phone that address means
# "this phone", not your PC. Use your laptop's LAN IP (ipconfig) while
# testing, and the real HTTPS URL once the backend is deployed.
#
# NOTE: while this points at the hotspot IP, running from the editor also
# goes through the hotspot. If you turn the hotspot off and test on the
# desktop, switch this back to 127.0.0.1.
# ------------------------------------------------------------
const SERVER_ROOT := "https://silong-website-production.up.railway.app"
const BASE_URL := SERVER_ROOT + "/api/game"
const PACKAGES_URL := SERVER_ROOT + "/api/packages"

## Emitted when the backend reports this device has been signed out
## because the account was used to sign in somewhere else. UIController
## listens for it and returns the player to the login screen.
signal session_replaced(message: String)

var token: String = ""
var player_id: int = -1
var username: String = ""

const SESSION_PATH := "user://silong_session.save"

func _ready() -> void:
	_load_session()

# ---------------- Session persistence (stays logged in) ----------------

func _save_session() -> void:
	var f = FileAccess.open(SESSION_PATH, FileAccess.WRITE)
	if f:
		f.store_var({"token": token, "player_id": player_id, "username": username})
		f.close()

func _load_session() -> void:
	if not FileAccess.file_exists(SESSION_PATH):
		return
	var f = FileAccess.open(SESSION_PATH, FileAccess.READ)
	if f:
		var data = f.get_var()
		f.close()
		if typeof(data) == TYPE_DICTIONARY:
			token = data.get("token", "")
			player_id = data.get("player_id", -1)
			username = data.get("username", "")

func logout() -> void:
	token = ""
	player_id = -1
	username = ""
	if FileAccess.file_exists(SESSION_PATH):
		DirAccess.remove_absolute(SESSION_PATH)

func is_logged_in() -> bool:
	return token != ""

# ---------------- Core request helper ----------------

func _request_full(url: String, method: int, body: Dictionary = {}, auth: bool = true) -> Dictionary:
	var http := HTTPRequest.new()
	add_child(http)

	var headers := ["Content-Type: application/json"]
	if auth and token != "":
		headers.append("Authorization: Bearer " + token)

	var body_str := ""
	if method != HTTPClient.METHOD_GET:
		body_str = JSON.stringify(body)

	var err := http.request(url, headers, method, body_str)
	if err != OK:
		http.queue_free()
		return {"ok": false, "error": "Could not reach server (code %d). Is the backend running?" % err}

	var result = await http.request_completed
	http.queue_free()

	var response_code: int = result[1]
	var raw_body: PackedByteArray = result[3]
	var text := raw_body.get_string_from_utf8()

	var parsed = {}
	if text != "":
		var json := JSON.new()
		if json.parse(text) == OK:
			parsed = json.get_data()

	if response_code >= 200 and response_code < 300:
		if typeof(parsed) == TYPE_DICTIONARY:
			parsed["ok"] = true
		elif typeof(parsed) == TYPE_ARRAY:
			parsed = {"ok": true, "items": parsed}
		return parsed
	else:
		var msg = "Request failed (%d)" % response_code
		if typeof(parsed) == TYPE_DICTIONARY and parsed.has("error"):
			msg = parsed["error"]

		# SIGNED OUT FROM ANOTHER DEVICE.
		#
		# The backend allows one active session per account. When someone
		# signs in elsewhere, every token issued earlier stops working and
		# the server answers 401 with this code.
		#
		# The saved session is cleared here rather than left on disk. A dead
		# token would otherwise be reloaded on the next launch and fail every
		# request with no explanation, which looks to the player like the
		# game is simply broken.
		#
		# The token check stops this firing once per in-flight request:
		# several calls can be waiting at the same moment, and the player
		# should be told once, not five times.
		if response_code == 401 and typeof(parsed) == TYPE_DICTIONARY \
				and String(parsed.get("code", "")) == "SESSION_REPLACED":
			if token != "":
				logout()
				session_replaced.emit(msg)

		# Carry the server's own fields through instead of flattening every
		# failure to a message. A refusal often says something useful --
		# FUNDING_LIMIT arrives with how many saplings are actually left --
		# and a caller cannot act on what it never receives.
		var out := {"ok": false, "error": msg}
		if typeof(parsed) == TYPE_DICTIONARY:
			for k in parsed.keys():
				if k != "ok" and k != "error":
					out[k] = parsed[k]
		return out

func _request(path: String, method: int, body: Dictionary = {}, auth: bool = true) -> Dictionary:
	return await _request_full(BASE_URL + path, method, body, auth)

# ---------------- Auth ----------------

func register(p_username: String, password: String, email: String = "", age: String = "", gender: String = "") -> Dictionary:
	var res := await _request("/register", HTTPClient.METHOD_POST,
		{"username": p_username, "password": password, "email": email, "age": age, "gender": gender}, false)
	if res.get("ok", false):
		token = res["token"]
		player_id = res["player_id"]
		username = res["username"]
		_save_session()
	return res

func login(p_username: String, password: String) -> Dictionary:
	var res := await _request("/login", HTTPClient.METHOD_POST,
		{"username": p_username, "password": password}, false)
	if res.get("ok", false):
		token = res["token"]
		player_id = res["player_id"]
		username = res["username"]
		_save_session()
	return res

## Forgot password, step 1: emails a 6-digit code. identifier is the
## username or the email on the account. The reply is the same whether or
## not the account exists.
func forgot_password(identifier: String) -> Dictionary:
	return await _request("/forgot-password", HTTPClient.METHOD_POST,
		{"identifier": identifier}, false)

## Forgot password, step 2: sets the new password using the emailed code.
func reset_password(identifier: String, code: String, new_password: String) -> Dictionary:
	return await _request("/reset-password", HTTPClient.METHOD_POST,
		{"identifier": identifier, "code": code, "new_password": new_password}, false)

# ---------------- Progress (auto-save / load) ----------------

func load_progress() -> Dictionary:
	return await _request("/progress", HTTPClient.METHOD_GET)

func save_progress(leaf_count: int, leaves_by_type: Dictionary, seeds: Dictionary, selected_seed: String, pos: Vector2, planted_trees: Dictionary, total_leaves_collected: int) -> Dictionary:
	return await _request("/progress", HTTPClient.METHOD_POST, {
		"leaf_count": leaf_count,
		"leaves_by_type": leaves_by_type,
		"seeds": seeds,
		"selected_seed": selected_seed,
		"pos_x": pos.x,
		"pos_y": pos.y,
		"planted_trees": planted_trees,
		"total_leaves_collected": total_leaves_collected
	})

func sell_leaves(leaves_by_type: Dictionary) -> Dictionary:
	return await _request("/sell-leaves", HTTPClient.METHOD_POST, {"leaves_by_type": leaves_by_type})

func get_seed_types() -> Dictionary:
	return await _request("/seed-types", HTTPClient.METHOD_GET)

func buy_seed(seed_type_key: String) -> Dictionary:
	return await _request("/buy-seed", HTTPClient.METHOD_POST, {"seed_type_key": seed_type_key})

func water_tree_event() -> Dictionary:
	return await _request("/water-tree", HTTPClient.METHOD_POST)

# ---------------- Achievements and badges ----------------

## The merged collection for the signed-in player: every achievement and
## badge, with per-item progress and whether its reward is still unclaimed.
## Returns { ok, items: [ { id, name, description, reward_coins,
##           target_value, current_value, is_unlocked, is_claimed,
##           can_claim }, ... ] }
func get_achievements() -> Dictionary:
	return await _request("/achievements", HTTPClient.METHOD_GET)

## Pays out one unlocked item's coin reward. The server does this inside a
## transaction and refuses a second claim, so tapping CLAIM twice or losing
## the reply and retrying can never double-pay.
## Returns { ok, coins_awarded, coin_balance }
func claim_achievement(achievement_id: int) -> Dictionary:
	return await _request("/achievements/%d/claim" % achievement_id, HTTPClient.METHOD_POST)

# ---------------- GCash coin purchases ----------------

## Public: list of active coin packages + where to send GCash payment.
## Returns { ok, packages: [...], gcash: { number, name, qr_url } }
func get_packages() -> Dictionary:
	return await _request_full(PACKAGES_URL, HTTPClient.METHOD_GET, {}, false)

## Uploads a GCash receipt screenshot. The server stores it and reads it
## with OCR. Returns { ok, receipt_id, reference_number, reference_display,
## amount, confidence, warnings: [...] }. A receipt OCR could not read still
## comes back ok -- reference_number is just null and the player types it.
func scan_receipt(image_bytes: PackedByteArray) -> Dictionary:
	return await _request("/receipts/scan", HTTPClient.METHOD_POST, {
		"image_base64": Marshalls.raw_to_base64(image_bytes)
	})

## Submits a purchase request for admin verification. receipt_id comes from
## scan_receipt(); the server refuses a purchase without one.
func submit_purchase(package_id: int, amount_paid: float, gcash_reference_number: String, receipt_id: int) -> Dictionary:
	return await _request("/purchase", HTTPClient.METHOD_POST, {
		"package_id": package_id,
		"amount_paid": amount_paid,
		"gcash_reference_number": gcash_reference_number,
		"receipt_id": receipt_id
	})

## Returns the player's last 10 purchase requests with their status.
func get_purchase_status() -> Dictionary:
	return await _request("/purchase-status", HTTPClient.METHOD_GET)

func get_wallet() -> Dictionary:
	return await _request("/wallet", HTTPClient.METHOD_GET)

# ---------------- Weekly tasks ----------------

## Returns { ok, week_start, tasks: [ {task_id, title, description, task_type,
## target_amount, reward_coins, reward_points, progress, is_completed,
## is_reward_claimed, completed_at}, ... ] }
func get_weekly_tasks() -> Dictionary:
	return await _request("/weekly-tasks", HTTPClient.METHOD_GET)

## Claims the reward for a completed task. Server rejects it if not
## completed yet or already claimed.
func claim_task_reward(task_id) -> Dictionary:
	return await _request("/weekly-tasks/%s/claim" % str(task_id), HTTPClient.METHOD_POST)

# ---------------- Rewarded ads ----------------

## Server-authoritative check: can the player watch an ad right now?
## Returns { ok, eligible, reason, ads_watched_today, ads_watched_this_hour,
## max_per_hour, max_per_day, cooldown_seconds_remaining }
func check_ad_eligibility() -> Dictionary:
	return await _request("/ad-status", HTTPClient.METHOD_GET)

## Tells the server the player finished watching a rewarded ad. The server
## re-checks eligibility itself (never trusts the client) before granting it.
func watch_ad() -> Dictionary:
	return await _request("/ad-watched", HTTPClient.METHOD_POST)

## Generic "I did something" ping for actions with no dedicated endpoint yet
## (e.g. planting). Feeds the same gate that ad eligibility checks.
func record_action() -> Dictionary:
	return await _request("/action", HTTPClient.METHOD_POST)

# ---------------- Notifications ----------------

func get_notifications(limit: int = 30) -> Dictionary:
	return await _request("/notifications?limit=%d" % limit, HTTPClient.METHOD_GET)

func mark_notification_read(notification_id) -> Dictionary:
	return await _request("/notifications/%s/read" % str(notification_id), HTTPClient.METHOD_PATCH)

func mark_all_notifications_read() -> Dictionary:
	return await _request("/notifications/all/read", HTTPClient.METHOD_PATCH)

# ---------------- Coin-to-sapling conversion ----------------

func get_conversion_progress() -> Dictionary:
	return await _request("/conversion-progress", HTTPClient.METHOD_GET)

## project_id is required: every sapling goes to an admin-created project.
func convert_coins_to_saplings(sapling_count: int, project_id: int) -> Dictionary:
	return await _request("/convert", HTTPClient.METHOD_POST, {
		"sapling_count": sapling_count,
		"project_id": project_id
	})

## Reforestation projects the admin opened for sponsorship.
## Returns { ok, projects: [ { project_id, title, description, ngo_name,
##   tree_species, location, image_url, target_saplings,
##   sponsored_saplings, remaining_saplings, progress_percent }, ... ] }
func get_projects() -> Dictionary:
	return await _request("/projects", HTTPClient.METHOD_GET)

func get_sponsorships() -> Dictionary:
	return await _request("/sponsorships", HTTPClient.METHOD_GET)

## Lightweight balance check — used by the HUD's periodic coin sync.
func get_coin_balance() -> Dictionary:
	return await _request("/coin-balance", HTTPClient.METHOD_GET)

# ---------------- Leaderboard ----------------

## type: "global" (all time), "weekly", or "monthly"
func get_leaderboard(type: String = "global", limit: int = 50) -> Dictionary:
	return await _request("/leaderboard?type=%s&limit=%d" % [type, limit], HTTPClient.METHOD_GET)

func get_my_leaderboard_position() -> Dictionary:
	return await _request("/leaderboard/my-position", HTTPClient.METHOD_GET)

# ---------------- Tutorial ----------------

## Saves how far the player has got through the tutorial.
func set_tutorial_step(step: int) -> Dictionary:
	return await _request("/tutorial-step", HTTPClient.METHOD_POST, {
		"step": step
	})
