extends Button

# Attach this to ANY Button you design (e.g. a "📺 Watch Ad" button near
# your watering UI, or a global button — your choice, your layout).
#
# When pressed: finds the tree the player is standing on and offers a
# rewarded ad to instantly skip its current wait (growing or leaf drop).
#
# Requires the "Ads" autoload (AdManager.gd, named "Ads") and the player
# node to exist at /root/Game/Player (adjust PLAYER_PATH below if your
# scene tree differs).

const PLAYER_PATH := "/root/Game/Player"

func _ready() -> void:
	pressed.connect(_on_pressed)

func _on_pressed() -> void:
	if not has_node("/root/Ads"):
		print("Ads autoload not found — add AdManager.gd as an autoload named 'Ads'.")
		return
	if not has_node(PLAYER_PATH):
		print("Player node not found at ", PLAYER_PATH, " — update PLAYER_PATH in AdButtonTrigger.gd.")
		return

	get_node(PLAYER_PATH).watch_ad_for_current_tree()
