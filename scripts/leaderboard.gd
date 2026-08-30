extends Control

@onready var all_time_Button = $AllTimeButton/SelectionArrow
@onready var this_week_Button = $ThisWeekButton/SelectionArrow
@onready var this_month_Button = $ThisMonthButton/SelectionArrow


func _ready():
	# All Time is selected when the leaderboard opens
	select_all_time()


func select_all_time():
	all_time_Button.visible = true
	this_week_Button.visible = false
	this_month_Button.visible = false


func select_this_week():
	all_time_Button.visible = false
	this_week_Button.visible = true
	this_month_Button.visible = false


func select_this_month():
	all_time_Button.visible = false
	this_week_Button.visible = false
	this_month_Button.visible = true

func _on_all_time_button_pressed() -> void:
	pass # Replace with function body.
