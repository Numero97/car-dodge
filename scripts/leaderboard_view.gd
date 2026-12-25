class_name LeaderboardView
extends CanvasLayer
## A full-screen list of the best times on this track.
## Set `board` (and optionally the highlight) before adding it to the scene.

signal closed

var board: Leaderboard
var highlight_initials := ""   # this row is drawn in gold (the score you just set)
var highlight_time := -1.0

var _track: TrackDef
var _title: Label
var _track_button: Button
var _grid: GridContainer
var _status: Label
var _back: Button


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 20

	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.03, 0.12, 0.95)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	center.add_child(box)

	_label(box, "LEADERBOARD", 48)
	_track = Tracks.current()
	_title = _label(box, _track.title, 28)
	_status = _label(box, "Loading...", 26)
	_grid = GridContainer.new()
	_grid.columns = 4
	_grid.add_theme_constant_override("h_separation", 48)
	_grid.add_theme_constant_override("v_separation", 0)
	box.add_child(_grid)

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 30)
	box.add_child(buttons)
	if Tracks.all().size() > 1:
		_track_button = Button.new()
		_track_button.text = "OTHER TRACK"
		_track_button.add_theme_font_size_override("font_size", 28)
		_track_button.custom_minimum_size = Vector2(300, 54)
		_track_button.pressed.connect(_next_track)
		buttons.add_child(_track_button)

	_back = Button.new()
	_back.text = "BACK"
	_back.add_theme_font_size_override("font_size", 32)
	_back.custom_minimum_size = Vector2(240, 60)
	_back.pressed.connect(_close)
	buttons.add_child(_back)
	_back.grab_focus()

	board.scores_loaded.connect(_on_loaded)
	board.scores_failed.connect(_on_failed)
	board.fetch(_track.id)


func _exit_tree() -> void:
	if board != null:
		if board.scores_loaded.is_connected(_on_loaded):
			board.scores_loaded.disconnect(_on_loaded)
		if board.scores_failed.is_connected(_on_failed):
			board.scores_failed.disconnect(_on_failed)


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()


func _close() -> void:
	closed.emit()
	queue_free()


## Show the next track's board.
func _next_track() -> void:
	var all := Tracks.all()
	_track = all[(all.find(_track) + 1) % all.size()]
	_title.text = _track.title
	_status.text = "Loading..."
	for c in _grid.get_children():
		c.queue_free()
	_track_button.disabled = true   # until this answer arrives, so replies can't mix
	board.fetch(_track.id)


func _on_failed() -> void:
	if _track_button != null:
		_track_button.disabled = false
	_status.text = "Couldn't reach the leaderboard.\n%s" % board.last_error


func _on_loaded(rows: Array) -> void:
	if _track_button != null:
		_track_button.disabled = false
	_status.text = "" if not rows.is_empty() else "No scores yet. Be the first!"
	for cell in ["#", "NAME", "TIME", "BEST LAP"]:
		_cell(cell, Color(0.7, 0.8, 1.0))
	var rank := 1
	for row in rows:
		var mine: bool = _track == Tracks.current() and row["initials"] == highlight_initials \
				and absf(float(row["race_time"]) - highlight_time) < 0.02
		var color := Color(1.0, 0.85, 0.2) if mine else Color.WHITE
		_cell(str(rank), color)
		_cell(str(row["initials"]), color)
		_cell(Leaderboard.format_time(float(row["race_time"])), color)
		var lap = row.get("best_lap")
		_cell(Leaderboard.format_time(float(lap)) if lap != null else "-", color)
		rank += 1


func _cell(text: String, color: Color) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 24)
	l.add_theme_color_override("font_color", color)
	_grid.add_child(l)


func _label(parent: Control, text: String, size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 8)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(l)
	return l
