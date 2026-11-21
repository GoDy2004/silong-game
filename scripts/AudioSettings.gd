extends Node

# ============================================================
# SILONG — AUDIO SETTINGS
#
# Add as an AUTOLOAD named "AudioSettings"
#   Project > Project Settings > Globals > Autoload
#   Path: res://scripts/AudioSettings.gd    Node Name: AudioSettings
#
# WHAT THIS IS FOR
#   The Settings panel only draws the two bars. The volumes themselves
#   live here, because they have to outlive the panel: the player sets
#   the music down once, closes the menu, quits the game, and it has to
#   still be down tomorrow. A value kept in the panel's script would be
#   gone the moment the panel was freed.
#
#   So the panel reads and writes through here, and this is the only
#   place that touches AudioServer or the save file.
#
# HOW THE SOUND IS SPLIT
#   Volume is set per audio BUS, not per sound. Everything on the
#   "Music" bus moves with the music bar, everything on "SFX" moves
#   with the sound bar. Those two buses come from
#   default_bus_layout.tres at the project root -- if that file is
#   missing, _ensure_buses() builds them at runtime instead so the
#   panel still works, just without the buses showing in the editor's
#   Audio tab.
# ============================================================

## Emitted whenever either volume changes, so the panel can redraw its
## bars without polling.
signal changed(music: float, sfx: float)

const SAVE_PATH := "user://silong_audio.save"

const MUSIC_BUS := "Music"
const SFX_BUS := "SFX"

## Starting values for a player who has never opened Settings. Music sits
## under the effects so it stays behind the watering and harvesting
## sounds rather than competing with them.
const DEFAULT_MUSIC := 0.8
const DEFAULT_SFX := 0.9

# ---- Background music ----
#
# THE ONE LINE WORTH SETTING. Put the exact path of the music file here
# and none of the searching below runs:
#
#     const MUSIC_PATH := "res://assets/sfx/bgm.ogg"
#
# Leave it empty and the file is hunted for instead. Do fill it in before
# building the APK: an export replaces res:// with an import map, so the
# folder listing that finds an oddly named file in the editor cannot be
# relied on there. The first editor run prints the exact line to paste.
const MUSIC_PATH := "res://assets/sfx/Game Background Music.mp3"

## Searched in order. The music sits in assets/sfx/ in this project,
## alongside the effects, so that folder comes first.
const MUSIC_FOLDERS: Array[String] = ["res://assets/sfx/", "res://assets/music/"]

## Names that mean "this is the music". Deliberately none of the effect
## names (click, water, hoe, plant, claim, error), so nothing in the sfx
## folder is mistaken for the soundtrack.
const MUSIC_NAMES: Array[String] = [
	"theme", "main_theme", "bgm", "bg_music", "bgmusic",
	"background_music", "backgroundmusic", "background",
	"music", "soundtrack",
]
const MUSIC_EXTENSIONS: Array[String] = ["ogg", "mp3", "wav"]

## Last resort when no known name matches: the longest clip in those
## folders wins, provided it runs at least this long. An effect lasts a
## second or two; music lasts minutes. This is what finds the file
## whatever it happens to be called.
const MUSIC_MIN_SECONDS := 15.0

## How often the tree is re-checked for a player of the music file that is
## still on the wrong bus. Catching it when the node is ADDED is not enough:
## a script may add the node first and assign its stream a line later, and
## at the moment it was added there was nothing to recognise. A walk of the
## tree every few seconds is far cheaper than it sounds and closes that gap.
const SWEEP_SECONDS := 3.0

## Prints, a couple of seconds after start, every audio player in the game
## with its file and its bus. Turn it off once the sound is behaving.
const DEBUG_AUDIO := true

## Scenes that should stay silent. This is an autoload, so without this it
## begins playing the moment the application launches -- over the splash
## and the login form, before the player has even signed in. Any scene
## whose file path begins with one of these keeps the music off; empty the
## list if you would rather have it playing from the very start.
const SILENT_SCENE_PREFIXES: Array[String] = ["res://scenes_intro/"]

## Set false if you would rather start the music yourself from a scene.
## Leaving it true is safe even if the game already plays its own music:
## see _on_node_added below.
const AUTOPLAY_MUSIC := true

var music_volume: float = DEFAULT_MUSIC
var sfx_volume: float = DEFAULT_SFX

var _music_player: AudioStreamPlayer = null
var _music_path := ""
var _external_music: Node = null
var _since_sweep := 0.0
var _reported := false


func _ready() -> void:
	# Keep running while the tree is paused, so music does not cut out if
	# a dialog ever pauses the game.
	process_mode = Node.PROCESS_MODE_ALWAYS

	_ensure_buses()
	_load()
	_apply()

	_music_path = _resolve_music()

	# The music may already be played by an AudioStreamPlayer sitting in
	# one of the scenes. That player would be on the Master bus, where the
	# Music bar cannot reach it, and starting a second copy here would mean
	# the same track playing twice over itself. Watching for nodes being
	# added catches it whenever its scene loads, which for a player inside
	# game.tscn is long after this autoload runs.
	get_tree().node_added.connect(_on_node_added)
	_adopt_music_in_tree(get_tree().root)

	# Deliberately not started here. _tick_music() starts it once a scene
	# that should have music is on screen, which at launch is not the case.

	# Sfx creates its player pool in code, so those players pick their bus
	# in code too -- and if Sfx is listed above this autoload, it built
	# that pool before the buses existed and they quietly fell back to
	# Master. Deferring puts this after every autoload is in the tree, so
	# the order in the list stops mattering.
	call_deferred("_route_sfx_pool")


func _process(delta: float) -> void:
	_tick_music()

	_since_sweep += delta
	if _since_sweep >= SWEEP_SECONDS:
		_since_sweep = 0.0
		_adopt_music_in_tree(get_tree().root)

	if DEBUG_AUDIO and not _reported and _since_sweep == 0.0:
		_reported = true
		print_audio_report()


## Starts, pauses and resumes the music to suit the scene on screen. Paused
## rather than stopped, so returning to the farm picks the track up where it
## left off instead of restarting the same opening bars every time.
func _tick_music() -> void:
	if not AUTOPLAY_MUSIC or _music_path == "":
		return
	# If the game plays its own music, that is its business, not ours.
	if _external_music != null and is_instance_valid(_external_music):
		return

	if _scene_wants_silence():
		if _music_player != null:
			_music_player.stream_paused = true
		return

	if _music_player == null:
		_start_music()
	elif _music_player.stream_paused:
		_music_player.stream_paused = false


func _scene_wants_silence() -> bool:
	var sc := get_tree().current_scene
	if sc == null:
		return true          # nothing loaded yet; stay quiet
	var path: String = sc.scene_file_path
	if path == "":
		return false
	for prefix: String in SILENT_SCENE_PREFIXES:
		if path.begins_with(prefix):
			return true
	return false


## Lists every audio player in the game with the file it holds and the bus
## it is on. If the music will not respond to the Music bar, the reason is
## in here: a player whose bus is Master cannot be reached by that bar.
func print_audio_report() -> void:
	print("---- SILONG audio report ----")
	print("music file in use : ", _music_path if _music_path != "" else "(none found)")
	var sc := get_tree().current_scene
	print("current scene     : ", sc.scene_file_path if sc else "(none)",
		"   silent here = ", _scene_wants_silence())
	for i in AudioServer.bus_count:
		print("bus %d %-7s volume %6.2f dB   muted %s"
			% [i, AudioServer.get_bus_name(i),
			   AudioServer.get_bus_volume_db(i), AudioServer.is_bus_mute(i)])
	var found := 0
	for n in _all_players(get_tree().root):
		found += 1
		var stream_path := "(empty)"
		if n.stream != null:
			stream_path = n.stream.resource_path
			if stream_path == "":
				stream_path = "(built-in resource)"
		print("  %-44s bus=%-7s playing=%s  %s"
			% [str(n.get_path()), n.bus, n.playing, stream_path])
	if found == 0:
		print("  no audio players in the tree at all")
	print("-----------------------------")


func _all_players(n: Node, out: Array = []) -> Array:
	if n is AudioStreamPlayer or n is AudioStreamPlayer2D or n is AudioStreamPlayer3D:
		out.append(n)
	for c in n.get_children():
		_all_players(c, out)
	return out


# ---------------- Public API (what the Settings panel calls) ----------------

func set_music_volume(value: float) -> void:
	music_volume = clampf(value, 0.0, 1.0)
	_apply()
	changed.emit(music_volume, sfx_volume)


func set_sfx_volume(value: float) -> void:
	sfx_volume = clampf(value, 0.0, 1.0)
	_apply()
	changed.emit(music_volume, sfx_volume)


## Writes the two values to disk. Called when the player lets go of a
## bar, not while dragging: a drag fires a motion event per frame, and
## saving on each one would mean sixty flash writes a second.
func save() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_var({"music": music_volume, "sfx": sfx_volume})
		f.close()


## True when there is actually a track playing, so the panel can say so
## instead of showing a bar that controls silence.
func has_music() -> bool:
	if _external_music != null and is_instance_valid(_external_music):
		return true
	return _music_player != null and _music_player.stream != null


# ---------------- Buses ----------------

func _ensure_buses() -> void:
	for bus_name: String in [MUSIC_BUS, SFX_BUS]:
		if AudioServer.get_bus_index(bus_name) >= 0:
			continue
		var idx := AudioServer.bus_count
		AudioServer.add_bus(idx)
		AudioServer.set_bus_name(idx, bus_name)
		AudioServer.set_bus_send(idx, "Master")
		print("[AudioSettings] created the '%s' bus at runtime. Drop " % bus_name
			+ "default_bus_layout.tres at the project root to have it show "
			+ "in the editor's Audio tab as well.")


func _apply() -> void:
	_apply_bus(MUSIC_BUS, music_volume)
	_apply_bus(SFX_BUS, sfx_volume)


func _apply_bus(bus_name: String, value: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx < 0:
		return

	# Muting rather than turning the volume down to nothing. linear_to_db(0)
	# is negative infinity, which is not a number the mixer can be handed.
	if value <= 0.001:
		AudioServer.set_bus_mute(idx, true)
	else:
		AudioServer.set_bus_mute(idx, false)
		AudioServer.set_bus_volume_db(idx, linear_to_db(value))


func _route_sfx_pool() -> void:
	var sfx := get_node_or_null("/root/Sfx")
	if sfx == null:
		return
	for child in sfx.get_children():
		if child is AudioStreamPlayer:
			child.bus = SFX_BUS


# ---------------- Background music ----------------

func _start_music() -> void:
	if _music_path == "":
		# No track found. Nothing to report -- the Music bar still works,
		# it just has nothing to move until a file turns up.
		return
	var stream := load(_music_path) as AudioStream
	if stream == null:
		return

	_music_player = AudioStreamPlayer.new()
	_music_player.bus = MUSIC_BUS
	_music_player.stream = stream
	_music_player.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_music_player)

	# Ogg and MP3 can loop seamlessly inside the stream itself. Restarting
	# on "finished" is the fallback for formats that cannot, and costs
	# nothing when the stream already loops, because it never finishes.
	if "loop" in stream:
		stream.loop = true
	_music_player.finished.connect(_on_music_finished)

	_music_player.play()


func _on_music_finished() -> void:
	if _music_player:
		_music_player.play()


## Works out which file is the background music, as a res:// path, or ""
## if there is none. Three methods, cheapest and most reliable first.
func _resolve_music() -> String:
	# 1. Told outright.
	if MUSIC_PATH != "":
		if ResourceLoader.exists(MUSIC_PATH):
			return MUSIC_PATH
		push_warning("AudioSettings: MUSIC_PATH points at '%s', which does "
			% MUSIC_PATH + "not exist. Check the spelling and the extension.")
		return ""

	# 2. By name. ResourceLoader.exists() reads the same import map the
	#    engine itself uses, so this is the one method certain to give the
	#    same answer in the editor and in an exported APK.
	for folder: String in MUSIC_FOLDERS:
		for base: String in MUSIC_NAMES:
			for ext: String in MUSIC_EXTENSIONS:
				var path: String = folder + base + "." + ext
				if ResourceLoader.exists(path):
					return path

	# 3. By length. Finds the file under any name at all, by picking the
	#    longest clip in the folders -- which separates a soundtrack from
	#    a click or a watering sound without having to guess names.
	var best := ""
	var best_len := MUSIC_MIN_SECONDS
	var seen := {}
	for folder: String in MUSIC_FOLDERS:
		var dir := DirAccess.open(folder)
		if dir == null:
			continue
		for file: String in dir.get_files():
			# An export leaves .remap stubs and the editor leaves .import
			# files beside the real thing; both point at the same resource.
			var path: String = folder + file.trim_suffix(".remap").trim_suffix(".import")
			if seen.has(path):
				continue
			seen[path] = true
			if not ResourceLoader.exists(path):
				continue
			var res = load(path)
			if res is AudioStream and res.get_length() > best_len:
				best_len = res.get_length()
				best = path

	if best != "":
		print("[AudioSettings] playing '%s' as the background music " % best
			+ "(%.0f seconds long). Paste this line into " % best_len
			+ "AudioSettings.gd so the exported APK finds it too:")
		print('    const MUSIC_PATH := "%s"' % best)
	return best


## Routes a music player that belongs to the game onto the Music bus, so
## the Music bar controls it, and drops our own copy if we started one.
func _on_node_added(node: Node) -> void:
	if _music_path == "" or node == _music_player:
		return
	if not (node is AudioStreamPlayer or node is AudioStreamPlayer2D
			or node is AudioStreamPlayer3D):
		return
	var stream = node.stream
	if stream == null or stream.resource_path != _music_path:
		return
	if node.bus == MUSIC_BUS and node == _external_music:
		return      # already dealt with, nothing to say

	# Routed either way: if the game plays this file at any point, it
	# should come out of the Music bar rather than the Master bus.
	node.bus = MUSIC_BUS

	# But only a player that actually starts counts as THE music. A node
	# holding the track without playing it must not suppress our own
	# player, or the game would end up silent.
	if not (node.autoplay or node.playing):
		return
	_external_music = node

	if _music_player != null:
		_music_player.stop()
		_music_player.queue_free()
		_music_player = null
		print("[AudioSettings] the game plays the music itself, from %s, "
			% node.get_path() + "so the copy started here was stopped. It is "
			+ "on the Music bus now, so the Music bar controls it.")


func _adopt_music_in_tree(root: Node) -> void:
	_on_node_added(root)
	for child in root.get_children():
		_adopt_music_in_tree(child)


# ---------------- Save file ----------------

func _load() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var data = f.get_var()
	f.close()
	if typeof(data) != TYPE_DICTIONARY:
		return
	music_volume = clampf(float(data.get("music", DEFAULT_MUSIC)), 0.0, 1.0)
	sfx_volume = clampf(float(data.get("sfx", DEFAULT_SFX)), 0.0, 1.0)


func _notification(what: int) -> void:
	# Android kills the process without warning when the player swipes the
	# app away, so the volumes are written out as soon as it goes to the
	# background rather than waiting for a clean exit that may never come.
	if what == NOTIFICATION_APPLICATION_PAUSED \
			or what == NOTIFICATION_WM_CLOSE_REQUEST:
		save()
