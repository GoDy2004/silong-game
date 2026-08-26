extends Node

signal progress_updated(data: Dictionary)

var progress_data : Dictionary = {}

func refresh_progress() -> void:
	if not Api.is_logged_in():
		return
	var res = await Api.get_conversion_progress()
	if res.get("ok", false):
		progress_data = res
		progress_updated.emit(progress_data)
	else:
		print("Could not load conversion progress: ", res.get("error", "unknown error"))

func sponsor_sapling(count: int = 1) -> Dictionary:
	var res = await Api.convert_coins_to_saplings(count)
	if res.get("ok", false):
		await refresh_progress()  # pull fresh numbers after spending coins
	return res


func _on_sponsor_button_pressed() -> void:
	pass # Replace with function body.
