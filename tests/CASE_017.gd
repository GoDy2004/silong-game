# CASE-017  Logging Out from the In-Game Menu
# Module: Registration and Login       Function: Login / Logout
#
# Player chooses to log out from the in-game menu.
# Expected: the stored session is deleted and the player is returned to
# the login screen.
#
# This checks what logging out leaves behind: no token in memory and no
# session file on disk, so the next launch asks for a password instead of
# walking straight back into the farm.
#
#   godot --headless --path . --script res://tests/CASE_017.gd

extends SceneTree

const T := preload("res://tests/t.gd")


var _ran := false


## The test body runs on the first frame rather than in _initialize(),
## because a node added before the tree is active never receives _ready().
func _process(_delta: float) -> bool:
	if _ran:
		return true
	_ran = true

	var t := T.Runner.new("CASE_017")

	var script = preload("res://scripts/Api.gd")
	var api = script.new()
	api.name = "ApiUnderTest"
	root.add_child(api)

	# --- a signed-in player, with the session written to disk as a real
	#     sign-in writes it ---
	api.token = "a-signed-in-token"
	api.player_id = 7
	api.username = "Fan_01"
	api._save_session()

	t.check("the player is signed in", api.is_logged_in())
	t.check("and the session is stored on the device",
		FileAccess.file_exists(script.SESSION_PATH))

	# --- the player chooses Log Out ---
	api.logout()

	t.check("the token is cleared from memory", api.token == "")
	t.equal("the player id is cleared", api.player_id, -1)
	t.equal("the username is cleared", api.username, "")
	t.check("is_logged_in() now reports signed out", not api.is_logged_in())
	t.check("and the stored session is deleted from the device",
		not FileAccess.file_exists(script.SESSION_PATH))

	# --- the next launch finds nothing to resume ---
	var next_launch = script.new()
	next_launch.name = "ApiNextLaunch"
	root.add_child(next_launch)

	t.check("a fresh launch has no token to reuse", next_launch.token == "")
	t.check("so the login screen is where the player lands",
		not next_launch.is_logged_in())

	quit(t.finish("CASE-017: logging out clears the session from memory and from disk"))
	return true
