extends Control

# ============================================================
# SILONG — IN-GAME LEADERBOARD
#
# Attach to the ROOT node of scenes/Leaderboard.tscn (the "Leaderboard"
# Control). Replaces the old stub, which referenced AllTimeButton /
# ThisWeekButton / ThisMonthButton — none of which exist in the scene.
#
# WHAT IT USES FROM YOUR SCENE (all optional-safe):
#   leaderboard_background   TextureRect — close button is placed on it
#   label_panel              Panel       — column headers go here
#     Line2D / Line2D2 / Line2D3        — the dividers set the columns
#   player_ranking_panel     Panel       — the scrolling list
#   user_ranking_panel       TextureRect — your own position strip
#   Button                   Button      — the "ALL TIME" tab
#
# The "This Week" and "This Month" tabs are DUPLICATED from your existing
# ALL TIME button at runtime, so they inherit its exact styling and the
# TextureRect (button_pressed) child acts as the selected indicator.
# Nothing else needs adding in the editor.
#
# Columns mirror the website: Rank | Player | Saplings | Coins
# ============================================================

# Column edges as fractions of the panel width. These match the Line2D
# dividers in your scene (x = 78, 325, 404 across a 490-wide panel).
const COL_RANK_END := 78.0 / 490.0
const COL_NAME_END := 325.0 / 490.0
const COL_SAP_END := 404.0 / 490.0

const ROW_HEIGHT := 30.0

# API type values the backend understands.
const TAB_TYPES := ["global", "weekly", "monthly"]
const TAB_LABELS := ["All Time", "This Week", "This Month"]

@onready var _bg: TextureRect = get_node_or_null("leaderboard_background")
@onready var _label_panel: Panel = get_node_or_null("label_panel")
@onready var _list_panel: Panel = get_node_or_null("player_ranking_panel")
@onready var _user_panel: TextureRect = get_node_or_null("user_ranking_panel")
@onready var _all_time_button: Button = get_node_or_null("Button")

var _tabs: Array[Button] = []
var _rows_box: VBoxContainer
var _scroll: ScrollContainer
var _status: Label
var _close_button: Button
var _user_labels: Array[Label] = []

var _current_tab := 0
var _loading := false


func _ready() -> void:
	if _list_panel == null or _label_panel == null:
		push_error("Leaderboard: expected nodes 'label_panel' and 'player_ranking_panel' — check the scene.")
		return

	_build_tabs()
	_build_headers()
	_build_list()
	_build_user_strip()
	_build_close_button()

	hide()


# ---------------- Open / close ----------------

func open_panel() -> void:
	if not Api.is_logged_in():
		push_warning("Leaderboard: player is not logged in.")
		return
	show()
	move_to_front()
	_select_tab(_current_tab)


func close_panel() -> void:
	hide()


func toggle_panel() -> void:
	if visible:
		close_panel()
	else:
		open_panel()


# ---------------- Building the UI ----------------

func _build_tabs() -> void:
	if _all_time_button == null:
		push_warning("Leaderboard: no 'Button' node found — tabs will not be shown.")
		return

	_all_time_button.text = TAB_LABELS[0]
	_tabs.append(_all_time_button)
	_all_time_button.pressed.connect(_on_tab_pressed.bind(0))

	# Clone the styled button for the other two periods so they match.
	var gap := 5.0
	for i in range(1, TAB_TYPES.size()):
		var tab := _all_time_button.duplicate() as Button
		tab.name = "Tab%d" % i
		tab.text = TAB_LABELS[i]
		tab.position = _all_time_button.position + Vector2(
			0.0, (_all_time_button.size.y + gap) * i
		)
		add_child(tab)
		tab.pressed.connect(_on_tab_pressed.bind(i))
		_tabs.append(tab)


func _build_headers() -> void:
	var w := _label_panel.size.x
	var h := _label_panel.size.y
	var titles := ["RANK", "PLAYER", "SAPLINGS", "COINS"]
	var bounds := [
		Vector2(0.0, w * COL_RANK_END),
		Vector2(w * COL_RANK_END, w * COL_NAME_END),
		Vector2(w * COL_NAME_END, w * COL_SAP_END),
		Vector2(w * COL_SAP_END, w)
	]

	for i in titles.size():
		var lbl := Label.new()
		lbl.text = titles[i]
		lbl.position = Vector2(bounds[i].x, 0)
		lbl.size = Vector2(bounds[i].y - bounds[i].x, h)
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 11)
		lbl.add_theme_color_override("font_color", Color(1, 0.95, 0.84))
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_label_panel.add_child(lbl)


func _build_list() -> void:
	_scroll = ScrollContainer.new()
	_scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	_scroll.offset_left = 4
	_scroll.offset_top = 4
	_scroll.offset_right = -4
	_scroll.offset_bottom = -4
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_list_panel.add_child(_scroll)

	_rows_box = VBoxContainer.new()
	_rows_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows_box.add_theme_constant_override("separation", 2)
	_scroll.add_child(_rows_box)

	_status = Label.new()
	_status.text = "Loading..."
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.add_theme_color_override("font_color", Color(0.38, 0.22, 0.07))
	_rows_box.add_child(_status)


func _build_user_strip() -> void:
	if _user_panel == null:
		return
	var w := _user_panel.size.x
	var h := _user_panel.size.y
	var bounds := [
		Vector2(0.0, w * COL_RANK_END),
		Vector2(w * COL_RANK_END, w * COL_NAME_END),
		Vector2(w * COL_NAME_END, w * COL_SAP_END),
		Vector2(w * COL_SAP_END, w)
	]

	for i in 4:
		var lbl := Label.new()
		lbl.position = Vector2(bounds[i].x, 0)
		lbl.size = Vector2(bounds[i].y - bounds[i].x, h)
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 13)
		lbl.add_theme_color_override("font_color", Color(0.29, 0.17, 0.09))
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_user_panel.add_child(lbl)
		_user_labels.append(lbl)

	_set_user_strip("-", "You", "-", "-")


func _build_close_button() -> void:
	_close_button = Button.new()
	_close_button.text = "X"
	_close_button.custom_minimum_size = Vector2(34, 34)
	_close_button.add_theme_font_size_override("font_size", 16)

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.662, 0.403, 0.196)
	style.border_width_left = 2
	style.border_width_top = 2
	style.border_width_right = 2
	style.border_width_bottom = 2
	style.border_color = Color(0.439, 0.258, 0.121)
	style.corner_radius_top_left = 8
	style.corner_radius_top_right = 8
	style.corner_radius_bottom_right = 8
	style.corner_radius_bottom_left = 8
	_close_button.add_theme_stylebox_override("normal", style)
	_close_button.add_theme_color_override("font_color", Color(1, 0.95, 0.84))

	if _bg != null:
		_close_button.position = Vector2(
			_bg.position.x + _bg.size.x - 46.0,
			_bg.position.y + 12.0
		)
	else:
		_close_button.position = Vector2(20, 20)

	add_child(_close_button)
	_close_button.pressed.connect(close_panel)


# ---------------- Tabs ----------------

func _on_tab_pressed(index: int) -> void:
	if _loading:
		return
	_select_tab(index)


func _select_tab(index: int) -> void:
	_current_tab = clampi(index, 0, TAB_TYPES.size() - 1)

	# The TextureRect inside each button is the "selected" indicator.
	for i in _tabs.size():
		var arrow := _tabs[i].get_node_or_null("TextureRect") as TextureRect
		if arrow != null:
			arrow.visible = (i == _current_tab)

	_fetch(TAB_TYPES[_current_tab])


# ---------------- Data ----------------

func _fetch(type: String) -> void:
	_loading = true
	_clear_rows()
	_status = Label.new()
	_status.text = "Loading..."
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.add_theme_color_override("font_color", Color(0.38, 0.22, 0.07))
	_rows_box.add_child(_status)

	var res = await Api.get_leaderboard(type)
	_loading = false

	if not is_inside_tree():
		return

	_clear_rows()

	if not res.get("ok", false):
		_show_message("Could not load the leaderboard.\n%s" % str(res.get("error", "")))
		return

	var entries: Array = res.get("leaderboard", [])
	if entries.is_empty():
		_show_message("No one has sponsored a sapling yet.\nBe the first — convert your coins in My Impact!")
	else:
		for e in entries:
			_rows_box.add_child(_build_row(e))

	_refresh_my_position()


func _refresh_my_position() -> void:
	var res = await Api.get_my_leaderboard_position()
	if not is_inside_tree() or not res.get("ok", false):
		return

	var saplings := int(res.get("saplings_sponsored", 0))
	var pos_text := "#%d" % int(res.get("global_position", 0)) if saplings > 0 else "-"
	_set_user_strip(
		pos_text,
		Api.username if Api.username != "" else "You",
		_fmt(saplings),
		_fmt(int(res.get("coins_contributed", 0)))
	)


# ---------------- Rows ----------------

func _build_row(entry: Dictionary) -> Control:
	var row := Panel.new()
	row.custom_minimum_size = Vector2(0, ROW_HEIGHT)

	# Annotated rather than inferred. Api is an autoload, and GDScript does
	# not give Api.player_id a static type at parse time, so the comparison
	# is a Variant and ":=" has nothing to infer from -- which stops this
	# whole file compiling, taking the Leaderboard screen with it.
	var is_me: bool = int(entry.get("player_id", -1)) == Api.player_id
	var style := StyleBoxFlat.new()
	style.bg_color = Color(1, 0.87, 0.55) if is_me else Color(0.93, 0.86, 0.75)
	style.corner_radius_top_left = 4
	style.corner_radius_top_right = 4
	style.corner_radius_bottom_right = 4
	style.corner_radius_bottom_left = 4
	if is_me:
		style.border_width_left = 2
		style.border_width_top = 2
		style.border_width_right = 2
		style.border_width_bottom = 2
		style.border_color = Color(0.66, 0.40, 0.19)
	row.add_theme_stylebox_override("panel", style)

	var rank_pos := int(entry.get("rank_position", 0))
	var medal := ""
	match rank_pos:
		1: medal = "1st"
		2: medal = "2nd"
		3: medal = "3rd"
		_: medal = str(rank_pos)

	# Rank title (e.g. "Tree Supporter") next to the name, like the website.
	var uname := String(entry.get("username", "?"))
	var rank_name := String(entry.get("rank_name", "")) if entry.get("rank_name") != null else ""
	var name_text := uname if rank_name == "" else "%s  (%s)" % [uname, rank_name]

	var texts := [
		medal,
		name_text,
		_fmt(int(entry.get("saplings_sponsored", 0))),
		_fmt(int(entry.get("coins_contributed", 0)))
	]
	var aligns := [
		HORIZONTAL_ALIGNMENT_CENTER,
		HORIZONTAL_ALIGNMENT_LEFT,
		HORIZONTAL_ALIGNMENT_CENTER,
		HORIZONTAL_ALIGNMENT_CENTER
	]

	var w := _list_panel.size.x - 8.0   # minus the scroll margins
	var bounds := [
		Vector2(0.0, w * COL_RANK_END),
		Vector2(w * COL_RANK_END, w * COL_NAME_END),
		Vector2(w * COL_NAME_END, w * COL_SAP_END),
		Vector2(w * COL_SAP_END, w)
	]

	for i in texts.size():
		var lbl := Label.new()
		lbl.text = texts[i]
		lbl.position = Vector2(bounds[i].x + (6.0 if i == 1 else 0.0), 0)
		lbl.size = Vector2(bounds[i].y - bounds[i].x, ROW_HEIGHT)
		lbl.horizontal_alignment = aligns[i]
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.clip_text = true
		lbl.add_theme_font_size_override("font_size", 12)
		lbl.add_theme_color_override("font_color", Color(0.29, 0.17, 0.09))
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(lbl)

	return row


func _clear_rows() -> void:
	if _rows_box == null:
		return
	for c in _rows_box.get_children():
		c.queue_free()
	_status = null


func _show_message(msg: String) -> void:
	_status = Label.new()
	_status.text = msg
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size = Vector2(_list_panel.size.x - 20.0, 0)
	_status.add_theme_color_override("font_color", Color(0.38, 0.22, 0.07))
	_rows_box.add_child(_status)


## player_name, not name: every Node already has a "name" property and a
## parameter of that name shadows it for the whole function.
func _set_user_strip(rank: String, player_name: String, saplings: String, coins: String) -> void:
	if _user_labels.size() < 4:
		return
	_user_labels[0].text = rank
	_user_labels[1].text = player_name
	_user_labels[2].text = saplings
	_user_labels[3].text = coins


## 20000 -> "20,000"
func _fmt(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	var count := 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		count += 1
		if count % 3 == 0 and i > 0:
			out = "," + out
	return ("-" if n < 0 else "") + out
