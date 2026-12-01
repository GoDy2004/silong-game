# CASE-073  Volume Settings Survive a Restart
# Module: Player Engagement and Progression   Function: Settings -- Persistence
#
# Player sets the two levels, closes the game completely and opens it
# again.
# Expected: both bars are where they were left.
#
# Closing and reopening is reproduced here by writing the settings, then
# building a second AudioSettings from scratch -- which is what the
# autoload does at launch. If the levels came back by accident from the
# first object still being in memory, the second one would not have them.
#
#   godot --headless --path . --script res://tests/CASE_073.gd

extends SceneTree

const T := preload("res://tests/t.gd")


var _ran := false


## The test body runs on the first frame rather than in _initialize(),
## because a node added before the tree is active never receives _ready().
func _process(_delta: float) -> bool:
	if _ran:
		return true
	_ran = true

	var t := T.Runner.new("CASE_073")
	var script = preload("res://scripts/AudioSettings.gd")

	# start from nothing, so a file left by an earlier run cannot pass
	# this test on its own
	if FileAccess.file_exists(script.SAVE_PATH):
		DirAccess.remove_absolute(script.SAVE_PATH)

	# --- the player sets the two bars and lets go ---
	var first = script.new()
	first.name = "AudioSettings"
	root.add_child(first)

	first.set_music_volume(0.35)
	first.set_sfx_volume(0.65)
	first.save()

	t.check("the settings file is written when the bar is let go",
		FileAccess.file_exists(script.SAVE_PATH))

	# --- the game is closed ---
	root.remove_child(first)
	first.free()

	# --- and opened again ---
	var second = script.new()
	second.name = "AudioSettings"
	root.add_child(second)

	t.equal("the music bar is where it was left", second.music_volume, 0.35)
	t.equal("the sound bar is where it was left", second.sfx_volume, 0.65)

	var music := AudioServer.get_bus_index("Music")
	var sfx := AudioServer.get_bus_index("SFX")
	t.near("and the mixer is set to the saved music level",
		AudioServer.get_bus_volume_db(music), linear_to_db(0.35), 0.001)
	t.near("and to the saved sound level",
		AudioServer.get_bus_volume_db(sfx), linear_to_db(0.65), 0.001)

	# --- a first-ever launch, with no file, uses the defaults ---
	root.remove_child(second)
	second.free()
	DirAccess.remove_absolute(script.SAVE_PATH)

	var fresh = script.new()
	fresh.name = "AudioSettings"
	root.add_child(fresh)
	t.equal("a first launch starts at the default music level",
		fresh.music_volume, script.DEFAULT_MUSIC)
	t.equal("and the default sound level",
		fresh.sfx_volume, script.DEFAULT_SFX)

	quit(t.finish("CASE-073: both volume levels survive closing and reopening the game"))
	return true
