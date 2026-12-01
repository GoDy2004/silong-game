# CASE-071  Muting from the Settings Panel
# Module: Player Engagement and Progression   Function: Settings -- Mute
#
# Player taps the speaker icon beside one of the two bars.
# Expected: that channel goes silent while the other keeps playing.
#
# Tapping the speaker sets that channel's level to nothing. The mixer is
# muted rather than turned down, because turning a level fully down works
# out to negative infinity decibels, which is not a number the mixer can
# be handed.
#
#   godot --headless --path . --script res://tests/CASE_071.gd

extends SceneTree

const T := preload("res://tests/t.gd")


var _ran := false


## The test body runs on the first frame rather than in _initialize(),
## because a node added before the tree is active never receives _ready().
func _process(_delta: float) -> bool:
	if _ran:
		return true
	_ran = true

	var t := T.Runner.new("CASE_071")

	var audio = preload("res://scripts/AudioSettings.gd").new()
	audio.name = "AudioSettings"
	root.add_child(audio)

	var music := AudioServer.get_bus_index("Music")
	var sfx := AudioServer.get_bus_index("SFX")

	audio.set_music_volume(0.8)
	audio.set_sfx_volume(0.9)
	t.check("neither channel is muted to begin with",
		not AudioServer.is_bus_mute(music) and not AudioServer.is_bus_mute(sfx))

	# --- the speaker beside the music bar is tapped ---
	audio.set_music_volume(0.0)
	t.check("the music bus is muted", AudioServer.is_bus_mute(music))
	t.equal("and the stored music level is nothing", audio.music_volume, 0.0)

	t.check("the sound effects keep playing", not AudioServer.is_bus_mute(sfx))
	t.equal("at the level they were already at", audio.sfx_volume, 0.9)

	# --- and the speaker beside the sound bar ---
	audio.set_sfx_volume(0.0)
	t.check("the sound effects bus is muted too", AudioServer.is_bus_mute(sfx))

	# a level too small to hear counts as muted rather than being handed
	# to the mixer as an impossible number
	audio.set_music_volume(0.0005)
	t.check("a level below the audible threshold mutes as well",
		AudioServer.is_bus_mute(music))

	quit(t.finish("CASE-071: tapping the speaker silences that channel only"))
	return true
