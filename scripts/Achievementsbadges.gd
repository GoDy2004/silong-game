extends Control

# ============================================================
# SILONG — ACHIEVEMENTS AND BADGES
#
# Drives res://scenes/Achievement-Badges.tscn, your teammate's
# Figma layout. The scene is NOT modified: every tile, the popup
# and the reward panel are the nodes that are already in it.
#
# TWO WAYS TO CLAIM
#   One at a time ... tap a medallion, read what it was for, tap CLAIM
#                     on the details card.
#   Claim All ....... the "claim-all_button" at the bottom of the board.
#                     It appears only when at least one reward is waiting,
#                     carries the count, and pays them out one request at
#                     a time so the server's per-item transaction and its
#                     refusal of a second claim both still apply.
#                     A partial failure is reported honestly: the rewards
#                     that went through are kept, the rest stay claimable.
#
# HOW TILES ARE FILLED
#   The script walks the rows under
#       TextureRect/ScrollContainer/VBoxContainer
#   and picks up every Button whose name ends in "_button".
	#   The name becomes a slug:
#       "dedicated-planter_button"  ->  "dedicated-planter"
#   and that slug is matched against the item's name from the
#   server ("Dedicated Planter" -> "dedicated-planter").
#
#   So to add a new achievement later you only add a Button to a
#   row and name it after the achievement. No code change.
#
#   Anything that doesn't match is printed to the console on open,
#   in both directions — buttons with no server item, and server
#   items with no button — so you always know what to rename.
#
# STATES
#   earned + reward waiting ... full colour, gift icon showing
#   earned + already claimed . full colour, no gift icon
#   locked ................... dimmed, still tappable (shows progress)
#   no matching server item .. very dim and not tappable
# ============================================================

# ---- Tunables (safe to nudge in the Inspector) ----

## Tint for items the player hasn't earned yet.
@export var locked_tint := Color(0.42, 0.42, 0.42, 1.0)
## Tint for tiles that have no matching item on the server.
@export var unmatched_tint := Color(0.22, 0.22, 0.22, 0.65)
## Size of the CLAIM button on the details card. Its position is worked
## out at runtime from the card's real rectangle, so it lands correctly
## whatever size the game window is.
@export var claim_button_size := Vector2(220, 44)
## The popup card grows by this much while a CLAIM button is showing,
## so the button sits inside the card instead of hanging off it.
@export var popup_grow_for_claim := 58.0
## Nudge for the CLAIM button inside the popup, in pixels, if you want it
## sitting slightly higher or lower on the card.
@export var claim_button_nudge := Vector2.ZERO
## Print the match report to the console every time the panel opens.
@export var log_match_report := true

# ---- Scene paths (these must match the .tscn) ----

const ROWS_PATH := "TextureRect/ScrollContainer/VBoxContainer"
const POPUP_PATH := "AchievementDetailsPopup"
const REWARD_PATH := "Reward"

# ---- Runtime state ----

var _tiles: Dictionary = {}        # slug -> Array[Button]
var _item_for: Dictionary = {}     # Button -> item Dictionary
var _items: Array = []
var _open_item: Dictionary = {}
var _busy := false

@onready var _popup: Control = get_node_or_null(POPUP_PATH)
@onready var _reward_panel: Control = get_node_or_null(REWARD_PATH)
@onready var _claim_all_button: Button = get_node_or_null("claim-all_button")   # hidden on purpose
@onready var _backdrop: Button = get_node_or_null("close-button")

var _popup_claim: Button = null
var _popup_bg: Panel = null
var _popup_bg_base_bottom := 0.0
var _claim_all_base_text := "Claim All"


# ============================================================
# Setup
# ============================================================

func _ready() -> void:
	visible = false
	if _popup != null:
		_popup.visible = false
	if _reward_panel != null:
		_reward_panel.visible = false

	_collect_tiles()
	_build_popup_claim_button()

	if _backdrop != null:
		_backdrop.pressed.connect(_on_backdrop_pressed)

	var popup_close := get_node_or_null(POPUP_PATH + "/close-button") as Button
	if popup_close != null:
		popup_close.pressed.connect(_close_popup)

	# Claim All. Hidden until the server tells us something is actually
	# waiting — a button that does nothing when tapped is worse than no
	# button, and the player cannot tell the difference from the outside.
	if _claim_all_button != null:
		_claim_all_base_text = _claim_all_button.text
		_claim_all_button.pressed.connect(_on_claim_all_pressed)
		_claim_all_button.visible = false

	# The big "Claim Reward" panel isn't part of the flow any more: its
	# CLAIM button has been moved onto the details card (see below), and
	# rewards are claimed one at a time from there.
	if _reward_panel != null:
		_reward_panel.visible = false


## Walks the six rows and registers every "<name>_button" it finds.
func _collect_tiles() -> void:
	_tiles.clear()
	var rows := get_node_or_null(ROWS_PATH)
	if rows == null:
		push_error("[Achievements] Rows container not found at %s" % ROWS_PATH)
		return

	for row in rows.get_children():
		for child in row.get_children():
			if not (child is Button):
				continue
			var button := child as Button
			if not button.name.ends_with("_button"):
				continue
			var slug := _slug(String(button.name).trim_suffix("_button"))
			if not _tiles.has(slug):
				_tiles[slug] = []
			_tiles[slug].append(button)
			button.pressed.connect(_on_tile_pressed.bind(button))

			# Hide the gift marker until we know there's a reward waiting.
			var gift := button.get_node_or_null("gift-icon") as CanvasItem
			if gift != null:
				gift.visible = false


## Moves YOUR "claim-button(reusable)" out of the Reward panel and onto
## the details card. The real node is used, not a copy, so whatever you
## restyle in the editor is exactly what the player taps.
func _build_popup_claim_button() -> void:
	if _popup == null:
		return
	_popup_bg = _popup.get_node_or_null("PopupBackground") as Panel
	if _popup_bg != null:
		_popup_bg_base_bottom = _popup_bg.offset_bottom

	_popup_claim = get_node_or_null(REWARD_PATH + "/claim-button(reusable)") as Button
	if _popup_claim == null:
		push_warning("[Achievements] claim-button(reusable) not found under '%s'." % REWARD_PATH)
		return

	# Reparent it. Its old parent is the Reward panel, which is hidden.
	var old_parent := _popup_claim.get_parent()
	if old_parent != null and old_parent != _popup:
		old_parent.remove_child(_popup_claim)
	if _popup_claim.get_parent() == null:
		_popup.add_child(_popup_claim)

	# In the scene this button was anchored to the bottom of the Reward
	# panel (preset 7). Those anchors would measure our offsets from the
	# wrong origin once it lives on the popup, so clear them and position
	# it outright.
	_popup_claim.layout_mode = 0
	_popup_claim.anchor_left = 0.0
	_popup_claim.anchor_top = 0.0
	_popup_claim.anchor_right = 0.0
	_popup_claim.anchor_bottom = 0.0
	_popup_claim.grow_horizontal = Control.GROW_DIRECTION_END
	_popup_claim.grow_vertical = Control.GROW_DIRECTION_END

	_popup_claim.visible = false
	_popup_claim.pressed.connect(_on_popup_claim_pressed)
	if log_match_report:
		print("[Achievements] using your claim-button(reusable), moved onto the popup card")


# ============================================================
# Opening / closing
# ============================================================

## Same name as Leaderboard.gd so UIController can treat them alike.
func toggle_panel() -> void:
	if visible:
		close()
	else:
		open()


func open() -> void:
	visible = true
	_close_popup()
	if _reward_panel != null:
		_reward_panel.visible = false
	await refresh()


func close() -> void:
	Sfx.play("click")
	_close_popup()
	if _reward_panel != null:
		_reward_panel.visible = false
	visible = false


## Tapping the wooden board's edge backs out one layer at a time
## instead of closing everything at once.
func _on_backdrop_pressed() -> void:
	if _popup != null and _popup.visible:
		Sfx.play("click")
		_close_popup()
		return
	close()


func _close_popup() -> void:
	if _popup != null:
		_popup.visible = false
	_open_item = {}
	# Claim All is hidden while the details card is up, because the card
	# overlaps it and a tap meant for CLAIM could land on Claim All instead.
	_update_claim_all()


# ============================================================
# Loading from the server
# ============================================================

func refresh() -> void:
	var res: Dictionary = await Api.get_achievements()
	if not res.get("ok", false):
		Toast.error(res.get("error", "Could not load achievements"))
		return

	_items = _extract_items(res)
	_apply_items()


## The backend may return the list under any of several keys, and may
## still send achievements and badges in two separate arrays. Take
## whatever is there and merge it into one list.
func _extract_items(res: Dictionary) -> Array:
	var out: Array = []
	for key in ["items", "achievements", "badges", "data", "collection"]:
		var v = res.get(key)
		if typeof(v) == TYPE_ARRAY:
			out.append_array(v)

	# Drop duplicates that appear in more than one array.
	var seen := {}
	var unique: Array = []
	for item in out:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var key := "%s|%s" % [str(item.get("id", "")), _slug(_display_name(item))]
		if seen.has(key):
			continue
		seen[key] = true
		unique.append(item)
	return unique


func _apply_items() -> void:
	_item_for.clear()

	var matched_slugs := {}

	for item in _items:
		var slug := _slug(_display_name(item))
		if not _tiles.has(slug):
			continue
		matched_slugs[slug] = true
		for button in _tiles[slug]:
			_item_for[button] = item
			_paint_tile(button, item)

	# Tiles with nothing behind them: dim and disable.
	for slug in _tiles.keys():
		if matched_slugs.has(slug):
			continue
		for button in _tiles[slug]:
			button.modulate = unmatched_tint
			button.disabled = true
			var gift := button.get_node_or_null("gift-icon") as CanvasItem
			if gift != null:
				gift.visible = false

	_update_claim_all()

	if log_match_report:
		_print_match_report(matched_slugs)


func _paint_tile(button: Button, item: Dictionary) -> void:
	var unlocked := _is_unlocked(item)
	button.disabled = false
	button.modulate = Color(1, 1, 1, 1) if unlocked else locked_tint

	var gift := button.get_node_or_null("gift-icon") as CanvasItem
	if gift != null:
		gift.visible = _can_claim(item)


func _print_match_report(matched_slugs: Dictionary) -> void:
	var unmatched_buttons: Array = []
	for slug in _tiles.keys():
		if not matched_slugs.has(slug):
			unmatched_buttons.append(slug)
		elif _tiles[slug].size() > 1:
			print("[Achievements] '%s' has %d buttons in the scene — they will all show the same item. Rename the extra one." % [slug, _tiles[slug].size()])

	var unmatched_items: Array = []
	for item in _items:
		var slug := _slug(_display_name(item))
		if not _tiles.has(slug):
			unmatched_items.append("%s  (rename a button to: %s_button)" % [_display_name(item), slug])

	print("[Achievements] %d items from server, %d tile slots in scene." % [_items.size(), _tiles.size()])
	if not unmatched_buttons.is_empty():
		print("[Achievements] Buttons with no server item: ", unmatched_buttons)
	if not unmatched_items.is_empty():
		print("[Achievements] Server items with no button:")
		for line in unmatched_items:
			print("    ", line)


# ============================================================
# Details popup
# ============================================================

func _on_tile_pressed(button: Button) -> void:
	if not _item_for.has(button):
		return
	Sfx.play("click")
	_show_popup(_item_for[button], button)


func _show_popup(item: Dictionary, button: Button) -> void:
	if _popup == null:
		return
	_open_item = item

	# Reuse the tile's own artwork so the popup always matches.
	var icon := _popup.get_node_or_null("AchievementBadgesIcon") as TextureRect
	if icon != null and button.icon != null:
		icon.texture = button.icon

	_set_label(_popup, "AchievementBadgeName", _display_name(item))
	_set_label(_popup, "Description", str(item.get("description", "")))

	var coins := _reward_coins(item)
	_set_label(_popup, "Reward", "+ %d coins" % coins if coins > 0 else "")

	var current := _current_value(item)
	var target := _target_value(item)
	if _is_unlocked(item):
		current = target
	_set_progress(current, target)
	_set_label(_popup, "ProgressLabel", "%d / %d" % [current, target] if target > 0 else "")

	var claimable := _can_claim(item)

	if log_match_report:
		print("[Achievements] opened '%s' — unlocked=%s claimed=%s coins=%d can_claim=%s"
			% [_display_name(item), _is_unlocked(item), _is_claimed(item),
			   _reward_coins(item), claimable])

	# Make room for the CLAIM button so it sits on the card, not under it.
	if _popup_bg != null:
		_popup_bg.offset_bottom = _popup_bg_base_bottom + (popup_grow_for_claim if claimable else 0.0)

	if _popup_claim != null:
		_popup_claim.visible = claimable
		_popup_claim.disabled = _busy

	# Out of the way while the card is open — see _close_popup().
	if _claim_all_button != null:
		_claim_all_button.visible = false

	_popup.visible = true

	# Park the button against the bottom of the card using the card's real
	# on-screen rectangle. Hard-coded offsets are fragile: they assume the
	# scene renders at the size it was designed at. This does not.
	if claimable and _popup_claim != null and _popup_bg != null:
		await get_tree().process_frame     # let the layout settle first
		if _popup.visible and _popup_claim.visible:
			_park_claim_button()


## Centres the CLAIM button on the bottom edge of the popup card, using
## the card's actual rect rather than design-time coordinates.
func _park_claim_button() -> void:
	var card_pos: Vector2 = _popup_bg.position
	var card_size: Vector2 = _popup_bg.size
	if card_size.x < 10.0 or card_size.y < 10.0:
		return      # layout not ready; leave the fallback position alone

	var w: float = min(claim_button_size.x, card_size.x - 24.0)
	# The button's theme may insist on being taller than we asked for; if
	# we ignored that it would grow downward and hang off the card.
	var h: float = max(claim_button_size.y, _popup_claim.get_combined_minimum_size().y)
	_popup_claim.offset_left = card_pos.x + (card_size.x - w) * 0.5
	_popup_claim.offset_right = _popup_claim.offset_left + w
	_popup_claim.offset_bottom = card_pos.y + card_size.y - 10.0
	_popup_claim.offset_top = _popup_claim.offset_bottom - h
	_popup_claim.offset_left += claim_button_nudge.x
	_popup_claim.offset_right += claim_button_nudge.x
	_popup_claim.offset_top += claim_button_nudge.y
	_popup_claim.offset_bottom += claim_button_nudge.y


func _set_progress(current: int, target: int) -> void:
	var track := _popup.get_node_or_null("Panel") as Control
	var fill := _popup.get_node_or_null("Progress") as Control
	if track == null or fill == null:
		return

	var track_width: float = track.size.x
	if track_width <= 1.0:
		track_width = track.offset_right - track.offset_left

	var ratio := 0.0
	if target > 0:
		ratio = clampf(float(current) / float(target), 0.0, 1.0)

	fill.offset_left = track.offset_left
	fill.offset_right = track.offset_left + maxf(4.0, track_width * ratio)
	fill.offset_top = track.offset_top
	fill.offset_bottom = track.offset_bottom


# ============================================================
# Claiming
# ============================================================

## YOUR claim-button(reusable), now on the details card. One tap, one
## reward — there is no claim-all and no second confirmation screen.
func _on_popup_claim_pressed() -> void:
	if _busy or _open_item.is_empty():
		return
	await _claim(_open_item)


# ------------------------------------------------------------
# Claim All
# ------------------------------------------------------------

## Every reward the player has earned and not yet taken.
##
## Deliberately read from the SERVER list, not from the tiles. An item
## the scene has no button for is still money the player earned, and
## leaving it stranded because nobody drew a medallion for it would be
## the wrong way round. Duplicates are dropped by id so a reward that
## appears in both the achievements and badges arrays is claimed once.
func _claimable_items() -> Array:
	var out: Array = []
	var seen := {}
	for item in _items:
		if not _can_claim(item):
			continue
		var id := int(item.get("id", 0))
		if id <= 0 or seen.has(id):
			continue
		seen[id] = true
		out.append(item)
	return out


## Shows the button only when there is something to claim, and puts the
## count on it so the player knows what they are about to collect.
func _update_claim_all() -> void:
	if _claim_all_button == null:
		return

	# Never on top of the details card.
	if _popup != null and _popup.visible:
		_claim_all_button.visible = false
		return

	var pending := _claimable_items().size()
	_claim_all_button.visible = visible and pending > 0
	_claim_all_button.disabled = _busy
	_claim_all_button.text = "%s (%d)" % [_claim_all_base_text, pending] if pending > 0 else _claim_all_base_text


func _set_claim_buttons_busy(busy: bool) -> void:
	if _popup_claim != null:
		_popup_claim.disabled = busy

	if busy:
		if _claim_all_button != null:
			_claim_all_button.disabled = true
			_claim_all_button.text = "Claiming..."
	else:
		# Restored here rather than by the caller, so a claim that FAILS
		# cannot leave the button reading "Claiming..." forever.
		_update_claim_all()


func _on_claim_all_pressed() -> void:
	if _busy:
		return
	var pending := _claimable_items()
	if pending.is_empty():
		# The list went stale between the paint and the tap.
		_update_claim_all()
		return
	Sfx.play("click")
	await _claim_all(pending)


## Pays out every waiting reward, ONE REQUEST AT A TIME.
##
## Not batched on purpose. The backend claims a single achievement inside
## a transaction and refuses a second claim on the same one, and that is
## what makes a double payout impossible. Firing them in parallel, or
## inventing a bulk endpoint, would hand that guarantee back.
##
## A failure part way through is reported as what it is: the rewards that
## went through are kept, and the rest stay claimable for another try.
func _claim_all(pending: Array) -> void:
	_busy = true
	_set_claim_buttons_busy(true)

	var total_coins := 0
	var claimed := 0
	var failed := 0
	var last_error := ""

	for item in pending:
		var id := int(item.get("id", 0))
		if id <= 0:
			failed += 1
			continue

		var res: Dictionary = await Api.claim_achievement(id)
		if res.get("ok", false):
			claimed += 1
			total_coins += int(res.get("coins_awarded", _reward_coins(item)))
		else:
			failed += 1
			last_error = str(res.get("error", ""))

	_busy = false
	_set_claim_buttons_busy(false)

	if claimed > 0:
		Sfx.play("claim")
		Toast.success("+%d coins from %d reward%s!" % [total_coins, claimed, "" if claimed == 1 else "s"])

	if failed > 0:
		if claimed == 0:
			Sfx.play("error")
			Toast.error(last_error if last_error != "" else "Could not claim your rewards")
		else:
			# Partial success. Say so rather than letting the happy toast
			# imply everything was collected.
			Toast.error("%d reward%s could not be claimed. Try again." % [failed, "" if failed == 1 else "s"])

	_close_popup()
	await refresh()


## Single payout. One request, one item. The backend does it inside a
## transaction and refuses a second claim, so a double-tap or a retry
## after a lost reply can never pay twice.
func _claim(item: Dictionary) -> void:
	var id := int(item.get("id", 0))
	if id <= 0:
		Toast.error("This item has no id — cannot claim.")
		return

	_busy = true
	_set_claim_buttons_busy(true)

	var res: Dictionary = await Api.claim_achievement(id)

	_busy = false
	_set_claim_buttons_busy(false)

	if res.get("ok", false):
		Sfx.play("claim")
		var coins := int(res.get("coins_awarded", _reward_coins(item)))
		Toast.success("+%d coins claimed!" % coins)
		_close_popup()
		await refresh()
	else:
		Sfx.play("error")
		Toast.error(res.get("error", "Could not claim this reward"))


# ============================================================
# Reading the server's item dictionaries
#
# Field names have changed once already during this project, so
# every value is read through a list of likely keys instead of
# one hard-coded name. If the backend renames a column the panel
# keeps working.
# ============================================================

func _pick(item: Dictionary, keys: Array, fallback = null):
	for key in keys:
		if item.has(key) and item[key] != null:
			return item[key]
	return fallback


func _is_unlocked(item: Dictionary) -> bool:
	return bool(_pick(item, ["is_unlocked", "unlocked", "earned", "is_earned"], false))


func _is_claimed(item: Dictionary) -> bool:
	return bool(_pick(item, ["is_claimed", "reward_claimed", "claimed"], false))


## A reward is claimable only if the player has actually earned the item.
## The server's can_claim flag is trusted, but never on its own: a locked
## item must never show a gift marker or a CLAIM button, whatever the
## backend says.
func _can_claim(item: Dictionary) -> bool:
	if not _is_unlocked(item):
		return false
	if _is_claimed(item):
		return false
	if _reward_coins(item) <= 0:
		return false
	if item.has("can_claim"):
		return bool(item["can_claim"])
	return true


## achievements.title vs badges.name — read whichever is there.
func _display_name(item: Dictionary) -> String:
	return str(_pick(item, ["name", "title", "achievement_title", "badge_name"], ""))


func _reward_coins(item: Dictionary) -> int:
	return int(_pick(item, ["reward_coins", "coin_reward", "coins", "reward"], 0))


func _current_value(item: Dictionary) -> int:
	return int(_pick(item, ["current_value", "progress", "current"], 0))


func _target_value(item: Dictionary) -> int:
	return int(_pick(item, ["target_value", "condition_value", "requirement", "goal", "target"], 0))


# ============================================================
# Helpers
# ============================================================

## "Dedicated Planter" and "dedicated-planter" both become
## "dedicated-planter", so scene names and database names line up.
func _slug(text: String) -> String:
	var out := ""
	var lower := text.strip_edges().to_lower()
	for i in lower.length():
		var c := lower[i]
		if (c >= "a" and c <= "z") or (c >= "0" and c <= "9"):
			out += c
		elif out.length() > 0 and not out.ends_with("-"):
			out += "-"
	return out.trim_suffix("-")


func _set_label(root: Node, node_name: String, text: String) -> void:
	var label := root.get_node_or_null(node_name) as Label
	if label != null:
		label.text = text
