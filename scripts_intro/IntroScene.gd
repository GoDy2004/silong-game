extends Control


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	print("Scene started")
	$VideoStreamPlayer.play()
	print("Playing:", $VideoStreamPlayer.is_playing())


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass
