# INT-027  Player Engagement and Progression  →  Audio System
# Process: Player sets the music and sound levels
#
# Expected: both levels take effect at once and are applied again the
# next time the game is started, having been written to the device.
#
# THE SEAM. The settings panel holds two bars; the audio system holds two
# mixer buses and a file on the device. The panel never touches the mixer
# itself -- it hands a level to AudioSettings, which applies it and writes
# it down. This test moves both bars, checks the mixer followed, then
# closes the audio system and builds a fresh one the way the game does at
# launch, and checks the levels came back.
#
#   godot --headless --path . --script res://tests/INT_027.gd

extends SceneTree

const T := preload("res://tests/t.gd")

var _ran := false


func _process(_delta: float) -> bool:
	if _ran:
		return false
	_ran = true

	var t := T.Runner.new("INT_027")
	var script = preload("res://scripts/AudioSettings.gd")

	# start from nothing, so a file left by an earlier run cannot carry
	# this test on its own
	if FileAccess.file_exists(script.SAVE_PATH):
		DirAccess.remove_absolute(script.SAVE_PATH)

	var audio = script.new()
	audio.name = "AudioUnderTest"
	root.add_child(audio)

	var music := AudioServer.get_bus_index("Music")
	var sfx := AudioServer.get_bus_index("SFX")
	t.check("both mixer buses exist", music >= 0 and sfx >= 0)

	# ---------- MODULE A: the player moves the two bars ----------
	audio.set_music_volume(0.35)
	audio.set_sfx_volume(0.65)

	# ---------- THE HAND-OFF (1): the mixer followed at once ----------
	t.near("the music bus is at the level the bar was left at",
		AudioServer.get_bus_volume_db(music), linear_to_db(0.35), 0.001)
	t.near("and the sound bus at its own",
		AudioServer.get_bus_volume_db(sfx), linear_to_db(0.65), 0.001)
	t.check("neither channel is muted at these levels",
		not AudioServer.is_bus_mute(music) and not AudioServer.is_bus_mute(sfx))

	# ---------- THE HAND-OFF (2): and it was written to the device ----------
	audio.save()
	t.check("the settings file exists on the device",
		FileAccess.file_exists(script.SAVE_PATH))

	var f := FileAccess.open(script.SAVE_PATH, FileAccess.READ)
	var stored = f.get_var() if f != null else null
	if f != null:
		f.close()
	t.check("and it holds what the bars were set to  (got %s)" % [stored],
		typeof(stored) == TYPE_DICTIONARY
			and is_equal_approx(float(stored.get("music", -1.0)), 0.35)
			and is_equal_approx(float(stored.get("sfx", -1.0)), 0.65))

	# ---------- the game is closed ----------
	root.remove_child(audio)
	audio.free()

	# ---------- MODULE B: and started again ----------
	var relaunched = script.new()
	relaunched.name = "AudioAfterRestart"
	root.add_child(relaunched)

	t.equal("the music level came back", relaunched.music_volume, 0.35)
	t.equal("the sound level came back", relaunched.sfx_volume, 0.65)
	t.near("and the mixer was set from the stored level, not from a default",
		AudioServer.get_bus_volume_db(music), linear_to_db(0.35), 0.001)
	t.near("for the sound bus as well",
		AudioServer.get_bus_volume_db(sfx), linear_to_db(0.65), 0.001)

	# ---------- with no file, a first launch starts at the defaults ----------
	root.remove_child(relaunched)
	relaunched.free()
	DirAccess.remove_absolute(script.SAVE_PATH)

	var fresh = script.new()
	fresh.name = "AudioFirstLaunch"
	root.add_child(fresh)
	t.equal("a first-ever launch uses the default music level",
		fresh.music_volume, script.DEFAULT_MUSIC)
	t.equal("and the default sound level", fresh.sfx_volume, script.DEFAULT_SFX)

	quit(t.finish("INT-027: both levels take effect at once and survive a restart"))
	return true
