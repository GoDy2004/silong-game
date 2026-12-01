# CASE-070  Sound Volume Bar
# Module: Player Engagement and Progression   Function: Settings -- Sound Volume
#
# Player drags the sound bar in the settings panel.
# Expected: the sound effects get louder or quieter as the bar moves,
# and the music is left where it was.
#
#   godot --headless --path . --script res://tests/CASE_070.gd

extends SceneTree

const T := preload("res://tests/t.gd")


var _ran := false


## The test body runs on the first frame rather than in _initialize(),
## because a node added before the tree is active never receives _ready().
func _process(_delta: float) -> bool:
	if _ran:
		return true
	_ran = true

	var t := T.Runner.new("CASE_070")

	var audio = preload("res://scripts/AudioSettings.gd").new()
	audio.name = "AudioSettings"
	root.add_child(audio)

	var sfx_bus := AudioServer.get_bus_index("SFX")
	var music_bus := AudioServer.get_bus_index("Music")
	t.check("the SFX bus exists once AudioSettings has started", sfx_bus >= 0)
	t.check("it is a different bus from Music", sfx_bus != music_bus)

	audio.set_music_volume(0.8)

	audio.set_sfx_volume(0.5)
	t.equal("the stored sound level follows the bar", audio.sfx_volume, 0.5)
	t.near("the mixer is set to the matching level in decibels",
		AudioServer.get_bus_volume_db(sfx_bus), linear_to_db(0.5), 0.001)

	audio.set_sfx_volume(1.0)
	t.near("dragged to the right end the bus is at full",
		AudioServer.get_bus_volume_db(sfx_bus), linear_to_db(1.0), 0.001)

	t.equal("the music level is untouched throughout", audio.music_volume, 0.8)
	t.near("and so is the music bus",
		AudioServer.get_bus_volume_db(music_bus), linear_to_db(0.8), 0.001)

	# the sound effects pool plays on this bus, which is what the bar reaches
	var pool := audio.get_node_or_null("/root/Sfx")
	if pool != null:
		var routed := true
		for child in pool.get_children():
			if child is AudioStreamPlayer and child.bus != "SFX":
				routed = false
		t.check("every sound effect player is on the SFX bus", routed)

	quit(t.finish("CASE-070: dragging the sound bar changes the effects volume"))
	return true
