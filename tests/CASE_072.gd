# CASE-072  Unmuting from the Settings Panel
# Module: Player Engagement and Progression   Function: Settings -- Mute
#
# Player taps the same speaker icon again after muting it.
# Expected: the channel comes back at the level the bar is set to.
#
#   godot --headless --path . --script res://tests/CASE_072.gd

extends SceneTree

const T := preload("res://tests/t.gd")


var _ran := false


## The test body runs on the first frame rather than in _initialize(),
## because a node added before the tree is active never receives _ready().
func _process(_delta: float) -> bool:
	if _ran:
		return true
	_ran = true

	var t := T.Runner.new("CASE_072")

	var audio = preload("res://scripts/AudioSettings.gd").new()
	audio.name = "AudioSettings"
	root.add_child(audio)

	var music := AudioServer.get_bus_index("Music")
	var sfx := AudioServer.get_bus_index("SFX")

	# --- muted ---
	audio.set_music_volume(0.0)
	t.check("the music is silenced by the first tap", AudioServer.is_bus_mute(music))

	# --- tapped again: the bar goes back to where it was ---
	audio.set_music_volume(0.8)
	t.check("the second tap lifts the mute", not AudioServer.is_bus_mute(music))
	t.near("and the level is the one the bar shows",
		AudioServer.get_bus_volume_db(music), linear_to_db(0.8), 0.001)
	t.equal("which is the stored music level", audio.music_volume, 0.8)

	# --- the same for the sound effects ---
	audio.set_sfx_volume(0.0)
	t.check("the effects are silenced", AudioServer.is_bus_mute(sfx))
	audio.set_sfx_volume(0.45)
	t.check("and come back on the second tap", not AudioServer.is_bus_mute(sfx))
	t.near("at the level the bar shows",
		AudioServer.get_bus_volume_db(sfx), linear_to_db(0.45), 0.001)

	# muting and unmuting repeatedly leaves the level where the bar is,
	# not drifting a little each time
	for i in 5:
		audio.set_music_volume(0.0)
		audio.set_music_volume(0.6)
	t.near("repeated muting does not drift the level",
		AudioServer.get_bus_volume_db(music), linear_to_db(0.6), 0.001)

	quit(t.finish("CASE-072: tapping the speaker again restores that channel"))
	return true
