extends Panel


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	ImpactManager.progress_updated.connect(_on_progress_updated)
	ImpactManager.refresh_progress()
	$SponsorButton.pressed.connect(_on_sponsor_pressed)   # NEW

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(_delta: float) -> void:
	pass


func _on_sponsor_pressed() -> void:
	var res = await ImpactManager.sponsor_sapling(1)
	if not res.get("ok", false):
		print("Sponsor failed: ", res.get("error", "unknown error"))

func _on_progress_updated(data: Dictionary) -> void:
	$ProgressBar.value = data.get("progress_percent", 0)
	$ProgressLabel.text = "%d / %d coins" % [data.get("progress_to_next_sapling", 0), data.get("coins_per_sapling", 0)]
	$StatsLabel.text = "Saplings sponsored: %d" % data.get("total_saplings_sponsored", 0)
