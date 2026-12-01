extends Control

# ============================================================
# SILONG — PROJECT PICKER
#
# Opens when the player presses Sponsor Sapling. Lists the reforestation
# projects the admin created on the website (Admin Portal > Projects) and
# lets the player choose which one their coins support, and how many
# saplings to sponsor.
#
# The layout lives in res://scenes/ProjectPicker.tscn. Open it in the
# editor and restyle anything: colours, fonts, sizes, positions.
#
# FOR WHOEVER IS DESIGNING THE PANEL
#   1. The nodes this script needs are marked "Access as Unique Name"
#      (the % badge in the Scene dock). You can MOVE them anywhere in the
#      tree, but do not rename or delete them.
#   2. ProjectCardTemplate is hidden on purpose. It is the stencil: the
#      script copies it once per project. Style the template (and its
#      children: Title, Details, ProgressBar, CountLabel) and every card
#      follows. Keep the names of its children.
#
# ImpactPanel instances the scene and calls open(). When the player
# confirms, on_confirm is called with (project: Dictionary, count: int).
# ============================================================

var on_confirm: Callable

@onready var _backdrop: ColorRect = %Backdrop
@onready var _close_btn: Button = %CloseButton
@onready var _subtitle: Label = %Subtitle
@onready var _list: VBoxContainer = %ProjectList
@onready var _template: Button = %ProjectCardTemplate
@onready var _status: Label = %StatusLabel
@onready var _minus_btn: Button = %MinusButton
@onready var _plus_btn: Button = %PlusButton
@onready var _count_label: Label = %CountLabel
@onready var _confirm_btn: Button = %ConfirmButton

var _group := ButtonGroup.new()
var _projects: Array = []
var _selected: Dictionary = {}
var _count := 1
var _max_affordable := 1
var _coins_short := 0
var _coins_per_sapling := 12000
var _busy := false


func _ready() -> void:
	visible = false
	_template.visible = false
	_backdrop.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed:
			close())
	_close_btn.pressed.connect(close)
	_minus_btn.pressed.connect(func(): _set_count(_count - 1))
	_plus_btn.pressed.connect(func(): _set_count(_count + 1))
	_confirm_btn.pressed.connect(_on_confirm_pressed)


# ---------------- Public ----------------

## max_affordable: how many saplings the player's coins cover right now.
## coins_short: coins still needed for one sapling (0 when affordable).
func open(max_affordable: int, coins_per_sapling: int, coins_short: int = 0) -> void:
	_coins_short = coins_short
	_max_affordable = maxi(1, max_affordable)
	_coins_per_sapling = maxi(1, coins_per_sapling)
	_count = 1
	_selected = {}
	_busy = false
	_subtitle.text = "Every %s coins plants one real sapling in the project you pick." % _commas(_coins_per_sapling)
	visible = true
	move_to_front()
	_update_footer()
	await _load()


func close() -> void:
	if not _busy:
		visible = false


## Called by ImpactPanel while the sponsorship request is in flight.
func set_busy(busy: bool) -> void:
	_busy = busy
	_update_footer()


## Reloads the list, e.g. after the server says a project just filled up.
func reload() -> void:
	_selected = {}
	_count = 1
	await _load()


# ---------------- Data ----------------

func _load() -> void:
	for c in _list.get_children():
		if c != _template:
			c.queue_free()
	_status.text = "Loading projects..."
	_status.visible = true

	var res = await Api.get_projects()
	if not visible:
		return
	if not res.get("ok", false):
		_status.text = "Could not load projects: %s" % res.get("error", "check your connection")
		return

	_projects = res.get("projects", [])
	if _projects.is_empty():
		_status.text = "There are no open reforestation projects right now.\nCheck back soon — new projects are added by the SILONG team."
		_update_footer()
		return

	_status.text = ""
	_status.visible = false
	var cards: Array[Button] = []
	for p in _projects:
		cards.append(_project_card(p))

	# One project: select it straight away, there is nothing to choose.
	if _projects.size() == 1:
		cards[0].button_pressed = true
		_select(_projects[0])
	_update_footer()


## Copies the hidden template and fills it in for one project.
func _project_card(p: Dictionary) -> Button:
	var card := _template.duplicate() as Button
	card.visible = true
	card.button_group = _group
	_list.add_child(card)
	card.pressed.connect(func(): _select(p))

	_set_text(card, "Title", str(p.get("title", "")))

	var details: Array[String] = []
	if str(p.get("location", "")) != "":
		details.append("📍 " + str(p.get("location")))
	if p.get("tree_species") != null and str(p.get("tree_species")) != "":
		details.append("🌱 " + str(p.get("tree_species")))
	if p.get("ngo_name") != null and str(p.get("ngo_name")) != "":
		details.append("🤝 " + str(p.get("ngo_name")))
	var details_label := card.find_child("Details", true, false) as Label
	if details_label != null:
		details_label.text = "   ".join(details)
		details_label.visible = not details.is_empty()

	var bar := card.find_child("ProgressBar", true, false) as ProgressBar
	if bar != null:
		bar.max_value = 100
		bar.value = float(p.get("progress_percent", 0))

	_set_text(card, "CountLabel", "%s / %s saplings" % [
		_commas(int(p.get("sponsored_saplings", 0))), _commas(int(p.get("target_saplings", 0)))
	])
	return card


func _set_text(card: Node, child_name: String, text: String) -> void:
	var l := card.find_child(child_name, true, false) as Label
	if l != null:
		l.text = text


func _select(p: Dictionary) -> void:
	_selected = p
	_set_count(_count)


func _set_count(n: int) -> void:
	var cap := _max_affordable
	if not _selected.is_empty():
		cap = mini(cap, int(_selected.get("remaining_saplings", cap)))
	_count = clampi(n, 1, maxi(1, cap))
	_update_footer()


func _update_footer() -> void:
	_count_label.text = str(_count)
	var cost := _count * _coins_per_sapling
	if _busy:
		_confirm_btn.text = "Sponsoring..."
	elif _coins_short > 0:
		_confirm_btn.text = "Need %s more coins" % _commas(_coins_short)
	elif _selected.is_empty():
		_confirm_btn.text = "Select a project"
	else:
		_confirm_btn.text = "Sponsor %d sapling%s · %s coins" % [_count, "" if _count == 1 else "s", _commas(cost)]
	_confirm_btn.disabled = _busy or _selected.is_empty() or _coins_short > 0


func _on_confirm_pressed() -> void:
	if _busy or _selected.is_empty() or _coins_short > 0:
		return
	if on_confirm.is_valid():
		on_confirm.call(_selected, _count)


func _commas(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	var count := 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		count += 1
		if count % 3 == 0 and i > 0:
			out = "," + out
	return out
