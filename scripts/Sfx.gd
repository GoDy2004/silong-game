extends Node

# ============================================================
# SILONG — SOUND EFFECTS
#
# Add as an AUTOLOAD named "Sfx"
#   Project > Project Settings > Globals > Autoload
#   Path: res://scripts/Sfx.gd     Node Name: Sfx
#
# Put the sound files in  res://assets/sfx/
#   water.wav   hoe.wav   plant.wav
# (.ogg or .mp3 with the same name also works.)
#
# USAGE
#   Sfx.play("water")
#   Sfx.play("hoe")
#   Sfx.play("plant")
#
# A missing file is skipped silently, so the game never breaks because
# of a sound. Each play gets a tiny random pitch change so repeated
# actions don't sound robotic.
# ============================================================

const SFX_FOLDER := "res://assets/sfx/"
## Typed, not just ["wav", ...]. Without the Array[String] the loop
## variable below comes out as Variant, the string it builds has no
## inferable type, and the whole file fails to parse on Godot 4.7 --
## which means this autoload never loads and every Sfx.play() call in
## the game quietly hits a null.
const EXTENSIONS: Array[String] = ["wav", "ogg", "mp3"]
const POOL_SIZE := 6

## Master volume for effects, in decibels (0 = as recorded, -6 = half).
@export var volume_db := -4.0
var muted := false

var _cache := {}          # name -> AudioStream (or null if not found)
var _pool: Array[AudioStreamPlayer] = []
var _next := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)


func play(sound_name: String, pitch_jitter: float = 0.08) -> void:
	if muted:
		return
	var stream := _get_stream(sound_name)
	if stream == null:
		return
	# Round-robin through a few players so overlapping sounds don't cut
	# each other off.
	var p := _pool[_next]
	_next = (_next + 1) % _pool.size()
	p.stream = stream
	p.volume_db = volume_db
	p.pitch_scale = randf_range(1.0 - pitch_jitter, 1.0 + pitch_jitter)
	p.play()


func _get_stream(sound_name: String) -> AudioStream:
	if _cache.has(sound_name):
		return _cache[sound_name]
	var found: AudioStream = null
	for ext: String in EXTENSIONS:
		var path: String = SFX_FOLDER + sound_name + "." + ext
		if ResourceLoader.exists(path):
			found = load(path)
			break
	if found == null:
		push_warning("Sfx: no sound file for '%s' in %s" % [sound_name, SFX_FOLDER])
	_cache[sound_name] = found
	return found
