# CASE-069  Music Volume Bar
# Module: Player Engagement and Progression   Function: Settings -- Music Volume
#
# Player drags the music bar in the settings panel.
# Expected: the music gets louder or quieter as the bar moves.
#
# The bar itself is a rectangle the panel draws; what it does on every
# drag is call AudioSettings.set_music_volume(). This checks that call --
# that the stored level follows the bar, that the mixer follows the
# stored level, and that a bar dragged past either end is held at the end
# rather than running off.
#
#   godot --headless --path . --script res://tests/CASE_069.gd

extends SceneTree

const T := preload("res://tests/t.gd")


var _ran := false


## The test body runs on the first frame rather than in _initialize(),
## because a node added before the tree is active never receives _ready().
func _process(_delta: float) -> bool:
	if _ran:
		return true
	_ran = true

	var t := T.Runner.new("CASE_069")

	var audio = preload("res://scripts/AudioSettings.gd").new()
	audio.name = "AudioSettings"
	root.add_child(audio)

	var bus := AudioServer.get_bus_index("Music")
	t.check("the Music bus exists once AudioSettings has started", bus >= 0)

	# --- the bar is dragged to about three quarters ---
	audio.set_music_volume(0.75)
	t.equal("the stored music level follows the bar", audio.music_volume, 0.75)
	t.near("the mixer is set to the matching level in decibels",
		AudioServer.get_bus_volume_db(bus), linear_to_db(0.75), 0.001)
	t.check("the bus is not muted at three quarters",
		not AudioServer.is_bus_mute(bus))

	# --- dragged down to a quarter ---
	audio.set_music_volume(0.25)
	t.equal("the stored level follows the bar back down", audio.music_volume, 0.25)
	t.near("and so does the mixer",
		AudioServer.get_bus_volume_db(bus), linear_to_db(0.25), 0.001)

	# --- dragged past the ends ---
	audio.set_music_volume(1.9)
	t.equal("a bar dragged past the right end stops at full", audio.music_volume, 1.0)
	audio.set_music_volume(-0.4)
	t.equal("a bar dragged past the left end stops at nothing", audio.music_volume, 0.0)

	# --- the sound bar is a separate control ---
	audio.set_sfx_volume(0.6)
	audio.set_music_volume(0.3)
	t.equal("moving the music bar leaves the sound level alone", audio.sfx_volume, 0.6)

	quit(t.finish("CASE-069: dragging the music bar changes the music volume"))
	return true
