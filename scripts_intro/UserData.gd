extends Node

var username = ""
var password = ""
var email = ""
var gender = ""
var age = ""

# --- Backend session data (used by Api.gd / NotificationManager.gd) ---
# Populated by login_page.gd after a successful POST /api/game/login.
var token: String = ""
var player_id: int = -1
var game_user_id: String = ""
